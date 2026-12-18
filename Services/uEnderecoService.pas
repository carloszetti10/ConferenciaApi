unit uEnderecoService;

{$MODE DELPHI}{$H+}

interface

uses
  uEnderecoDTO, uEnderecoRepository;

type
  (*
    Service de enderecos de estoque.
    TODO: Implementar regras de validacao e consulta de enderecos.
  *)
  TEnderecoService = class
  private
    FRepository: TEnderecoRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function ConsultarEndereco(const ADados: TConsultaEnderecoDTO; const ACorrelationId: string): Boolean;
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

function TEnderecoService.ConsultarEndereco(const ADados: TConsultaEnderecoDTO; const ACorrelationId: string): Boolean;
begin
  Result := False;
  // TODO: Chamar FRepository.BuscarPorIdentificador.
end;

end.
