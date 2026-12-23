unit uAuthMiddleware;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, Horse, uConfig, uLogger, uJsonUtils, uErrorMiddleware, uJwtService;

procedure AuthMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure AuthOuIntegracaoMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
function ObterUsuarioAutenticado(Req: THorseRequest): TContextoUsuario;

implementation

function ObterUsuarioAutenticado(Req: THorseRequest): TContextoUsuario;
begin
  Result := nil;
  if Assigned(Req) then
    Result := Req.Session<TContextoUsuario>;
end;

procedure AuthMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
var
  CorrelationId, AuthHeader, Token, CodigoErro: string;
  Validacao: TResultadoValidacaoJwt;
  Contexto: TContextoUsuario;
begin
  CorrelationId := ObterCorrelationId(Req);
  AuthHeader := Trim(Req.Headers['Authorization']);

  if AuthHeader = '' then
  begin
    TLogger.Aviso('AuthMiddleware: cabecalho Authorization ausente.', CorrelationId);
    EnviarJson(Res, 401, CriarRespostaErro('TOKEN_AUSENTE', 'Token de autenticacao nao informado.', CorrelationId));
    raise EHorseCallbackInterrupted.Create;
  end;

  if (Length(AuthHeader) <= 7) or (not SameText(Copy(AuthHeader, 1, 7), 'Bearer ')) then
  begin
    TLogger.Aviso('AuthMiddleware: esquema de autenticacao invalido (esperado Bearer).', CorrelationId);
    EnviarJson(Res, 401, CriarRespostaErro('TOKEN_INVALIDO', 'Esquema de autenticacao invalido.', CorrelationId));
    raise EHorseCallbackInterrupted.Create;
  end;

  Token := Trim(Copy(AuthHeader, 8, MaxInt));
  if Token = '' then
  begin
    TLogger.Aviso('AuthMiddleware: token Bearer vazio.', CorrelationId);
    EnviarJson(Res, 401, CriarRespostaErro('TOKEN_AUSENTE', 'Token de autenticacao vazio.', CorrelationId));
    raise EHorseCallbackInterrupted.Create;
  end;

  Validacao := TJwtService.ValidarToken(Token, ConfigApi.JwtSegredo);
  if not Validacao.Valido then
  begin
    if Validacao.Status = jwtSegredoNaoConfigurado then
    begin
      TLogger.Erro('AuthMiddleware: ' + Validacao.MensagemErro, CorrelationId);
      EnviarJson(Res, 500, CriarRespostaErro('CONFIGURACAO_JWT_INVALIDA',
        'Autenticacao indisponivel por configuracao incompleta.', CorrelationId));
      raise EHorseCallbackInterrupted.Create;
    end;

    if Validacao.Status = jwtExpirado then
      CodigoErro := 'TOKEN_EXPIRADO'
    else
      CodigoErro := 'TOKEN_INVALIDO';

    TLogger.Aviso('AuthMiddleware: rejeitado (' + CodigoErro + '): ' + Validacao.MensagemErro, CorrelationId);
    EnviarJson(Res, 401, CriarRespostaErro(CodigoErro, Validacao.MensagemErro, CorrelationId));
    raise EHorseCallbackInterrupted.Create;
  end;

  Contexto := TContextoUsuario.Create;
  Contexto.CodigoUsuario := Validacao.Dados.CodigoUsuario;
  Contexto.Nome := Validacao.Dados.Nome;
  Contexto.Loja := Validacao.Dados.Loja;
  Contexto.Perfil := Validacao.Dados.Perfil;
  Contexto.Jti := Validacao.Dados.Jti;
  Contexto.ExpiraEm := Validacao.Dados.ExpiraEm;

  // AOwnsSession = True garante liberacao automatica ao fim da requisicao
  Req.Session(Contexto, True);

  TLogger.Debug(Format('AuthMiddleware: usuario %d autenticado (loja=%d, perfil=%s).',[Contexto.CodigoUsuario, Contexto.Loja, Contexto.Perfil]), CorrelationId);

  Next;
end;

procedure AuthOuIntegracaoMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  if Trim(Req.Headers['X-Integracao-Key']) <> '' then
    Next
  else
    AuthMiddleware(Req, Res, Next);
end;

end.
