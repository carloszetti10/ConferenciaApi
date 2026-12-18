unit uPermissaoMiddleware;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, Horse, uLogger, uJsonUtils, uErrorMiddleware,
  uAuthMiddleware, uJwtService, uUsuarioRepository;

const
  PERM_CONFERENCIA_VISUALIZAR = 'CONFERENCIA.VISUALIZAR';
  PERM_CONFERENCIA_INICIAR    = 'CONFERENCIA.INICIAR';
  PERM_CONFERENCIA_GUARDAR    = 'CONFERENCIA.GUARDAR';
  PERM_CONFERENCIA_ESTORNAR   = 'CONFERENCIA.ESTORNAR';
  PERM_CONFERENCIA_FINALIZAR  = 'CONFERENCIA.FINALIZAR';
  PERM_CONFERENCIA_CANCELAR   = 'CONFERENCIA.CANCELAR';
  PERM_CONFERENCIA_LIBERAR    = 'CONFERENCIA.LIBERAR';

procedure ConfigurarRepositorioPermissoes(ARepository: TUsuarioRepository);
procedure ValidarPermissao(Req: THorseRequest; Res: THorseResponse; Next: TNextProc;
  const APermissaoExigida: string);

procedure PermissaoMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure PermissaoConferenciaVisualizar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure PermissaoConferenciaIniciar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure PermissaoConferenciaGuardar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure PermissaoConferenciaEstornar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure PermissaoConferenciaFinalizar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure PermissaoConferenciaCancelar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
procedure PermissaoConferenciaLiberar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);

implementation

type
  TStatusLojaSolicitada = (
    slNaoInformada,
    slValida,
    slInvalida
  );

var
  FRepositorioCustomizado: TUsuarioRepository = nil;

procedure ConfigurarRepositorioPermissoes(ARepository: TUsuarioRepository);
begin
  FRepositorioCustomizado := ARepository;
end;

function ExtrairLojaSolicitada(Req: THorseRequest; out ALoja: Integer): TStatusLojaSolicitada;
var
  ValorHeader, ValorQuery, Valor: string;
begin
  ALoja := 0;
  ValorHeader := Trim(Req.Headers['X-Loja-Id']);
  ValorQuery := Trim(Req.Query['loja']);

  if ValorHeader <> '' then
    Valor := ValorHeader
  else
    Valor := ValorQuery;

  if Valor = '' then
    Exit(slNaoInformada);

  // Rejeita explicitamente valores nao numericos, negativos ou zero em vez de ignorar
  if (not TryStrToInt(Valor, ALoja)) or (ALoja <= 0) then
  begin
    ALoja := 0;
    Exit(slInvalida);
  end;

  Result := slValida;
end;

function PerfilAutorizadoParaOperacao(const APerfil, APermissaoExigida: string): Boolean;
begin
  Result := False;
  if APermissaoExigida = '' then
    Exit(SameText(APerfil, 'SUPERVISOR') or SameText(APerfil, 'ESTOQUISTA'));

  // SUPERVISOR possui acesso completo as operacoes de conferencia
  if SameText(APerfil, 'SUPERVISOR') then
    Exit(True);

  // ESTOQUISTA possui acesso as operacoes operacionais (exceto estornar, cancelar e liberar)
  if SameText(APerfil, 'ESTOQUISTA') then
  begin
    Result := SameText(APermissaoExigida, PERM_CONFERENCIA_VISUALIZAR) or
              SameText(APermissaoExigida, PERM_CONFERENCIA_INICIAR) or
              SameText(APermissaoExigida, PERM_CONFERENCIA_GUARDAR) or
              SameText(APermissaoExigida, PERM_CONFERENCIA_FINALIZAR);
  end;
end;

procedure ValidarPermissao(Req: THorseRequest; Res: THorseResponse; Next: TNextProc;
  const APermissaoExigida: string);
var
  CorrelationId: string;
  Contexto: TContextoUsuario;
  Repo: TUsuarioRepository;
  OwnsRepo: Boolean;
  LojaSolicitada: Integer;
  StatusLoja: TStatusLojaSolicitada;
