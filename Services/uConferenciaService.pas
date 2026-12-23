unit uConferenciaService;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZExceptions, uConferenciaDTO, uConferenciaRepository, uConfig, uCriptografia, uJwtService, uLogger,
  uValidacoes, uConferenciaModel, uTrasacao,uConferenciaItemModel,uEnderecoService,uEnderecoDTO,Contnrs,uDatabase;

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


  TResultadoConsultarStatusConferencia = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TConsultarStatusConferenciaResponseDTO;
  end;

  TResultadoFinalizarConferencia = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TFinalizarConferenciaResponseDTO;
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
    function ConsultarStatusConferencia(const ADados: TConsultarStatusConferenciaDTO; const ACorrelationId: string): TResultadoConsultarStatusConferencia;
    function FinalizarConferencia(const ADados: TFinalizarConferenciaDTO; const ACorrelationId: string; AUserLogado: Integer): TResultadoFinalizarConferencia;

    function VerificarDivergenciaItensAppEERP( ACodigoConferencia: Int64; AConferenciaItens: TObjectList;const AItensApp: array of TItemFinalizarConferenciaDTO;const ACorrelationId: string; ABanco: TConexaoBanco): Boolean;
    function ValidarChaveIntegracaoERP(const AChave: string; out ACodLoja: Integer; ACorrelationId: string): Boolean;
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
  Ganhou: Boolean;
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
    if (StatusAtual = 'CONFERIDA') or (StatusAtual = 'CANCELADA') or (StatusAtual = 'CONFERIDA') or (StatusAtual = 'PROCESSADA') or (StatusAtual = 'DIVERGENTE') then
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
      Ganhou := False;
      Transacao := TTransacao.Create(ACorrelationId);
      try
        Transacao.Iniciar;
        try
          Ganhou := FRepository.InserirIdOperacao(idOperacaoLimpa, Conferencia.Codigo, ACorrelationId, Transacao.Banco);
          if Ganhou then
          begin
            FRepository.AlterarStatus('EM_CONFERENCIA', Conferencia.Codigo, ACorrelationId, Transacao.Banco);
            FRepository.InserirUsuarioInicio(Conferencia.Codigo, userLogado, ACorrelationId, Transacao.Banco);
            FRepository.InserirDataInicio(Conferencia.Codigo, ACorrelationId, Transacao.Banco);
            Transacao.Commit;
          end
          else
            Transacao.Rollback;
        except
          Transacao.Rollback;
          raise;
        end;
      finally
        Transacao.Free;
      end;

      if not Ganhou then
      begin
        TLogger.Aviso(Format('Service: conferencia %d ja foi iniciada por outra sessao (recebido=%s).',
        [Conferencia.Codigo, idOperacaoLimpa]), ACorrelationId);
        Result.HttpStatus := 409;
        Result.CodigoErro := 'CONFERENCIA_EM_USO';
        Result.MensagemErro := 'Esta conferencia ja esta em andamento em outra sessao.';
        Exit;
      end;

      Conferencia.CodOperacaoApp := idOperacaoLimpa;
      Conferencia.Status := 'EM_CONFERENCIA';
      Conferencia.UsuarioInicio := userLogado;
      Result.Resposta.Retomada := False;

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

function EhErroChaveUnica(E: Exception): Boolean;
begin
  Result := False;
  if E is EZSQLException then
    Result := (EZSQLException(E).ErrorCode = 2601) or
              (EZSQLException(E).ErrorCode = 2627) or
              (Pos('UX_CONFERENCIA_NF_ATIVA', UpperCase(E.Message)) > 0);
end;

function TConferenciaService.GerarToken(const ADados: TGerarTokenDto;
  const ACorrelationId: string): TResultadoGerarToken;
var
  NumeroNotaLimpo, TokenGerado: string;
  ItensNota: TListaItensNotaErp;
  CodigoConferencia: Int64;
  Transacao: TTransacao;
  I: Integer;

  EnderecoService: TEnderecoService;
  DtoEndereco: TSincronizarEnderecoDTO;
  ResEndereco: TResultadoSincronizarEndereco;
