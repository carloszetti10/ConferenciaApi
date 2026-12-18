unit uAuthService;

{$MODE DELPHI}{$H+}

interface

uses
  uAuthDTO, uUsuarioRepository;

type
  (*
    Service de autenticacao.
    TODO: Implementar validacao de credenciais e emissao de JWT quando o modulo for desenvolvido.
  *)
  TAuthService = class
  private
    FRepository: TUsuarioRepository;
  public
    constructor Create;
    destructor Destroy; override;
    function Autenticar(const ADados: TLoginRequestDTO; const ACorrelationId: string): Boolean;
  end;

implementation

constructor TAuthService.Create;
begin
  inherited Create;
  FRepository := TUsuarioRepository.Create;
end;

destructor TAuthService.Destroy;
begin
  FRepository.Free;
  inherited Destroy;
end;

function TAuthService.Autenticar(const ADados: TLoginRequestDTO; const ACorrelationId: string): Boolean;
begin
  Result := False;
  // TODO: Chamar FRepository.BuscarPorLogin e validar senha/gerar JWT.
end;

end.
