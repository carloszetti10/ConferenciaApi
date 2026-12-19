unit uConferenciaService;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, uConferenciaDTO, uConferenciaRepository, uConfig, uCriptografia, uJwtService, uLogger,
  uValidacoes,uConferenciaModel;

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


  { TConferenciaService }

  TConferenciaService = class
  private
    FRepository: TConferenciaRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function IniciarConferencia(const ADados: TIniciarConferenciaDTO; const ACorrelationId: string; userLogado : Integer): TResultadoIniciarConferencia;
    function GerarToken(const ADados: TGerarTokenDto; const ACorrelationId: string): TResultadoGerarToken;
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
  idOperacaoLimpa, TokenLimpo : String;
  Conferencia: TConferenciaModel;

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



  finally
    Conferencia.Free;
  end;
end;

function TConferenciaService.GerarToken(const ADados: TGerarTokenDto;
  const ACorrelationId: string): TResultadoGerarToken;
var
  NumeroNotaLimpo, TokenGerado: string;
begin
  Result := Default(TResultadoGerarToken);
  Result.Sucesso := False;

  NumeroNotaLimpo := Trim(ADados.NumeroNota);
  if (ADados.CodLoja <= 0) or (NumeroNotaLimpo = '') then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'numeroNota e codLoja sao obrigatorios.';
    Exit;
  end;


  if FRepository.TokenNfeExisteNaLoja(ADados.NumeroNota, ADados.CodLoja, ACorrelationId) then
  begin
    TLogger.Aviso('Service: conflito ao gerar token da nota' + ADados.NumeroNota + ' para loja ' +
      IntToStr(ADados.CodLoja) + '.', ACorrelationId);
    Result.HttpStatus := 409;
    Result.CodigoErro := 'TOKEN_DUPLICADO';
    Result.MensagemErro := 'Conflito ao gerar token. Verifique se ja não existe um tokem para essa nota.';
    Exit;
  end;

  // NFE-A1B2C3D4 (usa UUID do uValidacoes)
  TokenGerado := 'NFE-' + UpperCase(Copy(StringReplace(GerarCorrelationId, '-', '', [rfReplaceAll]), 1, 8));

  FRepository.SalvarTokenConferencia(ADados.CodLoja, NumeroNotaLimpo, TokenGerado, ACorrelationId);

  TLogger.Info(Format('Service: token %s gerado para NF %s (loja=%d).',[TokenGerado, NumeroNotaLimpo, ADados.CodLoja]), ACorrelationId);

  Result.Sucesso := True;
  Result.HttpStatus := 200;
  Result.Resposta.Sucesso := True;
  Result.Resposta.Token := TokenGerado;
  Result.Resposta.NumeroNota := NumeroNotaLimpo;
  Result.Resposta.CodLoja := ADados.CodLoja;
end;

end.