begin
  Result := Default(TResultadoGerarToken);
  Result.Sucesso := False;


  NumeroNotaLimpo := Trim(ADados.NumeroNota);
  if (ADados.CodLoja <= 0) or (NumeroNotaLimpo = '') or (Length(NumeroNotaLimpo) > 30) then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'numeroNota (ate 30 caracteres) e codLoja sao obrigatorios.';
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

  EnderecoService := TEnderecoService.Create;
  try
    //Abrir transacao no Service (padrao TTransacao)
    Transacao := TTransacao.Create(ACorrelationId);
    try
      Transacao.Iniciar;
      try
        //Verificar duplicidade dentro da transacao com lock de atualizacao/faixa
        if FRepository.TokenNfeExisteNaLoja(NumeroNotaLimpo, ADados.CodLoja, ACorrelationId, Transacao.Banco) then
        begin
          Transacao.Rollback;
          TLogger.Aviso('Service: conflito ao gerar token da nota ' + NumeroNotaLimpo + ' para loja ' + IntToStr(ADados.CodLoja) + '.', ACorrelationId);
          Result.HttpStatus := 409;
          Result.CodigoErro := 'TOKEN_DUPLICADO';
          Result.MensagemErro := 'Conflito ao gerar token. Verifique se ja nao existe um token para essa nota.';
          Exit;
        end;

        //Inserir cabecalho e obter CodigoConferencia
        CodigoConferencia := FRepository.InserirCabecalhoConferencia(ADados.CodLoja, NumeroNotaLimpo, TokenGerado, ACorrelationId, Transacao.Banco);

        //Inserir cada item na mesma transacao
        for I := 0 to High(ItensNota) do
        begin
          if (ItensNota[I].Bloco <> '') or (ItensNota[I].Rua <> '') or (ItensNota[I].Platel <> '') or (ItensNota[I].Andar <> '') then
          begin
            DtoEndereco.CodLoja := ADados.CodLoja;
            DtoEndereco.IdProduto := ItensNota[I].CodigoProduto;

            ResEndereco := EnderecoService.SincronizarEndereco(DtoEndereco, ACorrelationId, Transacao.Banco);
            try
              if not ResEndereco.Sucesso then
                raise Exception.Create(ResEndereco.MensagemErro);

              ItensNota[I].CodigoEndereco := ResEndereco.Resposta.Endereco.Codigo;
              ItensNota[I].Etiqueta := ResEndereco.Resposta.Endereco.CodigoEtiqueta;
            finally
              ResEndereco.Resposta.Endereco.Free;
            end;
          end;
          FRepository.InserirItemConferencia(CodigoConferencia, ItensNota[I], ACorrelationId, Transacao.Banco);
        end;
        Transacao.Commit;
      except
        on E: Exception do
        begin
          // Se falhar qualquer passo, desfaz cabecalho e itens
          Transacao.Rollback;
          if EhErroChaveUnica(E) then
          begin
            TLogger.Aviso('Service: conflito de chave unica ao gerar token da nota ' + NumeroNotaLimpo + ' para loja ' + IntToStr(ADados.CodLoja) + '.', ACorrelationId);
            Result.HttpStatus := 409;
            Result.CodigoErro := 'TOKEN_DUPLICADO';
            Result.MensagemErro := 'Conflito ao gerar token. Verifique se ja nao existe um token para essa nota.';
            Exit;
          end;
          raise;
        end;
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

  finally
     EnderecoService.Free;
  end;
end;

function TConferenciaService.ConsultarStatusConferencia(
  const ADados: TConsultarStatusConferenciaDTO;
  const ACorrelationId: string): TResultadoConsultarStatusConferencia;
var
  TokenLimpo, IdOperacaoLimpa: string;
  Conferencia: TConferenciaModel;
