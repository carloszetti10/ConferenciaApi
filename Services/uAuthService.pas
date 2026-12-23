unit uAuthService;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, uAuthDTO, uUsuarioModel, uUsuarioRepository,
  uConfig, uCriptografia, uJwtService, uLogger;

type
  TResultadoAutenticacao = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TLoginResponseDTO;
  end;

  TResultadoRefresh = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TRefreshResponseDTO;
  end;

   TResultadoLojas = record
    Sucesso: Boolean;
    HttpStatus: Integer;
    CodigoErro: string;
    MensagemErro: string;
    Resposta: TLojasResponseDTO;
  end;

  { TAuthService }

  TAuthService = class
  private
    FRepository: TUsuarioRepository;
    FOwnsRepository: Boolean;
  public
    constructor Create; overload;
    constructor Create(ARepository: TUsuarioRepository; AOwnsRepository: Boolean = False); overload;
    destructor Destroy; override;

    function Autenticar(const ADados: TLoginRequestDTO; const ACorrelationId: string): TResultadoAutenticacao;
    function RenovarToken(const ADados: TRefreshRequestDTO; const ACorrelationId: string): TResultadoRefresh;
    procedure RevogarSessao(const AJtiAccess: string; AExpiraEmAccess: Int64;const ARefreshToken, ACorrelationId: string);

    function BuscarLojas(const ACorrelationId: string): TResultadoLojas;
  end;

implementation

constructor TAuthService.Create;
begin
  Create(TUsuarioRepository.Create, True);
end;

constructor TAuthService.Create(ARepository: TUsuarioRepository; AOwnsRepository: Boolean);
begin
  inherited Create;
  FRepository := ARepository;
  FOwnsRepository := AOwnsRepository;
end;

destructor TAuthService.Destroy;
begin
  if FOwnsRepository then
    FRepository.Free;
  inherited Destroy;
end;

function TAuthService.Autenticar(const ADados: TLoginRequestDTO; const ACorrelationId: string): TResultadoAutenticacao;
var
  LoginLimpo, ErroSegredo, AccessTok, RefreshTok: string;
  Usuario: TUsuarioModel;
  DadosLoja: TDadosLojaModel;
