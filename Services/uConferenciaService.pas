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
  TConferenciaService = class
  private
    FRepository: TConferenciaRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function IniciarConferencia(const ADados: TIniciarConferenciaDTO; const ACorrelationId: string): Boolean;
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

end.
