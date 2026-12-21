unit uConferenciaService;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, uConferenciaDTO, uConferenciaRepository, uConfig, uCriptografia, uJwtService, uLogger,
  uValidacoes, uConferenciaModel, uTrasacao,uConferenciaItemModel;

type
  TResultadoGerarToken = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TGerarTokenResponseDTO;
  end;

  TResultadoIniciarConferencia = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TIniciarConferenciaResponseDTO;
  end;

  TResultadoValidarProduto = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TValidarProdutoRespostaDTO;
  end;


  { TConferenciaService }

  TConferenciaService = class
  private
    FRepository: TConferenciaRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function IniciarConferencia(const ADados: TIniciarConferenciaDTO; const ACorrelationId: string; userLogado : Integer): TResultadoIniciarConferencia;
    function GerarToken(const ADados: TGerarTokenDto; const ACorrelationId: string): TResultadoGerarToken;
    function ValidarProduto(const ADados: TValidarProdutoDTO;const ACorrelationId: string): TResultadoValidarProduto;
  end;

implementation

constructor TConferenciaService.Create;
begin
  inherited Create;
  FRepository := TConferenciaRepository.Create;
end;

destructor TConferenciaService.Destroy;
begin
  FRepository.Free;
  inherited Destroy;
end;

function TConferenciaService.IniciarConferencia(
  const ADados: TIniciarConferenciaDTO; const ACorrelationId: string;
  userLogado: Integer): TResultadoIniciarConferencia;
var
  idOperacaoLimpa, TokenLimpo, StatusAtual : String;
  Conferencia: TConferenciaModel;
  Transacao: TTransacao;
begin
  Result := Default(TResultadoIniciarConferencia);
  Result.Sucesso := False;

  idOperacaoLimpa := Trim(ADados.IdOperacao);
  TokenLimpo := Trim(ADados.Token);
  if (ADados.CodLoja <= 0) or (idOperacaoLimpa = '') or (TokenLimpo = '')  then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'id da operacao e token sao obrigatorios e o contexto não pode esta sem o codigo loja.';
    Exit;
  end;

  //buscar a conferencia
  Conferencia := FRepository.BuscarPeloTokenELoja(TokenLimpo, ADados.CodLoja, ACorrelationId);
  try
    if Conferencia = nil then
    begin
      Result.HttpStatus := 404;
      Result.CodigoErro := 'CONFERENCIA_NAO_ENCONTRADA';
      Result.MensagemErro := 'Conferência não encontrada.';
      Exit
    end;

    //verificar se o status atual pode alterar
    StatusAtual := UpperCase(Trim(Conferencia.Status));
    if (StatusAtual = 'FINALIZADA') or (StatusAtual = 'CANCELADA') or (StatusAtual = 'CONFERIDA') or (StatusAtual = 'PROCESSADA') then
    begin
      TLogger.Aviso(Format('Service: conferencia %d com status %s; inicio bloqueado.',[Conferencia.Codigo, Conferencia.Status]),ACorrelationId);

      Result.HttpStatus := 409;
      Result.CodigoErro := 'SESSAO_ENCERRADA';
      Result.MensagemErro := 'Conferencia esta ' + LowerCase(StatusAtual) +' e nao pode ser iniciada.';
      Exit;
    end;

    // verificar se id da operacao esta vazio entao vai ser inicio de uma conerencia
    if Trim(Conferencia.CodOperacaoApp) = '' then
    begin
      Transacao := TTransacao.Create(ACorrelationId);
      try
        Transacao.Iniciar;
        try
          FRepository.InserirIdOperacao(idOperacaoLimpa, Conferencia.Codigo, ACorrelationId, Transacao.Banco);
          FRepository.AlterarStatus('EM_CONFERENCIA', Conferencia.Codigo, ACorrelationId, Transacao.Banco);
          FRepository.InserirUsuarioInicio(Conferencia.Codigo, userLogado, ACorrelationId, Transacao.Banco);
          FRepository.InserirDataInicio(Conferencia.Codigo, ACorrelationId, Transacao.Banco);

          Transacao.Commit;
        except
          Transacao.Rollback;
          raise;
        end;
      finally
        Transacao.Free;
      end;

      Conferencia.CodOperacaoApp := idOperacaoLimpa;
      Conferencia.Status := 'EM_CONFERENCIA';
      Conferencia.UsuarioInicio := userLogado;
      Result.Resposta.Retomada := False;

      //registrar logs
      TLogger.Info(Format('Service: idOperacao %s inserido na conferencia de codigo: %d.', [idOperacaoLimpa, Conferencia.Codigo]), ACorrelationId);
    end
    else
    begin
      // verificar se o id operacao e igual ao enviado
      if not SameText(Trim(Conferencia.CodOperacaoApp), idOperacaoLimpa) then
      begin
        TLogger.Aviso(Format('Service: conferencia %d ja esta em uso pela operacao %s (recebido=%s).',[Conferencia.Codigo, Conferencia.CodOperacaoApp, idOperacaoLimpa]), ACorrelationId);
        Result.HttpStatus := 409;
        Result.CodigoErro := 'CONFERENCIA_EM_USO';
        Result.MensagemErro := 'Esta conferencia ja esta em andamento em outra sessao.';
        Exit;
      end;

      Result.Resposta.Retomada := True;
      TLogger.Info(Format('Service: retomada da conferencia de codigo %d com idOperacao %s.',[Conferencia.Codigo, Conferencia.CodOperacaoApp]), ACorrelationId);
    end;

    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;
    Result.Resposta.IdOperacao := idOperacaoLimpa;
    // Transfere a posse do objeto para o DTO de resposta (o Controller libera no finally)
    Result.Resposta.Conferencia := Conferencia;
    Conferencia := nil;

  finally
    Conferencia.Free;
  end;