begin
  Result := Default(TResultadoAutenticacao);
  Result.Sucesso := False;

  LoginLimpo := Trim(ADados.Usuario);
  if (LoginLimpo = '') or (ADados.Senha = '') or (ADados.CodLoja <= 0) then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'Usuario, senha e codLoja sao obrigatorios.';
    Exit;
  end;

  if not TJwtService.ValidarSegredoConfigurado(ConfigApi.JwtSegredo, ErroSegredo) then
  begin
    TLogger.Erro('AuthService: ' + ErroSegredo, ACorrelationId);
    Result.HttpStatus := 500;
    Result.CodigoErro := 'CONFIGURACAO_JWT_INVALIDA';
    Result.MensagemErro := 'Autenticacao indisponivel por configuracao incompleta.';
    Exit;
  end;

  Usuario := FRepository.BuscarPorLogin(LoginLimpo, ACorrelationId);
  try
    if Usuario = nil then
    begin
      TLogger.Aviso('AuthService: tentativa de login para usuario inexistente ("' + LoginLimpo + '").', ACorrelationId);
      Result.HttpStatus := 401;
      Result.CodigoErro := 'CREDENCIAIS_INVALIDAS';
      Result.MensagemErro := 'Usuario ou senha invalidos.';
      Exit;
    end;

    // Valida senha calculando MD5 em tempo constante (nunca compara texto puro)
    if not VerificarSenhaHash(ADados.Senha, Usuario.SenhaHash) then
    begin
      TLogger.Aviso(Format('AuthService: senha invalida para usuario (codigo=%d).', [Usuario.Codigo]), ACorrelationId);
      Result.HttpStatus := 401;
      Result.CodigoErro := 'CREDENCIAIS_INVALIDAS';
      Result.MensagemErro := 'Usuario ou senha invalidos.';
      Exit;
    end;

    // Valida se o CODLOJA informado corresponde ao CODLOJA do usuario em USUARIONEW
    if Usuario.LojaPadrao <> ADados.CodLoja then
    begin
      TLogger.Aviso(Format('AuthService: usuario %d tentou autenticar na loja %d (codLoja do usuario=%d).',[Usuario.Codigo, ADados.CodLoja, Usuario.LojaPadrao]), ACorrelationId);
      Result.HttpStatus := 403;
      Result.CodigoErro := 'LOJA_NAO_AUTORIZADA';
      Result.MensagemErro := 'Usuario nao autorizado para a loja informada.';
      Exit;
    end;

    if not FRepository.BuscarDadosLoja(ADados.CodLoja, ACorrelationId, DadosLoja) then
    begin
      TLogger.Aviso(Format('AuthService: loja %d nao encontrada na tabela EMPRESA.', [ADados.CodLoja]), ACorrelationId);
      Result.HttpStatus := 404;
      Result.CodigoErro := 'LOJA_NAO_ENCONTRADA';
      Result.MensagemErro := 'Loja informada nao encontrada.';
      Exit;
    end;

    AccessTok := TJwtService.GerarToken(
      Usuario.Codigo,
      Usuario.Nome,
      DadosLoja.Codigo,
      Usuario.Perfil,
      ConfigApi.JwtSegredo,
      ConfigApi.JwtExpiracaoSegundos
    );

    RefreshTok := TJwtService.GerarRefreshToken(
      Usuario.Codigo,
      Usuario.Nome,
      DadosLoja.Codigo,
      Usuario.Perfil,
      ConfigApi.JwtSegredo,
      ConfigApi.JwtRefreshExpiracaoSegundos
    );

    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;
    Result.Resposta.AccessToken := AccessTok;
    Result.Resposta.RefreshToken := RefreshTok;
    Result.Resposta.ExpiraEm := ConfigApi.JwtExpiracaoSegundos;

    Result.Resposta.Usuario.Id := IntToStr(Usuario.Codigo);
    Result.Resposta.Usuario.Usuario := Usuario.Login;
    Result.Resposta.Usuario.Nome := Usuario.Nome;
    Result.Resposta.Usuario.Perfil := Usuario.Perfil;

    Result.Resposta.Loja.Codigo := DadosLoja.Codigo;
    Result.Resposta.Loja.Nome := DadosLoja.Nome;
    Result.Resposta.Loja.fluxo:= DadosLoja.Fluxo;
    Result.Resposta.Loja.ExigirConferenciaNfEntrada := DadosLoja.ExigirConferenciaNfEntrada;

    // Nunca registrar senha ou tokens no log
    TLogger.Info(Format('AuthService: login aprovado (usuario=%d, codLoja=%d, perfil=%s).',[Usuario.Codigo, DadosLoja.Codigo, Usuario.Perfil]), ACorrelationId);
  finally
    Usuario.Free;
  end;
end;

function TAuthService.RenovarToken(const ADados: TRefreshRequestDTO;
  const ACorrelationId: string): TResultadoRefresh;
var
  TokenLimpo, ErroSegredo, AccessTok, RefreshTok: string;
  Validacao: TResultadoValidacaoJwt;
  Usuario: TUsuarioModel;
