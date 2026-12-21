unit uEnderecoService;

{$mode Delphi}

interface

uses
  SysUtils, uEnderecoDTO, uEnderecoModel, uEnderecoRepository, uLogger, uTrasacao, uConfig, uCriptografia,uDatabase;

type
  TResultadoSincronizarEndereco = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TSincronizarEnderecoResponseDTO;
  end;

  { TEnderecoService }

  TEnderecoService = class
  private
    FRepository: TEnderecoRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function SincronizarEndereco(const ADados: TSincronizarEnderecoDTO; const ACorrelationId: string; ABanco: TConexaoBanco = nil): TResultadoSincronizarEndereco;

  end;

implementation

constructor TEnderecoService.Create;
begin
  inherited Create;
  FRepository := TEnderecoRepository.Create;
end;

destructor TEnderecoService.Destroy;
begin
  FRepository.Free;
  inherited Destroy;
end;

function GerarCodigoEtiquetaSeguro(ACodLoja: Integer; const ABloco, ARua, Aplat, AAndar: string): string;
  var
    DadosCanonic, Segredo: string;
    HmacBytes: TBytes;
    I: Integer;
    HexCurto: string;
  begin
    Segredo := Trim(ConfigApi.JwtSegredo);
    if Segredo = '' then
      raise Exception.Create('Segredo de criptografia nao configurado ([JWT] SEGREDO).');

    // Normaliza os campos para evitar diferencas por espaco/minuscula
    DadosCanonic := Format('%d|%s|%s|%s|%s', [
      ACodLoja,
      UpperCase(Trim(ABloco)),
      UpperCase(Trim(ARua)),
      UpperCase(Trim(Aplat)),
      UpperCase(Trim(AAndar))
    ]);

    // Gera HMAC-SHA256 (32 bytes) com chave secreta do servidor (Windows CNG / bcrypt.dll)
    HmacBytes := CalcularHmacSha256Bytes(UTF8Encode(Segredo), UTF8Encode(DadosCanonic));

    // Pega os primeiros 6 bytes (12 caracteres hex) -> suficiente para etiqueta curta
    // ideal para codigo de barras Code128 ou QR Code (16 chars no total: END-XXXXXXXXXXXX)
    HexCurto := '';
    for I := 0 to 5 do
      HexCurto := HexCurto + UpperCase(IntToHex(HmacBytes[I], 2));

    Result := 'END-' + HexCurto;
  end;



function TEnderecoService.SincronizarEndereco(
  const ADados: TSincronizarEnderecoDTO; const ACorrelationId: string;
  ABanco: TConexaoBanco): TResultadoSincronizarEndereco;
var
  DadosErp: TDadosEnderecoErp;
  Endereco: TEnderecoModel;
  IdEndereco: Int64;
  CodigoEtiqueta: string;
  Transacao: TTransacao;
  BancoAtivo: TConexaoBanco;
begin
  Result := Default(TResultadoSincronizarEndereco);
  Result.Sucesso := False;

  if ADados.CodLoja <= 0 then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'LOJA_INVALIDA';
    Result.MensagemErro := 'Codigo da loja invalido.';
    Exit;
  end;

  if ADados.IdProduto <= 0 then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'idProduto e obrigatorio e deve ser maior que zero.';
    Exit;
  end;

  //busca endereco do erp
  DadosErp := FRepository.BuscarEnderecoProdutoErp(ADados.CodLoja, ADados.IdProduto, ACorrelationId);

  if not DadosErp.ProdutoEncontrado then
  begin
    TLogger.Aviso(Format('EnderecoService: produto %d nao encontrado na loja %d.',[ADados.IdProduto, ADados.CodLoja]), ACorrelationId);
    Result.HttpStatus := 404;
    Result.CodigoErro := 'PRODUTO_NAO_ENCONTRADO';
    Result.MensagemErro := 'Produto nao encontrado.';
    Exit;
  end;

  if (DadosErp.Bloco = '') and (DadosErp.Rua = '') and (DadosErp.Platel = '') and (DadosErp.Andar = '')then
  begin
    TLogger.Aviso(Format('EnderecoService: produto %d (loja=%d) sem endereco no ERP.',[ADados.IdProduto, ADados.CodLoja]), ACorrelationId);
    Result.HttpStatus := 422;
    Result.CodigoErro := 'PRODUTO_SEM_ENDERECO';
    Result.MensagemErro := 'Produto nao possui endereco cadastrado no ERP.';
    Exit;
  end;

  Endereco := nil;
  Transacao := nil;
  if ABanco <> nil then
    BancoAtivo := ABanco
  else
  begin
    Transacao := TTransacao.Create(ACorrelationId);
    Transacao.Iniciar;
    BancoAtivo := Transacao.Banco;
  end;

  try
    try
      //verifica se ja tem o endereco cadastrado
      Endereco := FRepository.BuscarPorLocal(ADados.CodLoja, DadosErp.Bloco, DadosErp.Rua, DadosErp.Platel, DadosErp.Andar, ACorrelationId, BancoAtivo);

      if Endereco <> nil then
      begin
        Result.Resposta.Reutilizado := True;
      end
      else
      begin
        // Formato padrao da etiqueta respeitando UQ_ENDERECOS_ETIQUETA; ajuste se o ERP definir outro padrao
        //CodigoEtiqueta := Format('%d-%s-%s',[ADados.CodLoja, DadosErp.Bloco, DadosErp.Rua]);

        CodigoEtiqueta := GerarCodigoEtiquetaSeguro(ADados.CodLoja, DadosErp.Bloco, DadosErp.Rua, DadosErp.Platel, DadosErp.Andar);

        IdEndereco := FRepository.InserirEndereco(ADados.CodLoja, DadosErp.Bloco, DadosErp.Rua, DadosErp.Platel, DadosErp.Andar, CodigoEtiqueta, ACorrelationId, BancoAtivo);

        Endereco := TEnderecoModel.Create;
        Endereco.Codigo := IdEndereco;
        Endereco.CodLoja := ADados.CodLoja;
        Endereco.Bloco := DadosErp.Bloco;
        Endereco.Rua := DadosErp.Rua;
        Endereco.Platel := DadosErp.Platel;
        Endereco.Andar := DadosErp.Andar;
        Endereco.CodigoEtiqueta := CodigoEtiqueta;
        Result.Resposta.Reutilizado := False;
      end;

      if Transacao <> nil then
        Transacao.Commit;
    except
      if Transacao <> nil then
        Transacao.Rollback;
      FreeAndNil(Endereco);
      raise;
    end;
  finally
    Transacao.Free;
  end;


  TLogger.Info(Format('EnderecoService: produto %d sincronizado com endereco %d (loja=%d, reutilizado=%s).',[ADados.IdProduto, Endereco.Codigo, ADados.CodLoja, BoolToStr(Result.Resposta.Reutilizado, True)]),ACorrelationId);

  Result.Sucesso := True;
  Result.HttpStatus := 200;
  Result.Resposta.Sucesso := True;
  Result.Resposta.IdProduto := ADados.IdProduto;
  Result.Resposta.CodLoja := ADados.CodLoja;
  // Transfere a posse para o DTO de resposta (Controller libera no finally)
  Result.Resposta.Endereco := Endereco;
end;


end.