end;

function TConferenciaService.GerarToken(const ADados: TGerarTokenDto;
    const ACorrelationId: string): TResultadoGerarToken;
var
  NumeroNotaLimpo, TokenGerado: string;
  ItensNota: TListaItensNotaErp;
  CodigoConferencia: Int64;
  Transacao: TTransacao;
  I: Integer;
begin
  Result := Default(TResultadoGerarToken);
  Result.Sucesso := False;

  //Validacao dos dados de entrada (sem acessar banco)
  NumeroNotaLimpo := Trim(ADados.NumeroNota);
  if (ADados.CodLoja <= 0) or (NumeroNotaLimpo = '') then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'numeroNota e codLoja sao obrigatorios.';
    Exit;
  end;

  //Verificar duplicidade fora da transacao (leitura com conexao propria)
  if FRepository.TokenNfeExisteNaLoja(NumeroNotaLimpo, ADados.CodLoja, ACorrelationId) then
  begin
    TLogger.Aviso('Service: conflito ao gerar token da nota ' + NumeroNotaLimpo + ' para loja ' + IntToStr(ADados.CodLoja) + '.', ACorrelationId);
    Result.HttpStatus := 409;
    Result.CodigoErro := 'TOKEN_DUPLICADO';
    Result.MensagemErro := 'Conflito ao gerar token. Verifique se ja nao existe um token para essa nota.';
    Exit;
  end;

  //Buscar itens da NF no ERP fora da transacao (leitura com conexao propria)
  ItensNota := FRepository.BuscarItensNotaErp(ADados.CodLoja, NumeroNotaLimpo, ACorrelationId);

  if Length(ItensNota) = 0 then
  begin
    Result.HttpStatus := 404;
    Result.CodigoErro := 'NOTA_SEM_ITENS';
    Result.MensagemErro := 'Nota fiscal nao encontrada ou sem itens no ERP.';
    Exit;
  end;

  //Gerar o token (regra de negocio no Service)
  TokenGerado := 'NFE-' + IntToStr(ADados.CodLoja) + UpperCase(Copy(StringReplace(GerarCorrelationId, '-', '', [rfReplaceAll]), 1, 8));

  //Abrir transacao no Service (padrao TTransacao)
  Transacao := TTransacao.Create(ACorrelationId);
  try
    Transacao.Iniciar;
    try
      //Inserir cabecalho e obter CodigoConferencia
      CodigoConferencia := FRepository.InserirCabecalhoConferencia(ADados.CodLoja, NumeroNotaLimpo, TokenGerado, ACorrelationId, Transacao.Banco);

      //Inserir cada item na mesma transacao
      for I := 0 to High(ItensNota) do
        FRepository.InserirItemConferencia(CodigoConferencia, ItensNota[I], ACorrelationId, Transacao.Banco);


      Transacao.Commit;
    except
      // Se falhar qualquer passo, desfaz cabecalho e itens
      Transacao.Rollback;
      raise;
    end;
    finally
      Transacao.Free;
    end;

  TLogger.Info(Format('Service: token %s gerado para NF %s (loja=%d).',[TokenGerado, NumeroNotaLimpo, ADados.CodLoja]), ACorrelationId);

  Result.Sucesso := True;
  Result.HttpStatus := 200;
  Result.Resposta.Sucesso := True;
  Result.Resposta.Token := TokenGerado;
  Result.Resposta.NumeroNota := NumeroNotaLimpo;
  Result.Resposta.CodLoja := ADados.CodLoja;