begin
  Result := Default(TResultadoRefresh);
  Result.Sucesso := False;

  TokenLimpo := Trim(ADados.RefreshToken);
  if TokenLimpo = '' then
  begin
    Result.HttpStatus := 400;
    Result.CodigoErro := 'DADOS_INVALIDOS';
    Result.MensagemErro := 'refreshToken e obrigatorio.';
    Exit;
  end;

  if not TJwtService.ValidarSegredoConfigurado(ConfigApi.JwtSegredo, ErroSegredo) then
  begin
    TLogger.Erro('AuthService: ' + ErroSegredo, ACorrelationId);
    Result.HttpStatus := 500;
    Result.CodigoErro := 'CONFIGURACAO_JWT_INVALIDA';
    Result.MensagemErro := 'Autenticacao indisponivel por configuracao incompleta.';
    Exit;
  end;

  Validacao := TJwtService.ValidarRefreshToken(TokenLimpo, ConfigApi.JwtSegredo);
  if not Validacao.Valido then
  begin
    if Validacao.Status = jwtExpirado then
      Result.CodigoErro := 'TOKEN_EXPIRADO'
    else
      Result.CodigoErro := 'TOKEN_INVALIDO';
    Result.HttpStatus := 401;
    Result.MensagemErro := Validacao.MensagemErro;
    TLogger.Aviso('AuthService.RenovarToken: refreshToken rejeitado (' + Result.CodigoErro + ').', ACorrelationId);
    Exit;
  end;

  Usuario := FRepository.BuscarPorCodigo(Validacao.Dados.CodigoUsuario, ACorrelationId);
  try
    if Usuario = nil then
    begin
      Result.HttpStatus := 401;
      Result.CodigoErro := 'CREDENCIAIS_INVALIDAS';
      Result.MensagemErro := 'Usuario nao encontrado.';
      Exit;
    end;

    if Usuario.LojaPadrao <> Validacao.Dados.Loja then
    begin
      Result.HttpStatus := 403;
      Result.CodigoErro := 'LOJA_NAO_AUTORIZADA';
      Result.MensagemErro := 'Usuario nao autorizado para a loja do token.';
      Exit;
    end;

    AccessTok := TJwtService.GerarToken(
      Usuario.Codigo,
      Usuario.Nome,
      Usuario.LojaPadrao,
      Usuario.Perfil,
      ConfigApi.JwtSegredo,
      ConfigApi.JwtExpiracaoSegundos
    );

    RefreshTok := TJwtService.GerarRefreshToken(
      Usuario.Codigo,
      Usuario.Nome,
      Usuario.LojaPadrao,
      Usuario.Perfil,
      ConfigApi.JwtSegredo,
      ConfigApi.JwtRefreshExpiracaoSegundos
    );

    Result.Sucesso := True;
    Result.HttpStatus := 200;
    Result.Resposta.Sucesso := True;
    Result.Resposta.AccessToken := AccessTok;
    Result.Resposta.RefreshToken := RefreshTok;
    Result.Resposta.ExpiraEm := ConfigApi.JwtExpiracaoSegundos;

    TLogger.Info(Format('AuthService: token renovado (usuario=%d, codLoja=%d, perfil=%s).',
      [Usuario.Codigo, Usuario.LojaPadrao, Usuario.Perfil]), ACorrelationId);
  finally
    Usuario.Free;
  end;
end;

procedure TAuthService.RevogarSessao(const AJtiAccess: string; AExpiraEmAccess: Int64;
  const ARefreshToken, ACorrelationId: string);
var
  RefreshLimpo: string;
  Validacao: TResultadoValidacaoJwt;
begin
  TJwtService.RevogarJti(AJtiAccess, AExpiraEmAccess);

  RefreshLimpo := Trim(ARefreshToken);
  if RefreshLimpo <> '' then
  begin
    Validacao := TJwtService.ValidarRefreshToken(RefreshLimpo, ConfigApi.JwtSegredo);
    if Validacao.Valido then
      TJwtService.RevogarJti(Validacao.Dados.Jti, Validacao.Dados.ExpiraEm);
  end;

  TLogger.Info('AuthService: sessao JWT revogada (logout).', ACorrelationId);
end;

function TAuthService.BuscarLojas(const ACorrelationId: string): TResultadoLojas;
var
  Lojas: TListaLojasModel;
begin
  Result := Default(TResultadoLojas);
  Lojas := FRepository.BuscarTodasLojas(ACorrelationId);

  Result.Sucesso := True;
  Result.HttpStatus := 200;
  Result.Resposta.Sucesso := True;
  Result.Resposta.Lojas := Lojas;
end;

end.
