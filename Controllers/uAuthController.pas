unit uAuthController;

{$MODE DELPHI}{$H+}

interface

uses
  fpjson, Horse, uAuthDTO, uAuthService, uJsonUtils, uErrorMiddleware;

procedure PostLogin(Req: THorseRequest; Res: THorseResponse);

implementation

procedure PostLogin(Req: THorseRequest; Res: THorseResponse);
var
  Service: TAuthService;
  Dto: TLoginRequestDTO;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.Usuario := '';
  Dto.Senha := '';

  Service := TAuthService.Create;
  try
    Service.Autenticar(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  EnviarJson(Res, 501, CriarRespostaErro('NAO_IMPLEMENTADO', 'Endpoint de autenticacao ainda nao implementado.', CorrelationId));
end;

end.