end;

function TConferenciaService.ValidarProduto(const ADados: TValidarProdutoDTO;const ACorrelationId: string): TResultadoValidarProduto;
var
  Conferencia: TConferenciaModel;
  Produto: TConferenciaItemModel;
  CodigoEnderecamento: string;
  CodigoBarras: string;
  StatusAtual: string;
begin
  Result := Default(TResultadoValidarProduto);

  if (ADados.IdConferencia <= 0) or (ADados.CodLoja <= 0) then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'ID da conferência e código da loja são obrigatórios.';
    Exit;
  end;

  Conferencia := nil;
  Produto := nil;

  CodigoEnderecamento := Trim(ADados.CodigoEnderecamento);
  CodigoBarras := Trim(ADados.CodigoBarras);

  try
    // Validar existencia, loja e status da conferencia
    Conferencia := FRepository.BuscarCabecalhoPorIdELoja(ADados.IdConferencia, ADados.CodLoja, ACorrelationId);
    if Conferencia = nil then
    begin
      Result.HttpStatus := 404;
      Result.CodigoErro := 'CONFERENCIA_NAO_ENCONTRADA';
      Result.MensagemErro := 'Conferência não encontrada.';
      TLogger.Aviso(Format('Service: conferencia %d nao encontrada para a loja %d.', [ADados.IdConferencia, ADados.CodLoja]), ACorrelationId);
      Exit;
    end;

    StatusAtual := UpperCase(Trim(Conferencia.Status));
    if (StatusAtual = 'FINALIZADA') or (StatusAtual = 'CANCELADA') or (StatusAtual = 'CONFERIDA') or (StatusAtual = 'PROCESSADA') then
    begin
      Result.HttpStatus := 409;
      Result.CodigoErro := 'SESSAO_ENCERRADA';
      Result.MensagemErro := 'Conferência está ' + LowerCase(StatusAtual) + ' e não pode validar produtos.';
      TLogger.Aviso(Format('Service: conferencia %d com status %s; validacao de produto bloqueada.', [Conferencia.Codigo, Conferencia.Status]), ACorrelationId);
      Exit;
    end;

    // Buscar produto dentro da conferência
    Produto := FRepository.BuscarItemPorCodigo(ADados.IdConferencia,CodigoEnderecamento,CodigoBarras,ACorrelationId);

    if Produto = nil then
    begin
      Result.HttpStatus := 404;
      Result.CodigoErro := 'PRODUTO_NAO_ENCONTRADO';
      Result.MensagemErro :='Produto não encontrado na conferência.';

      TLogger.Aviso(Format('Service: produto nao encontrado na conferencia %d.',[ADados.IdConferencia]), ACorrelationId);
      Exit;
    end;


    // Produto encontrado e validado
    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;

    // Transferir propriedade para a resposta
    Result.Resposta.Produto := Produto;
    Produto := nil;

    TLogger.Info(Format('Service: produto %d validado na conferencia %d.',[ Result.Resposta.Produto.CodigoProduto, ADados.IdConferencia]), ACorrelationId);
  finally
    Conferencia.Free;
    Produto.Free;
  end;
end;


end.
