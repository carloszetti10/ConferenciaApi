unit uConferenciaService;

{$MODE DELPHI}{$H+}

interface

uses
  uConferenciaDTO, uConferenciaRepository;

type
  (*
    Service de conferencias de estoque.
    TODO: Implementar fluxo de conferencia cega, recontagem, finalizacao e estorno.
  *)

  { TConferenciaService }

  TConferenciaService = class
  private
    FRepository: TConferenciaRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function IniciarConferencia(const ADados: TIniciarConferenciaDTO; const ACorrelationId: string): Boolean;
    function GerarToken(const ADados: TGerarTokenDto; const ACorrelationId: string): String;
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

function TConferenciaService.IniciarConferencia(const ADados: TIniciarConferenciaDTO; const ACorrelationId: string): Boolean;
begin
  Result := False;
  // TODO: Implementar inicio de conferencia usando FRepository.
end;

function TConferenciaService.GerarToken(const ADados: TGerarTokenDto;
  const ACorrelationId: string): String;
const
MAX_TENTATIVAS = 10;
var
  Tentativas: Integer;
  TokenGerado: string;
begin
  if ADados.CodLoja <= 0 then
    raise Exception.Create('Codigo da loja invalido.');
  if Trim(ADados.NumeroNota) = '' then
    raise Exception.Create('Numero da nota obrigatorio.');

    Tentativas := 0;
  repeat
    Inc(Tentativas);
    if Tentativas > MAX_TENTATIVAS then
      raise Exception.Create('Nao foi possivel gerar um token unico para a loja.');

      // Ex.: NFE-A1B2C3D4 (usa UUID do uValidacoes)
    TokenGerado := 'NFE-' + UpperCase(Copy(StringReplace(GerarCorrelationId, '-', '', [rfReplaceAll]), 1, 8));
  until not FRepository.TokenExisteNaLoja(TokenGerado, ADados.CodLoja, ACorrelationId);

    FRepository.SalvarTokenConferencia(ADados.CodLoja, ADados.NumeroNota, TokenGerado, ACorrelationId);

    TLogger.Info(Format('Service: token %s gerado para NF %s (loja=%d).',[TokenGerado, ADados.NumeroNota, ADados.CodLoja]), ACorrelationId);

    Result := TokenGerado;
end;

end.
