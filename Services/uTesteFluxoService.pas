unit uTesteFluxoService;

{$MODE DELPHI}{$H+}

interface

uses
  uTesteFluxoRepository, uLogger;

type
  (*
    Service da rota de demonstracao de fluxo (/api/v1/teste-fluxo).
    Orquestra a chamada entre Controller -> Service -> Repository -> Banco -> Logs.
  *)
  TTesteFluxoService = class
  private
    FRepository: TTesteFluxoRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function ExecutarFluxo(const ACorrelationId: string): TResultadoTesteBanco;
  end;

implementation

constructor TTesteFluxoService.Create;
begin
  inherited Create;
  FRepository := TTesteFluxoRepository.Create;
end;

destructor TTesteFluxoService.Destroy;
begin
  FRepository.Free;
  inherited Destroy;
end;

function TTesteFluxoService.ExecutarFluxo(const ACorrelationId: string): TResultadoTesteBanco;
begin
  TLogger.Info('Service (uTesteFluxoService): recebendo chamada do Controller e acionando Repository.', ACorrelationId);
  Result := FRepository.ExecutarTesteBanco(ACorrelationId);
  TLogger.Info('Service (uTesteFluxoService): fluxo concluido, retornando resultado ao Controller.', ACorrelationId);
end;

end.
