program TestAuthJwt;

{$MODE DELPHI}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Classes, SysUtils, fpjson, jsonparser, fphttpclient, Horse, base64, fpjwt,
  uConfig, uCriptografia, uJwtService, uAuthDTO,
  uUsuarioModel, uUsuarioRepository, uAuthService, uAuthController,
  uErrorMiddleware, uAuthMiddleware, uPermissaoMiddleware, uJsonUtils;

type
  { Repositorio mockado simulando registros da tabela USUARIONEW para testes isolados }
  TMockUsuarioRepository = class(TUsuarioRepository)
  public
    function BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel; override;
    function BuscarPorCodigo(ACodigoUsuario: Integer; const ACorrelationId: string): TUsuarioModel; override;
    function UsuarioPossuiAcessoLoja(ACodigoUsuario, ACodigoLoja: Integer;
      const ACorrelationId: string): Boolean; override;
    function BuscarDadosLoja(ACodigoLoja: Integer; const ACorrelationId: string;
      out ADadosLoja: TDadosLojaModel): Boolean; override;
  end;

  TThreadServidorTeste = class(TThread)
  protected
    procedure Execute; override;
  end;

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
begin
  Result := nil;
  if SameText(ALogin, 'PAULO') then
  begin
    Result := TUsuarioModel.Create;
    Result.Codigo := 42;
    Result.Login := 'PAULO';
    Result.Nome := 'Paulo Cesar';
    // MD5 padrao USUARIONEW (hex)
    Result.SenhaHash := CalcularMd5Hex('SenhaForte123');
    Result.LojaPadrao := 1;
    Result.Perfil := 'SUPERVISOR';
  end
  else if SameText(ALogin, 'JOAO') then
  begin
    Result := TUsuarioModel.Create;
    Result.Codigo := 25;
    Result.Login := 'JOAO';
    Result.Nome := 'JOAO';
    Result.SenhaHash := UpperCase(CalcularMd5Hex('SenhaForte123'));
    Result.LojaPadrao := 2;
    Result.Perfil := 'ESTOQUISTA';
  end;
end;

function TMockUsuarioRepository.BuscarPorCodigo(ACodigoUsuario: Integer;
  const ACorrelationId: string): TUsuarioModel;
begin
  Result := nil;
  if ACodigoUsuario = 42 then
    Result := BuscarPorLogin('PAULO', ACorrelationId)
  else if ACodigoUsuario = 25 then
    Result := BuscarPorLogin('JOAO', ACorrelationId);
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
    ADadosLoja.ExigirConferenciaNfEntrada := False;
    Result := True;
  end
  else if ACodigoLoja = 2 then
  begin
    ADadosLoja.Codigo := 2;
    ADadosLoja.Nome := '02 - Filial';
    ADadosLoja.ExigirConferenciaNfEntrada := True;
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
  Sleep(40);
  Json := CriarRespostaSucesso('Autorizado');
  Json.Add('codigo', Ctx.CodigoUsuario);
  Json.Add('loja', Ctx.Loja);
  Json.Add('perfil', Ctx.Perfil);
  EnviarJson(Res, 200, Json);
end;

procedure RotaTesteEstornar(Req: THorseRequest; Res: THorseResponse);
begin
  EnviarJson(Res, 200, CriarRespostaSucesso('Estornado'));
end;

