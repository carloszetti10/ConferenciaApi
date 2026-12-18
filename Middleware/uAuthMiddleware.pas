unit uAuthMiddleware;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, Horse, uLogger, uErrorMiddleware;

(*
  Estrutura preparada para autenticacao JWT Bearer.
  IMPORTANTE: NAO implementa validacao real de JWT nesta etapa.
  TODO:
    1. Ler cabecalho Authorization: Bearer <token>.
    2. Validar assinatura HS256 usando ConfigApi.JwtSegredo e expiracao.
    3. Popular contexto do usuario autenticado ou responder 401 caso invalido.
*)
procedure AuthMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);

implementation

procedure AuthMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
var
  CorrelationId: string;
  TemBearer: Boolean;
begin
  CorrelationId := ObterCorrelationId(Req);
  TemBearer := Pos('Bearer ', Req.Headers['Authorization']) = 1;

  if TemBearer then
    TLogger.Debug('AuthMiddleware: cabecalho Bearer detectado (validacao JWT pendente).', CorrelationId)
  else
    TLogger.Debug('AuthMiddleware: requisicao sem token (validacao JWT ainda nao ativada).', CorrelationId);

  Next;
end;

end.
