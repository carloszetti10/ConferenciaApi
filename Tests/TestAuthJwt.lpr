program TestAuthJwt;

{$MODE DELPHI}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Classes, SysUtils, fpjson, jsonparser, fphttpclient, Horse, base64, fpjwt,
  uConfig, uCriptografia, uJwtService, uPermissoes, uAuthDTO,
  uUsuarioModel, uUsuarioRepository, uAuthService, uAuthController,
  uErrorMiddleware, uAuthMiddleware, uPermissaoMiddleware, uJsonUtils;

type
  { Repositorio mockado para validar fluxos enquanto a tabela real do ERP nao e mapeada }
  TMockUsuarioRepository = class(TUsuarioRepository)
  public
    function BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel; override;
    function BuscarPermissoesUsuario(ACodigoUsuario, ACodigoLoja: Integer;
      const ACorrelationId: string): TStringArray; override;
    function UsuarioPossuiAcessoLoja(ACodigoUsuario, ACodigoLoja: Integer;
      const ACorrelationId: string): Boolean; override;
    function BuscarDadosLoja(ACodigoLoja: Integer; const ACorrelationId: string;
      out ADadosLoja: TDadosLojaModel): Boolean; override;
  end;

  TThreadServidorTeste = class(TThread)
  protected
    procedure Execute; override;
  end;

  { Thread auxiliar para testar requisicoes HTTP simultaneas com usuarios/lojas diferentes }
  TThreadClienteConcorrente = class(TThread)
  private
    FUrl: string;
    FToken: string;
    FStatusHttp: Integer;
    FCorpo: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const AUrl, AToken: string);
    property StatusHttp: Integer read FStatusHttp;
    property Corpo: string read FCorpo;
  end;

procedure TThreadServidorTeste.Execute;
begin
  THorse.Listen(19090);
end;

function FazerRequisicaoHttp(const AMetodo, AUrl, AToken, ACorpoEnvio: string;
  const ALojaHeader: string; out AStatus: Integer): string;
var
  Cli: TFPHTTPClient;
  SSResp, SSReq: TStringStream;
begin
  Result := '';
  AStatus := 0;
  Cli := TFPHTTPClient.Create(nil);
  SSResp := TStringStream.Create('');
  SSReq := nil;
  try
    Cli.AllowRedirect := False;
    if AToken <> '' then
      Cli.AddHeader('Authorization', 'Bearer ' + AToken);
    if ALojaHeader <> '' then
      Cli.AddHeader('X-Loja-Id', ALojaHeader);
    if AMetodo = 'POST' then
    begin
      Cli.AddHeader('Content-Type', 'application/json');
      SSReq := TStringStream.Create(ACorpoEnvio);
      Cli.RequestBody := SSReq;
    end;
    Cli.HTTPMethod(AMetodo, AUrl, SSResp, []);
    AStatus := Cli.ResponseStatusCode;
    Result := SSResp.DataString;
  finally
    SSReq.Free;
    SSResp.Free;
    Cli.Free;
  end;
end;