function GerarTokenCustomizado(const ASegredo, ATyp, APerfil: string;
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
    Claims.nome := 'PAULO';
    Claims.loja := ALoja;
    Claims.perfil := APerfil;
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
  RefreshDto: TRefreshRequestDTO;
  ResRefresh: TResultadoRefresh;
  TokenSupervisor, TokenEstoquista, RefreshValido, TokenAdulterado, TokenExpirado, TokenAlgNone: string;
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
    Writeln('=== Testes de Autenticacao JWT USUARIONEW (Contrato Oficial) ===');

    // 1. Login valido SUPERVISOR (PAULO, codigo 42, codLoja 1, MD5)
    ReqDto.Usuario := 'PAULO';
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
      (ResAuth.Resposta.Usuario.Perfil = 'SUPERVISOR') and
      (ResAuth.Resposta.Loja.Codigo = 1) and
      (ResAuth.Resposta.Loja.Nome = '01 - Matriz') and
      (ResAuth.Resposta.Loja.ExigirConferenciaNfEntrada = False),
      '1. Login SUPERVISOR com MD5, USUARIONEW e loja (mock)',
      'Status=' + IntToStr(ResAuth.HttpStatus) + ' Erro=' + ResAuth.CodigoErro);
    TokenSupervisor := ResAuth.Resposta.AccessToken;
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
        (JsonUser.Get('nome', '') = 'Paulo Cesar') and
        (JsonUser.Get('perfil', '') = 'SUPERVISOR') and
        (JsonLoja.Get('codigo', 0) = 1) and
        (JsonLoja.Get('nome', '') = '01 - Matriz') and
        (JsonLoja.Get('exigirConferenciaNfEntrada', True) = False),
        '1b. Serializacao JSON exatamente no formato solicitado', 'JSON: ' + JsonResp.AsJSON);
    finally
      JsonResp.Free;
    end;

    // 1c. Claims no JWT (CODIGO, NOME, CODLOJA, PERFIL) + RefreshToken valido
    ValAccess := TJwtService.ValidarToken(TokenSupervisor, ConfigApi.JwtSegredo);
    ValRefresh := TJwtService.ValidarRefreshToken(RefreshValido, ConfigApi.JwtSegredo);
    AssertTrue(ValAccess.Valido and (ValAccess.Dados.CodigoUsuario = 42) and
      (ValAccess.Dados.Nome = 'Paulo Cesar') and (ValAccess.Dados.Loja = 1) and
      (ValAccess.Dados.Perfil = 'SUPERVISOR') and
      ValRefresh.Valido and (ValRefresh.Dados.CodigoUsuario = 42) and (ValRefresh.Dados.Loja = 1),
      '1c. JWT contem CODIGO, NOME, CODLOJA, PERFIL e RefreshToken valido',
      'Claims invalidas');

    // Login valido ESTOQUISTA (JOAO, codigo 25, codLoja 2, MD5 maiusculo)
    ReqDto.Usuario := 'JOAO';
    ReqDto.Senha := 'SenhaForte123';
    ReqDto.CodLoja := 2;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-1d');
    AssertTrue(ResAuth.Sucesso and (ResAuth.Resposta.Usuario.Perfil = 'ESTOQUISTA'),
      '1d. Login ESTOQUISTA com MD5 em maiusculo retorna perfil ESTOQUISTA',
      'Perfil=' + ResAuth.Resposta.Usuario.Perfil);
    TokenEstoquista := ResAuth.Resposta.AccessToken;

    // 2. Senha incorreta
    ReqDto.Usuario := 'PAULO';
    ReqDto.Senha := 'SenhaErrada';
    ReqDto.CodLoja := 1;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-2');
    AssertTrue((not ResAuth.Sucesso) and (ResAuth.HttpStatus = 401),
      '2. Login com senha incorreta retorna 401',
      'Status=' + IntToStr(ResAuth.HttpStatus));

    // 3. Usuario inexistente
    ReqDto.Usuario := 'NAOEXISTE';
    ReqDto.Senha := 'SenhaForte123';
    ReqDto.CodLoja := 1;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-3');
    AssertTrue((not ResAuth.Sucesso) and (ResAuth.HttpStatus = 401),
      '3. Login com usuario inexistente retorna 401',
      'Status=' + IntToStr(ResAuth.HttpStatus));

    // 3b. Loja diferente do CODLOJA do usuario
    ReqDto.Usuario := 'PAULO';
    ReqDto.Senha := 'SenhaForte123';
    ReqDto.CodLoja := 99;
    ResAuth := AuthSvc.Autenticar(ReqDto, 'test-3b');
    AssertTrue((not ResAuth.Sucesso) and (ResAuth.HttpStatus = 403) and (ResAuth.CodigoErro = 'LOJA_NAO_AUTORIZADA'),
      '3b. Login com codLoja diferente do usuario retorna 403 LOJA_NAO_AUTORIZADA',
      'Status=' + IntToStr(ResAuth.HttpStatus));

    // Sobe servidor Horse na porta de teste
    THorse.Use(ErrorMiddleware);
    THorse.Post('/api/v1/auth/login', PostLogin);
    THorse.Post('/api/v1/auth/refresh', PostRefresh);
    THorse.Get('/teste/visualizar', [AuthMiddleware, PermissaoConferenciaVisualizar], RotaTesteVisualizar);
    THorse.Get('/teste/estornar', [AuthMiddleware, PermissaoConferenciaEstornar], RotaTesteEstornar);
    ThSrv := TThreadServidorTeste.Create(False);
    Sleep(300);

    // 15. Testes do fluxo de RefreshToken (RenovarToken + HTTP /api/v1/auth/refresh)
    RefreshDto.RefreshToken := RefreshValido;
    ResRefresh := AuthSvc.RenovarToken(RefreshDto, 'test-15a');
    AssertTrue(ResRefresh.Sucesso and (ResRefresh.HttpStatus = 200) and
      (ResRefresh.Resposta.AccessToken <> '') and (ResRefresh.Resposta.RefreshToken <> '') and
      (ResRefresh.Resposta.ExpiraEm = 3600) and
      TJwtService.ValidarToken(ResRefresh.Resposta.AccessToken, ConfigApi.JwtSegredo).Valido,
      '15a. RenovarToken com refreshToken valido gera novo accessToken valido',
      'Status=' + IntToStr(ResRefresh.HttpStatus) + ' Erro=' + ResRefresh.CodigoErro);

    RefreshDto.RefreshToken := TokenSupervisor;
    ResRefresh := AuthSvc.RenovarToken(RefreshDto, 'test-15b');
    AssertTrue((not ResRefresh.Sucesso) and (ResRefresh.HttpStatus = 401),
      '15b. RenovarToken rejeita accessToken usado como refreshToken (401)',
      'Status=' + IntToStr(ResRefresh.HttpStatus));

    CorpoHttp := FazerRequisicaoHttp('POST', 'http://127.0.0.1:19090/api/v1/auth/refresh', '', '{"refreshToken":""}', '', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('DADOS_INVALIDOS', CorpoHttp) > 0),
      '15c. POST /api/v1/auth/refresh sem refreshToken retorna 400',
      'Status=' + IntToStr(StatusHttp));

    CorpoHttp := FazerRequisicaoHttp('POST', 'http://127.0.0.1:19090/api/v1/auth/refresh', '',
      '{"refreshToken":"token.invalido.aqui"}', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '15d. POST /api/v1/auth/refresh com token invalido retorna 401',
      'Status=' + IntToStr(StatusHttp));

    // 4. Sem token
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', '', '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_AUSENTE', CorpoHttp) > 0),
      '4. Requisicao sem token retorna 401 TOKEN_AUSENTE',
      'Status=' + IntToStr(StatusHttp));

    // 5a. Assinatura adulterada
    TokenAdulterado := TokenSupervisor + 'X';
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenAdulterado, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '5a. Token adulterado retorna 401 TOKEN_INVALIDO',
      'Status=' + IntToStr(StatusHttp));

    // 5b. alg=none
    Partes := TokenSupervisor.Split(['.']);
    TokenAlgNone := TBaseJWT.Base64ToBase64URL(EncodeStringBase64('{"alg":"none","typ":"JWT"}')) +
      '.' + Partes[1] + '.' + Partes[2];
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenAlgNone, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '5b. Token com alg=none retorna 401 TOKEN_INVALIDO',
      'Status=' + IntToStr(StatusHttp));

    // 6. Token expirado
    Agora := TJwtService.AgoraUnixUtc;
    TokenExpirado := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWT', 'SUPERVISOR', 10, 1, Agora - 7200, Agora - 60, 0);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenExpirado, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_EXPIRADO', CorpoHttp) > 0),
      '6. Token expirado retorna 401 TOKEN_EXPIRADO',
      'Status=' + IntToStr(StatusHttp));

    // 7. Token valido + SUPERVISOR em estornar (200)
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/estornar', TokenSupervisor, '', '', StatusHttp);
    AssertTrue(StatusHttp = 200,
      '7. Perfil SUPERVISOR autorizado em operacao de estorno (200)',
      'Status=' + IntToStr(StatusHttp));

    // 7b. RefreshToken rejeitado como AccessToken
    RefreshValido := TJwtService.GerarRefreshToken(10, 'PAULO', 1, 'SUPERVISOR', ConfigApi.JwtSegredo, 604800);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', RefreshValido, '', '', StatusHttp);
    AssertTrue((StatusHttp = 401) and (Pos('TOKEN_INVALIDO', CorpoHttp) > 0),
      '7b. RefreshToken rejeitado como AccessToken no AuthMiddleware (401)',
      'Status=' + IntToStr(StatusHttp));

    // 8. Perfil ESTOQUISTA negado em operacao exclusiva de SUPERVISOR (403)
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/estornar', TokenEstoquista, '', '', StatusHttp);
    AssertTrue((StatusHttp = 403) and (Pos('ACESSO_NEGADO', CorpoHttp) > 0),
      '8. Perfil ESTOQUISTA bloqueado em operacao de estorno (403 ACESSO_NEGADO)',
      'Status=' + IntToStr(StatusHttp));

    // 9. Perfil ESTOQUISTA autorizado em visualizacao (200)
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenEstoquista, '', '', StatusHttp);
    AssertTrue((StatusHttp = 200) and (Pos('ESTOQUISTA', CorpoHttp) > 0),
      '9. Perfil ESTOQUISTA autorizado em visualizacao (200)',
      'Status=' + IntToStr(StatusHttp));

    // 10. Acesso a outra loja via X-Loja-Id
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenSupervisor, '', '99', StatusHttp);
    AssertTrue((StatusHttp = 403) and (Pos('LOJA_NAO_AUTORIZADA', CorpoHttp) > 0),
      '10. Tentativa de acessar outra loja (99) retorna 403 LOJA_NAO_AUTORIZADA',
      'Status=' + IntToStr(StatusHttp));

    // 11. Concorrencia: SUPERVISOR (loja 1) e ESTOQUISTA (loja 2) simultaneos
    ThCli1 := TThreadClienteConcorrente.Create('http://127.0.0.1:19090/teste/visualizar', TokenSupervisor);
    ThCli2 := TThreadClienteConcorrente.Create('http://127.0.0.1:19090/teste/visualizar', TokenEstoquista);
    try
      ThCli1.Start;
      ThCli2.Start;
      ThCli1.WaitFor;
      ThCli2.WaitFor;
      AssertTrue((ThCli1.StatusHttp = 200) and (Pos('42', ThCli1.Corpo) > 0) and (Pos('"loja" : 1', ThCli1.Corpo) > 0) and
                 (ThCli2.StatusHttp = 200) and (Pos('25', ThCli2.Corpo) > 0) and (Pos('"loja" : 2', ThCli2.Corpo) > 0),
        '11. Requisicoes simultaneas com usuarios/lojas/perfis diferentes isolam contexto',
        'Cli1=' + ThCli1.Corpo + ' Cli2=' + ThCli2.Corpo);
    finally
      ThCli1.Free;
      ThCli2.Free;
    end;

    // 12. Body JSON vazio e malformado no POST /api/v1/auth/login
    CorpoHttp := FazerRequisicaoHttp('POST', 'http://127.0.0.1:19090/api/v1/auth/login', '', '', '', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('DADOS_INVALIDOS', CorpoHttp) > 0),
      '12a. POST /api/v1/auth/login com body vazio retorna 400',
      'Status=' + IntToStr(StatusHttp));

    CorpoHttp := FazerRequisicaoHttp('POST', 'http://127.0.0.1:19090/api/v1/auth/login', '', '{invalido', '', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('JSON_INVALIDO', CorpoHttp) > 0),
      '12b. POST /api/v1/auth/login com body malformado retorna 400',
      'Status=' + IntToStr(StatusHttp));

    // 13. X-Loja-Id invalido e query ?loja=99
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenSupervisor, '', 'abc', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('LOJA_INVALIDA', CorpoHttp) > 0),
      '13a. X-Loja-Id nao numerico retorna 400', 'Status=' + IntToStr(StatusHttp));

    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenSupervisor, '', '-1', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('LOJA_INVALIDA', CorpoHttp) > 0),
      '13b. X-Loja-Id negativo retorna 400', 'Status=' + IntToStr(StatusHttp));

    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenSupervisor, '', '0', StatusHttp);
    AssertTrue((StatusHttp = 400) and (Pos('LOJA_INVALIDA', CorpoHttp) > 0),
      '13c. X-Loja-Id zero retorna 400', 'Status=' + IntToStr(StatusHttp));

    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar?loja=99', TokenSupervisor, '', '', StatusHttp);
    AssertTrue((StatusHttp = 403) and (Pos('LOJA_NAO_AUTORIZADA', CorpoHttp) > 0),
      '13d. Query ?loja=99 retorna 403', 'Status=' + IntToStr(StatusHttp));

    // 14. loja=0, nbf futuro, typ invalido
    TokenLojaZero := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWT', 'SUPERVISOR', 10, 0, Agora, Agora + 3600, 0);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenLojaZero, '', '', StatusHttp);
    AssertTrue(StatusHttp = 401, '14a. Token com loja=0 retorna 401', 'Status=' + IntToStr(StatusHttp));

    TokenNbfFuturo := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWT', 'SUPERVISOR', 10, 1, Agora, Agora + 7200, Agora + 3600);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenNbfFuturo, '', '', StatusHttp);
    AssertTrue(StatusHttp = 401, '14b. Token com nbf futuro retorna 401', 'Status=' + IntToStr(StatusHttp));

    TokenTypInvalido := GerarTokenCustomizado(ConfigApi.JwtSegredo, 'JWE', 'SUPERVISOR', 10, 1, Agora, Agora + 3600, 0);
    CorpoHttp := FazerRequisicaoHttp('GET', 'http://127.0.0.1:19090/teste/visualizar', TokenTypInvalido, '', '', StatusHttp);
    AssertTrue(StatusHttp = 401, '14c. Token com typ<>JWT retorna 401', 'Status=' + IntToStr(StatusHttp));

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
