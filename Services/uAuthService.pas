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

  TAuthService = class
  private
    FRepository: TUsuarioRepository;
    FOwnsRepository: Boolean;
  public
    constructor Create; overload;
    constructor Create(ARepository: TUsuarioRepository; AOwnsRepository: Boolean = False); overload;
    destructor Destroy; override;

    function Autenticar(const ADados: TLoginRequestDTO; const ACorrelationId: string): TResultadoAutenticacao;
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
  LojaEncontrada: Boolean;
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

  try
    Usuario := FRepository.BuscarPorLogin(LoginLimpo, ACorrelationId);
  except
    on E: EMapeamentoBancoPendente do
    begin
      TLogger.Aviso('AuthService: ' + E.Message, ACorrelationId);
      Result.HttpStatus := 501;
      Result.CodigoErro := 'MAPEAMENTO_PENDENTE';
      Result.MensagemErro := 'Autenticacao aguardando mapeamento da tabela de usuarios do ERP.';
      Exit;
    end;
  end;

  try
    if Usuario = nil then
    begin
      TLogger.Aviso('AuthService: tentativa de login para usuario inexistente ("' + LoginLimpo + '").', ACorrelationId);
      Result.HttpStatus := 401;
      Result.CodigoErro := 'CREDENCIAIS_INVALIDAS';
      Result.MensagemErro := 'Usuario ou senha invalidos.';
      Exit;
    end;

    if not Usuario.Ativo then
    begin
      TLogger.Aviso(Format('AuthService: acesso bloqueado para usuario inativo (codigo=%d).', [Usuario.Codigo]), ACorrelationId);
      Result.HttpStatus := 403;
      Result.CodigoErro := 'USUARIO_INATIVO';
      Result.MensagemErro := 'Usuario inativo.';
      Exit;
    end;

    if not VerificarSenhaHash(ADados.Senha, Usuario.SenhaHash) then
    begin
      TLogger.Aviso(Format('AuthService: senha invalida para usuario (codigo=%d).', [Usuario.Codigo]), ACorrelationId);
      Result.HttpStatus := 401;
      Result.CodigoErro := 'CREDENCIAIS_INVALIDAS';
      Result.MensagemErro := 'Usuario ou senha invalidos.';
      Exit;
    end;

    // Nunca confiar no codLoja enviado pelo aplicativo sem validar vinculo do usuario no servidor
    if (not Usuario.PossuiAcessoLoja(ADados.CodLoja)) and
       (not FRepository.UsuarioPossuiAcessoLoja(Usuario.Codigo, ADados.CodLoja, ACorrelationId)) then
    begin
      TLogger.Aviso(Format('AuthService: usuario %d tentou autenticar na loja %d sem vinculo.',
        [Usuario.Codigo, ADados.CodLoja]), ACorrelationId);
      Result.HttpStatus := 403;
      Result.CodigoErro := 'LOJA_NAO_AUTORIZADA';
      Result.MensagemErro := 'Usuario nao autorizado para a loja informada.';
      Exit;
    end;

    try
      LojaEncontrada := FRepository.BuscarDadosLoja(ADados.CodLoja, ACorrelationId, DadosLoja);
    except
      on E: EMapeamentoBancoPendente do
      begin
        TLogger.Aviso('AuthService: ' + E.Message, ACorrelationId);
        Result.HttpStatus := 501;
        Result.CodigoErro := 'MAPEAMENTO_PENDENTE';
        Result.MensagemErro := 'Consulta de configuracao da loja aguardando mapeamento do ERP.';
        Exit;
      end;
    end;

    if not LojaEncontrada then
    begin
      TLogger.Aviso(Format('AuthService: loja %d nao encontrada.', [ADados.CodLoja]), ACorrelationId);
      Result.HttpStatus := 404;
      Result.CodigoErro := 'LOJA_NAO_ENCONTRADA';
      Result.MensagemErro := 'Loja informada nao encontrada.';
      Exit;
    end;

    AccessTok := TJwtService.GerarToken(
      Usuario.Codigo,
      Usuario.Nome,
      DadosLoja.Codigo,
      ConfigApi.JwtSegredo,
      ConfigApi.JwtExpiracaoSegundos
    );

    RefreshTok := TJwtService.GerarRefreshToken(
      Usuario.Codigo,
      Usuario.Nome,
      DadosLoja.Codigo,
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
    Result.Resposta.Loja.ExigirConferenciaNfEntrada := DadosLoja.ExigirConferenciaNfEntrada;

    // Nunca registrar senha ou tokens no log
    TLogger.Info(Format('AuthService: login aprovado (usuario=%d, loja=%d).',
      [Usuario.Codigo, DadosLoja.Codigo]), ACorrelationId);
  finally
    Usuario.Free;
  end;
end;

end.