begin
  Result := Default(TResultadoConsultarStatusConferencia);
  Result.Sucesso := False;

  TokenLimpo := Trim(ADados.Token);
  IdOperacaoLimpa := Trim(ADados.IdOperacao);
  if (ADados.CodLoja <= 0) or (TokenLimpo = '') or (IdOperacaoLimpa = '') then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'token, idOperacao e codLoja sao obrigatorios.';
    Exit;
  end;

  Conferencia := FRepository.BuscarCabecalhoPorTokenELoja(TokenLimpo, ADados.CodLoja, ACorrelationId);
  try
    if Conferencia = nil then
    begin
      Result.HttpStatus := 404;
      Result.CodigoErro := 'CONFERENCIA_NAO_ENCONTRADA';
      Result.MensagemErro := 'Conferencia nao encontrada.';
      Exit;
    end;

    if Trim(Conferencia.CodOperacaoApp) = '' then
    begin
      TLogger.Aviso(Format('Service: consulta de status da conferencia %d ainda nao iniciada.', [Conferencia.Codigo]), ACorrelationId);
      Result.HttpStatus := 409;
      Result.CodigoErro := 'CONFERENCIA_NAO_INICIADA';
      Result.MensagemErro := 'Esta conferencia ainda nao foi iniciada.';
      Exit;
    end;

    if not SameText(Trim(Conferencia.CodOperacaoApp), IdOperacaoLimpa) then
    begin
      TLogger.Aviso(Format('Service: consulta de status da conferencia %d com idOperacao divergente (esperado=%s, recebido=%s).',[Conferencia.Codigo, Conferencia.CodOperacaoApp, IdOperacaoLimpa]), ACorrelationId);
      Result.HttpStatus := 409;
      Result.CodigoErro := 'CONFERENCIA_EM_USO';
      Result.MensagemErro := 'Esta conferencia pertence a outra operacao.';
      Exit;
    end;

    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;
    Result.Resposta.Codigo := Conferencia.Codigo;
    Result.Resposta.TokenNota := Conferencia.TokenNota;
    Result.Resposta.IdOperacao := Conferencia.CodOperacaoApp;
    Result.Resposta.CodLoja := Conferencia.CodLoja;
    Result.Resposta.NumeroNF := Conferencia.NumeroNF;
    Result.Resposta.Status := Conferencia.Status;
  finally
    Conferencia.Free;
  end;
end;

function TConferenciaService.FinalizarConferencia(
  const ADados: TFinalizarConferenciaDTO; const ACorrelationId: string;
  AUserLogado: Integer): TResultadoFinalizarConferencia;
var
  TokenLimpo, IdOperacaoLimpa, StatusAtual, StatusFinal: string;
  Conferencia: TConferenciaModel;
  Transacao: TTransacao;
begin
  Result := Default(TResultadoFinalizarConferencia);
  Result.Sucesso := False;

  // Validacao basica dos dados de entrada antes de abrir conexao com o banco
  TokenLimpo      := Trim(ADados.Token);
  IdOperacaoLimpa := Trim(ADados.IdOperacao);
  if (ADados.CodLoja <= 0) or (TokenLimpo = '') or (IdOperacaoLimpa = '') then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'token, idOperacao e codLoja sao obrigatorios.';
    Exit;
  end;

  if Length(ADados.Itens) = 0 then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'ITENS_OBRIGATORIOS';
    Result.MensagemErro := 'Informe ao menos um item conferido para finalizar.';
    Exit;
  end;

  // Busca a conferencia com seus itens para validar sessao e comparar quantidades
  Conferencia := FRepository.BuscarPeloTokenELoja(TokenLimpo, ADados.CodLoja, ACorrelationId);
  try
    if Conferencia = nil then
    begin
      Result.HttpStatus := 404;
      Result.CodigoErro := 'CONFERENCIA_NAO_ENCONTRADA';
      Result.MensagemErro := 'Conferencia nao encontrada.';
      Exit;
    end;

    // evita reprocessar ja finalizada cancelada
    StatusAtual := UpperCase(Trim(Conferencia.Status));
    if StatusAtual <> 'EM_CONFERENCIA' then
    begin
      TLogger.Aviso(Format('Service: conferencia %d com status %s nao pode ser finalizada.',[Conferencia.Codigo, Conferencia.Status]), ACorrelationId);
      Result.HttpStatus := 409;
      Result.CodigoErro := 'STATUS_INVALIDO';
      Result.MensagemErro := 'Conferencia com status ' + StatusAtual + ' nao pode ser finalizada.';
      Exit;
    end;

    // Valida se o CodOperacaoApp bate
    if not SameText(Trim(Conferencia.CodOperacaoApp), IdOperacaoLimpa) then
    begin
      TLogger.Aviso(Format('Service: tentativa de finalizar conferencia %d com idOperacao divergente (esperado=%s, recebido=%s).',[Conferencia.Codigo, Conferencia.CodOperacaoApp, IdOperacaoLimpa]), ACorrelationId);
      Result.HttpStatus := 409;
      Result.CodigoErro := 'CONFERENCIA_EM_USO';
      Result.MensagemErro := 'Esta conferencia pertence a outra operacao.';
      Exit;
    end;

    // Persiste atualizacoes dos itens e do cabecalho dentro da mesma transacao
    Transacao := TTransacao.Create(ACorrelationId);
    try
      Transacao.Iniciar;
      try
        if VerificarDivergenciaItensAppEERP(Conferencia.Codigo, Conferencia.Itens,ADados.Itens, ACorrelationId, Transacao.Banco) then
          StatusFinal := 'DIVERGENTE'
        else
          StatusFinal := 'CONFERIDA';
        // Percorrer itens validados e chamar FRepository.AtualizarItemConferenciaFinalizacao(..., Transacao.Banco)
        FRepository.FinalizarCabecalhoConferencia(Conferencia.Codigo, AUserLogado, StatusFinal, ACorrelationId, Transacao.Banco);
        Transacao.Commit;
      except
        Transacao.Rollback;
        raise;
      end;
    finally
      Transacao.Free;
    end;

    TLogger.Info(Format('Service: conferencia %d finalizada com status %s (usuario=%d).',[Conferencia.Codigo, StatusFinal, AUserLogado]), ACorrelationId);

    // Monta retorno de sucesso para o Controller serializar
    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;
    Result.Resposta.Codigo := Conferencia.Codigo;
    Result.Resposta.TokenNota := Conferencia.TokenNota;
    Result.Resposta.IdOperacao := Conferencia.CodOperacaoApp;
    Result.Resposta.CodLoja := Conferencia.CodLoja;
    Result.Resposta.NumeroNF := Conferencia.NumeroNF;
    Result.Resposta.Status := StatusFinal;
  finally
    Conferencia.Free;
  end;