begin
  CorrelationId := ObterCorrelationId(Req);
  Contexto := ObterUsuarioAutenticado(Req);

  if Contexto = nil then
  begin
    TLogger.Aviso('PermissaoMiddleware: usuario nao autenticado no contexto da requisicao.', CorrelationId);
    EnviarJson(Res, 401, CriarRespostaErro('NAO_AUTENTICADO', 'Usuario nao autenticado.', CorrelationId));
    raise EHorseCallbackInterrupted.Create;
  end;

  if Contexto.Loja <= 0 then
  begin
    TLogger.Aviso(Format('PermissaoMiddleware: token do usuario %d sem loja valida (loja=%d).',
      [Contexto.CodigoUsuario, Contexto.Loja]), CorrelationId);
    EnviarJson(Res, 401, CriarRespostaErro('TOKEN_INVALIDO', 'Loja invalida no token de autenticacao.', CorrelationId));
    raise EHorseCallbackInterrupted.Create;
  end;

  if Assigned(FRepositorioCustomizado) then
  begin
    Repo := FRepositorioCustomizado;
    OwnsRepo := False;
  end
  else
  begin
    Repo := TUsuarioRepository.Create;
    OwnsRepo := True;
  end;

  try
    // Isolamento por loja: rejeita parametro invalido e valida vinculo no servidor
    StatusLoja := ExtrairLojaSolicitada(Req, LojaSolicitada);
    if StatusLoja = slInvalida then
    begin
      TLogger.Aviso(Format('PermissaoMiddleware: parametro de loja invalido enviado pelo usuario %d.',
        [Contexto.CodigoUsuario]), CorrelationId);
      EnviarJson(Res, 400, CriarRespostaErro('LOJA_INVALIDA',
        'Codigo da loja informado e invalido.', CorrelationId));
      raise EHorseCallbackInterrupted.Create;
    end;

    if (StatusLoja = slValida) and (LojaSolicitada <> Contexto.Loja) then
    begin
      if not Repo.UsuarioPossuiAcessoLoja(Contexto.CodigoUsuario, LojaSolicitada, CorrelationId) then
      begin
        TLogger.Aviso(Format('PermissaoMiddleware: usuario %d tentou acessar loja %d (token loja=%d).',
          [Contexto.CodigoUsuario, LojaSolicitada, Contexto.Loja]), CorrelationId);
        EnviarJson(Res, 403, CriarRespostaErro('LOJA_NAO_AUTORIZADA',
          'Usuario nao possui acesso a loja solicitada.', CorrelationId));
        raise EHorseCallbackInterrupted.Create;
      end;
    end;

    // Controle de acesso baseado nos perfis SUPERVISOR e ESTOQUISTA
    if not PerfilAutorizadoParaOperacao(Contexto.Perfil, APermissaoExigida) then
    begin
      TLogger.Aviso(Format('PermissaoMiddleware: usuario %d (perfil=%s) sem permissao para "%s".',
        [Contexto.CodigoUsuario, Contexto.Perfil, APermissaoExigida]), CorrelationId);
      EnviarJson(Res, 403, CriarRespostaErro('ACESSO_NEGADO',
        'Perfil do usuario nao possui permissao para esta operacao.', CorrelationId));
      raise EHorseCallbackInterrupted.Create;
    end;
  finally
    if OwnsRepo then
      Repo.Free;
  end;

  Next;
end;

procedure PermissaoMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, '');
end;

procedure PermissaoConferenciaVisualizar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, PERM_CONFERENCIA_VISUALIZAR);
end;

procedure PermissaoConferenciaIniciar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, PERM_CONFERENCIA_INICIAR);
end;

procedure PermissaoConferenciaGuardar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, PERM_CONFERENCIA_GUARDAR);
end;

procedure PermissaoConferenciaEstornar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, PERM_CONFERENCIA_ESTORNAR);
end;

procedure PermissaoConferenciaFinalizar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, PERM_CONFERENCIA_FINALIZAR);
end;

procedure PermissaoConferenciaCancelar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, PERM_CONFERENCIA_CANCELAR);
end;

procedure PermissaoConferenciaLiberar(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
begin
  ValidarPermissao(Req, Res, Next, PERM_CONFERENCIA_LIBERAR);
end;

end.
