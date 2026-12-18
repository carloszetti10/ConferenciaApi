unit uPermissaoMiddleware;

{$MODE DELPHI}{$H+}

interface

uses
  Horse, uLogger, uErrorMiddleware;

(*
  Estrutura preparada para controle de permissoes por perfil.
  IMPORTANTE: NAO implementa regras reais de permissao nesta etapa.
  TODO:
    1. Receber perfis permitidos para a rota.
    2. Comparar com o perfil extraido do token JWT no AuthMiddleware.
    3. Responder 403 caso o usuario nao possua permissao.
*)
procedure PermissaoMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);

implementation

procedure PermissaoMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
var
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  TLogger.Debug('PermissaoMiddleware: verificacao de perfil pendente de implementacao.', CorrelationId);
  Next;
end;

end.