constructor TThreadClienteConcorrente.Create(const AUrl, AToken: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FUrl := AUrl;
  FToken := AToken;
  FStatusHttp := 0;
  FCorpo := '';
end;

procedure TThreadClienteConcorrente.Execute;
begin
  FCorpo := FazerRequisicaoHttp('GET', FUrl, FToken, '', '', FStatusHttp);
end;

function TMockUsuarioRepository.BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel;
var
  Perms: TStringArray;
  Lojas: TIntegerArray;
begin
  Result := nil;
  if SameText(ALogin, 'operador') then
  begin
    Result := TUsuarioModel.Create;
    Result.Codigo := 42;
    Result.Login := 'PAULO';
    Result.Nome := 'Paulo Cesar';
    Result.Perfil := 'ESTOQUISTA';
    Result.SenhaHash := CalcularSha256Hex('SenhaForte123');
    Result.LojaPadrao := 1;
    SetLength(Lojas, 1);
    Lojas[0] := 1;
    Result.LojasPermitidas := Lojas;
    SetLength(Perms, 1);
    Perms[0] := PERM_CONFERENCIA_VISUALIZAR;
    Result.Permissoes := Perms;
    Result.Ativo := True;
  end
  else if SameText(ALogin, 'operador2') then
  begin
    Result := TUsuarioModel.Create;
    Result.Codigo := 25;
    Result.Login := 'operador2';
    Result.Nome := 'Operador Loja 2';
    Result.SenhaHash := CalcularSha256Hex('SenhaForte123');
    Result.LojaPadrao := 2;
    SetLength(Lojas, 1);
    Lojas[0] := 2;
    Result.LojasPermitidas := Lojas;
    SetLength(Perms, 1);
    Perms[0] := PERM_CONFERENCIA_VISUALIZAR;
    Result.Permissoes := Perms;
    Result.Ativo := True;
  end
  else if SameText(ALogin, 'inativo') then
  begin
    Result := TUsuarioModel.Create;
    Result.Codigo := 20;
    Result.Login := 'inativo';
    Result.Nome := 'Operador Inativo';
    Result.SenhaHash := CalcularSha256Hex('SenhaForte123');
    Result.LojaPadrao := 1;
    Result.Ativo := False;
  end;
end;

function TMockUsuarioRepository.BuscarPermissoesUsuario(ACodigoUsuario, ACodigoLoja: Integer;
  const ACorrelationId: string): TStringArray;
begin
  Result := nil;
  SetLength(Result, 0);
  if ((ACodigoUsuario = 42) and (ACodigoLoja = 1)) or
     ((ACodigoUsuario = 25) and (ACodigoLoja = 2)) then
  begin
    SetLength(Result, 1);
    Result[0] := PERM_CONFERENCIA_VISUALIZAR;
  end;
end;

function TMockUsuarioRepository.UsuarioPossuiAcessoLoja(ACodigoUsuario, ACodigoLoja: Integer;
  const ACorrelationId: string): Boolean;
begin
  Result := ((ACodigoUsuario = 42) and (ACodigoLoja = 1)) or
            ((ACodigoUsuario = 25) and (ACodigoLoja = 2));
end;

function TMockUsuarioRepository.BuscarDadosLoja(ACodigoLoja: Integer; const ACorrelationId: string;
  out ADadosLoja: TDadosLojaModel): Boolean;
begin
  Result := False;
  ADadosLoja := Default(TDadosLojaModel);
  if ACodigoLoja = 1 then
  begin
    ADadosLoja.Codigo := 1;
    ADadosLoja.Nome := '01 - Matriz';
    ADadosLoja.ExigirConferenciaNfEntrada := True;
    Result := True;
  end
  else if ACodigoLoja = 2 then
  begin
    ADadosLoja.Codigo := 2;
    ADadosLoja.Nome := '02 - Filial';
    ADadosLoja.ExigirConferenciaNfEntrada := False;
    Result := True;
  end;
end;

var
  TotalTestes: Integer = 0;
  TotalFalhas: Integer = 0;

procedure AssertTrue(ACondicao: Boolean; const ANomeTeste, ADetalhe: string);
begin
  Inc(TotalTestes);
  if ACondicao then
    Writeln('[PASS] ', ANomeTeste)
  else
  begin
    Inc(TotalFalhas);
    Writeln('[FAIL] ', ANomeTeste, ' -> ', ADetalhe);
  end;
end;

procedure RotaTesteVisualizar(Req: THorseRequest; Res: THorseResponse);
var
  Ctx: TContextoUsuario;
  Json: TJSONObject;
begin
  Ctx := ObterUsuarioAutenticado(Req);
  // Pequeno atraso para aumentar sobreposicao real entre requisicoes simultaneas
  Sleep(40);
  Json := CriarRespostaSucesso('Autorizado');
  Json.Add('codigo', Ctx.CodigoUsuario);
  Json.Add('loja', Ctx.Loja);
  EnviarJson(Res, 200, Json);
end;

procedure RotaTesteIniciar(Req: THorseRequest; Res: THorseResponse);
begin
  EnviarJson(Res, 200, CriarRespostaSucesso('Iniciado'));
end;

function GerarTokenCustomizado(const ASegredo, ATyp: string;
  ACodigoUsuario, ALoja: Integer; AIat, AExp, ANbf: Int64): string;
var
  Jwt: TNortesysJWT;
  Claims: TNortesysClaims;
  HeaderB64, PayloadB64, SigningInput, B64Sig: string;
  SigBytes: TBytes;
  Raw: RawByteString;
begin
  Jwt := TNortesysJWT.Create;
  try
    Jwt.JOSE.alg := 'HS256';
    Jwt.JOSE.typ := ATyp;
    Claims := TNortesysClaims(Jwt.Claims);
    Claims.sub := IntToStr(ACodigoUsuario);
    Claims.nome := 'Paulo Cesar';
    Claims.loja := ALoja;
    Claims.tipo_token := 'access';
    Claims.iat := AIat;
    Claims.exp := AExp;
    Claims.nbf := ANbf;
    Claims.jti := 'jti-custom-teste';
    HeaderB64 := Jwt.JOSE.AsEncodedString;
    PayloadB64 := Jwt.Claims.AsEncodedString;
    SigningInput := HeaderB64 + '.' + PayloadB64;
    SigBytes := CalcularHmacSha256Bytes(UTF8Encode(ASegredo), RawByteString(SigningInput));
    SetLength(Raw, Length(SigBytes));
    Move(SigBytes[0], Raw[1], Length(SigBytes));
    B64Sig := TBaseJWT.Base64ToBase64URL(EncodeStringBase64(Raw));
    Result := SigningInput + '.' + B64Sig;
  finally
    Jwt.Free;
  end;
end;

var
  MockRepo: TMockUsuarioRepository;
  AuthSvc: TAuthService;
  ReqDto: TLoginRequestDTO;
  ResAuth: TResultadoAutenticacao;
  TokenValido, RefreshValido, TokenUser2, TokenAdulterado, TokenExpirado, TokenAlgNone: string;
  TokenLojaZero, TokenNbfFuturo, TokenTypInvalido: string;
  Partes: TStringArray;
  StatusHttp: Integer;
  CorpoHttp: string;
  JsonResp, JsonUser, JsonLoja: TJSONObject;
  ValAccess, ValRefresh: TResultadoValidacaoJwt;
  ThSrv: TThreadServidorTeste;
  ThCli1, ThCli2: TThreadClienteConcorrente;
  Agora: Int64;
begin
  ConfigApi.JwtSegredo := 'ChaveSecretaSuperSeguraParaTestesJWT_2026_Nortesys!';
  ConfigApi.JwtExpiracaoSegundos := 3600;
  ConfigApi.JwtRefreshExpiracaoSegundos := 604800;
  ConfigApi.LogAtivo := False;

  MockRepo := TMockUsuarioRepository.Create;
  AuthSvc := TAuthService.Create(MockRepo, False);
  ConfigurarRepositorioPermissoes(MockRepo);
  ThSrv := nil;
  try
    Writeln('=== Testes de Autenticacao JWT e Permissoes (Contrato Oficial) ===');

    // 1. Login com credenciais validas (usuario 42, PAULO, codLoja 1)
    ReqDto.Usuario := 'operador';
    ReqDto.Senha := 'SenhaForte123';
    ReqDto.CodLoja := 1;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-1');
    AssertTrue(ResAuth.Sucesso and (ResAuth.HttpStatus = 200) and
      (ResAuth.Resposta.Sucesso) and
      (ResAuth.Resposta.AccessToken <> '') and
      (ResAuth.Resposta.RefreshToken <> '') and
      (ResAuth.Resposta.ExpiraEm = 3600) and
      (ResAuth.Resposta.Usuario.Id = '42') and
      (ResAuth.Resposta.Usuario.Usuario = 'PAULO') and
      (ResAuth.Resposta.Usuario.Nome = 'Paulo Cesar') and
      (ResAuth.Resposta.Usuario.Perfil = 'ESTOQUISTA') and
      (ResAuth.Resposta.Loja.Codigo = 1) and
      (ResAuth.Resposta.Loja.Nome = '01 - Matriz') and
      (ResAuth.Resposta.Loja.ExigirConferenciaNfEntrada = True),
      '1. Login com credenciais validas e contrato completo (mock ERP)',
      'Status=' + IntToStr(ResAuth.HttpStatus) + ' Erro=' + ResAuth.CodigoErro);
    TokenValido := ResAuth.Resposta.AccessToken;
    RefreshValido := ResAuth.Resposta.RefreshToken;

    JsonResp := LoginResponseParaJson(ResAuth.Resposta);
    try
      JsonUser := JsonResp.Objects['usuario'];
      JsonLoja := JsonResp.Objects['loja'];
      AssertTrue(JsonResp.Get('sucesso', False) and
        (JsonResp.Get('accessToken', '') <> '') and
        (JsonResp.Get('refreshToken', '') <> '') and
        (JsonResp.Get('expiraEm', 0) = 3600) and
        (JsonUser.Get('id', '') = '42') and
        (JsonUser.Get('usuario', '') = 'PAULO') and
        (JsonUser.Get('perfil', '') = 'ESTOQUISTA') and
        (JsonLoja.Get('codigo', 0) = 1) and
        (JsonLoja.Get('exigirConferenciaNfEntrada', False) = True),
        '1b. Serializacao JSON exatamente no formato do contrato oficial', 'JSON invalido: ' + JsonResp.AsJSON);
    finally
      JsonResp.Free;
    end;

    // 1c. Validacao de accessToken e refreshToken
    ValAccess := TJwtService.ValidarToken(TokenValido, ConfigApi.JwtSegredo);
    ValRefresh := TJwtService.ValidarRefreshToken(RefreshValido, ConfigApi.JwtSegredo);
    AssertTrue(ValAccess.Valido and (ValAccess.Dados.CodigoUsuario = 42) and (ValAccess.Dados.Loja = 1) and
      ValRefresh.Valido and (ValRefresh.Dados.CodigoUsuario = 42) and (ValRefresh.Dados.Loja = 1) and
      (not TJwtService.ValidarToken(RefreshValido, ConfigApi.JwtSegredo).Valido) and
      (not TJwtService.ValidarRefreshToken(RefreshValido + 'X', ConfigApi.JwtSegredo).Valido),
      '1c. AccessToken e RefreshToken validos e isolados por tipo_token',
      'Falha na validacao de access/refresh token');

    // Token do segundo usuario (codigo 25, loja 2) para testes concorrentes
    ReqDto.Usuario := 'operador2';
    ReqDto.Senha := 'SenhaForte123';
    ReqDto.CodLoja := 2;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-1d');
    TokenUser2 := ResAuth.Resposta.AccessToken;

    // 2. Login com senha incorreta
    ReqDto.Usuario := 'operador';
    ReqDto.Senha := 'SenhaErrada';
    ReqDto.CodLoja := 1;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-2');
    AssertTrue((not ResAuth.Sucesso) and (ResAuth.HttpStatus = 401) and (ResAuth.CodigoErro = 'CREDENCIAIS_INVALIDAS'),
      '2. Login com senha incorreta retorna 401',
      'Status=' + IntToStr(ResAuth.HttpStatus));

    // 3. Login com usuario inativo
    ReqDto.Usuario := 'inativo';
    ReqDto.Senha := 'SenhaForte123';
    ReqDto.CodLoja := 1;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-3');
    AssertTrue((not ResAuth.Sucesso) and (ResAuth.HttpStatus = 403) and (ResAuth.CodigoErro = 'USUARIO_INATIVO'),
      '3. Login com usuario inativo retorna 403',
      'Status=' + IntToStr(ResAuth.HttpStatus));

    // 3b. Login com loja nao autorizada
    ReqDto.Usuario := 'operador';
    ReqDto.Senha := 'SenhaForte123';
    ReqDto.CodLoja := 99;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-3b');
    AssertTrue((not ResAuth.Sucesso) and (ResAuth.HttpStatus = 403) and (ResAuth.CodigoErro = 'LOJA_NAO_AUTORIZADA'),
      '3b. Login com codLoja nao autorizada retorna 403 LOJA_NAO_AUTORIZADA',
      'Status=' + IntToStr(ResAuth.HttpStatus));

    // Sobe servidor Horse em porta de teste para validar controller e middlewares HTTP reais
    THorse.Use(ErrorMiddleware);
    THorse.Post('/api/v1/auth/login', PostLogin);
    THorse.Get('/teste/visualizar', [AuthMiddleware, PermissaoConferenciaVisualizar], RotaTesteVisualizar);
    THorse.Get('/teste/iniciar', [AuthMiddleware, PermissaoConferenciaIniciar], RotaTesteIniciar);
    ThSrv := TThreadServidorTeste.Create(False);
    Sleep(300);

    // 4. Requisicao sem token
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', '', '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_AUSENTE', CorpoHttp) > 0),
      '4. Requisicao sem token retorna 401 TOKEN_AUSENTE',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 5. Requisicao com token invalido (assinatura adulterada e alg=none)
    TokenAdulterado := TokenValido + 'X';
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenAdulterado, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '5a. Token com assinatura adulterada retorna 401 TOKEN_INVALIDO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    Partes := TokenValido.Split(['.']);
    TokenAlgNone := TBaseJWT.Base64ToBase64URL(EncodeStringBase64('{"alg":"none","typ":"JWT"}')) +
      '.' + Partes[1] + '.' + Partes[2];
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenAlgNone, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '5b. Token com alg=none rejeitado com 401 TOKEN_INVALIDO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 6. Requisicao com token expirado
    Agora := TJwtService.AgoraUnixUtc;
    TokenExpirado := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWT', 15, 1, Agora - 7200, Agora - 60, 0);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenExpirado, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_EXPIRADO', CorpoHttp) > 0),
      '6. Requisicao com token expirado retorna 401 TOKEN_EXPIRADO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 7 & 9. Requisicao com token valido + usuario com permissao
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenValido, '', '', StatusHttp);
    AssertTrue((StatusHttp = 200) and (Pos('"codigo"', CorpoHttp) > 0) and (Pos('42', CorpoHttp) > 0),
      '7 e 9. Token valido e usuario com permissao CONFERENCIA.VISUALIZAR retorna 200',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 7b. RefreshToken nao pode ser aceito como AccessToken em rotas protegidas
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', RefreshValido, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '7b. RefreshToken rejeitado como AccessToken no AuthMiddleware (401)',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 8. Usuario sem permissao
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/iniciar', TokenValido, '', '', StatusHttp);
    AssertTrue((StatusHttp = 403) and (Pos('ACESSO_NEGADO', CorpoHttp) > 0),
      '8. Usuario sem permissao CONFERENCIA.INICIAR retorna 403 ACESSO_NEGADO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 10. Usuario tentando acessar outra loja via header
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenValido, '', '99', StatusHttp);
    AssertTrue((StatusHttp = 403) and (Pos('LOJA_NAO_AUTORIZADA', CorpoHttp) > 0),
      '10. Usuario tentando acessar outra loja (99) retorna 403 LOJA_NAO_AUTORIZADA',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // --- ETAPA 2: Novos testes adicionados apos auditoria ---

    // 11 e 12. Duas requisicoes simultaneas com usuarios e lojas diferentes
    ThCli1 := TThreadClienteConcorrente.Create('http://127.0.0.1:19090/teste/visualizar', TokenValido);
    ThCli2 := TThreadClienteConcorrente.Create('http://127.0.0.1:19090/teste/visualizar', TokenUser2);
    try
      ThCli1.Start;
      ThCli2.Start;
      ThCli1.WaitFor;
      ThCli2.WaitFor;
      AssertTrue((ThCli1.StatusHttp = 200) and (Pos('42', ThCli1.Corpo) > 0) and (Pos('"loja" : 1', ThCli1.Corpo) > 0) and
                 (ThCli2.StatusHttp = 200) and (Pos('25', ThCli2.Corpo) > 0) and (Pos('"loja" : 2', ThCli2.Corpo) > 0),
        '11 e 12. Requisicoes simultaneas com usuarios/lojas diferentes isolam contexto',
        'Cli1=' + ThCli1.Corpo + ' Cli2=' + ThCli2.Corpo);
    finally
      ThCli1.Free;
      ThCli2.Free;
    end;

    // 13. POST /api/v1/auth/login via HTTP real (sem mock no controller -> 501 mapeamento pendente)
    CorpoHttp := FazerRequisicaoHttp('POST', 'http://127.0.0.1:19090/api/v1/auth/login', '',
      '{"usuario":"PAULO","senha":"SenhaForte123","codLoja":1}', '', StatusHttp);
    AssertTrue((StatusHttp = 501) and (Pos('MAPEAMENTO_PENDENTE', CorpoHttp) > 0),
      '13. POST /api/v1/auth/login HTTP real chega ao repositorio e sinaliza 501 MAPEAMENTO_PENDENTE',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 14. Body JSON vazio no POST /api/v1/auth/login
    CorpoHttp := FazerRequisicaoHttp('POST', 'http://127.0.0.1:19090/api/v1/auth/login', '', '', '', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('DADOS_INVALIDOS', CorpoHttp) > 0),
      '14. POST /api/v1/auth/login com body JSON vazio retorna 400 DADOS_INVALIDOS',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 15. Body JSON malformado no POST /api/v1/auth/login
    CorpoHttp := FazerRequisicaoHttp('POST', 'http://127.0.0.1:19090/api/v1/auth/login', '', '{json_invalido', '', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('JSON_INVALIDO', CorpoHttp) > 0),
      '15. POST /api/v1/auth/login com body JSON malformado retorna 400 JSON_INVALIDO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 16. X-Loja-Id nao numerico
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenValido, '', 'abc', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('LOJA_INVALIDA', CorpoHttp) > 0),
      '16. X-Loja-Id nao numerico retorna 400 LOJA_INVALIDA',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 17. X-Loja-Id negativo
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenValido, '', '-5', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('LOJA_INVALIDA', CorpoHttp) > 0),
      '17. X-Loja-Id negativo retorna 400 LOJA_INVALIDA',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 18. X-Loja-Id igual a zero
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenValido, '', '0', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('LOJA_INVALIDA', CorpoHttp) > 0),
      '18. X-Loja-Id igual a zero retorna 400 LOJA_INVALIDA',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 19. Query ?loja=99
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar?loja=99', TokenValido, '', '', StatusHttp);
    AssertTrue((StatusHttp = 403) and (Pos('LOJA_NAO_AUTORIZADA', CorpoHttp) > 0),
      '19. Query ?loja=99 retorna 403 LOJA_NAO_AUTORIZADA',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 20. Token com claim loja igual a zero
    TokenLojaZero := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWT', 15, 0, Agora, Agora + 3600, 0);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenLojaZero, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '20. Token com claim loja=0 retorna 401 TOKEN_INVALIDO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 21. Token com nbf no futuro
    TokenNbfFuturo := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWT', 15, 1, Agora, Agora + 7200, Agora + 3600);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenNbfFuturo, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '21. Token com nbf no futuro retorna 401 TOKEN_INVALIDO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    // 22. Token com typ diferente de JWT
    TokenTypInvalido := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWE', 15, 1, Agora, Agora + 3600, 0);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenTypInvalido, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '22. Token com typ diferente de JWT retorna 401 TOKEN_INVALIDO',
      'Status=' + IntToStr(StatusHttp) + ' Corpo=' + CorpoHttp);

    Writeln('----------------------------------------------------------');
    Writeln(Format('Resumo: %d testes executados, %d falhas.', [TotalTestes, TotalFalhas]));
    if TotalFalhas > 0 then
      ExitCode := 1;
  finally
    if Assigned(ThSrv) then
    begin
      THorse.StopListen;
      ThSrv.WaitFor;
      ThSrv.Free;
    end;
    ConfigurarRepositorioPermissoes(nil);
    AuthSvc.Free;
    MockRepo.Free;
  end;
end.