end;


function TConferenciaService.VerificarDivergenciaItensAppEERP(
  ACodigoConferencia: Int64; AConferenciaItens: TObjectList;
  const AItensApp: array of TItemFinalizarConferenciaDTO;
  const ACorrelationId: string; ABanco: TConexaoBanco): Boolean;
var
  I, J: Integer;
  ItemBanco: TConferenciaItemModel;
  QtdApp, QtdEsperada: Double;
  Encontrou: Boolean;
begin
  Result := False;

  for I := 0 to AConferenciaItens.Count - 1 do
  begin
    ItemBanco := TConferenciaItemModel(AConferenciaItens[I]);
    QtdApp := 0;
    Encontrou := False;

    // Soma caso o app envie o mesmo produto quebrado em mais de uma leitura
    for J := 0 to High(AItensApp) do
    begin
      if ((AItensApp[J].CodigoItem > 0) and (AItensApp[J].CodigoItem = ItemBanco.Codigo)) or
             ((AItensApp[J].Item > 0) and (AItensApp[J].Item = ItemBanco.Item)) or
             ((AItensApp[J].CodigoProduto > 0) and (AItensApp[J].CodigoProduto = ItemBanco.CodigoProduto)) then
      begin
            QtdApp := QtdApp + AItensApp[J].QuantidadeConferida;
            Encontrou := True;
      end;
    end;

    QtdEsperada := ItemBanco.QuantidadeEsperada;
    ItemBanco.QuantidadeConferida := QtdApp;

    if (not Encontrou) or (Abs(QtdEsperada - QtdApp) > 0.001) then
    begin
      ItemBanco.Status := 'DIVERGENTE';
      Result := True;
    end
    else
      ItemBanco.Status := 'CONFERIDA';

    // Atualiza o item no banco usando a mesma conexao transacao
    if not FRepository.AtualizarItemConferenciaFinalizacao(ACodigoConferencia,ItemBanco.Codigo,ItemBanco.QuantidadeConferida,ItemBanco.Status,ACorrelationId,ABanco) then
      raise Exception.CreateFmt('Nao foi possivel atualizar o item %d da conferencia %d.',[ItemBanco.Codigo, ACodigoConferencia]);
  end;
end;

function TConferenciaService.ValidarChaveIntegracaoERP(const AChave: string; out ACodLoja: Integer; ACorrelationId: string): Boolean;
begin
  ACodLoja := 0;
  Result := FRepository.ValidarChaveERP(AChave, ACodLoja, ACorrelationId);
end;



end.
