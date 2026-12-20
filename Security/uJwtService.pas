unit uJwtService;

{$MODE DELPHI}{$H+}

interface

uses
  Windows, SysUtils, Classes, SyncObjs, DateUtils, fpjson, base64, fpjwt,
  uCriptografia, uValidacoes;

const
  TAMANHO_MINIMO_SEGREDO_JWT = 32;
  ALGORITMO_JWT_PERMITIDO = 'HS256';

type
  TStatusValidacaoJwt = (
    jwtValido,
    jwtSegredoNaoConfigurado,
    jwtFormatoInvalido,
    jwtAlgoritmoInvalido,
    jwtAssinaturaInvalida,
    jwtExpirado,
    jwtClaimsInvalidas
  );

  (*
    Claims customizadas do projeto estendendo TClaims (fpjwt).
    Nao armazena senha, hash ou dados sigilosos.
  *)
  TNortesysClaims = class(TClaims)
  private
    FNome: string;
    FLoja: Integer;
    FPerfil: string;
    FTipoToken: string;
  published
    property nome: string read FNome write FNome;
    property loja: Integer read FLoja write FLoja;
    property perfil: string read FPerfil write FPerfil;
    property tipo_token: string read FTipoToken write FTipoToken;
  end;

  TNortesysJWT = class(TJWT)
  protected
    function CreateClaims: TClaims; override;
  end;

  TJwtPayloadDados = record
    CodigoUsuario: Integer;
    Nome: string;
    Loja: Integer;
    Perfil: string;
    EmitidoEm: Int64;
    ExpiraEm: Int64;
    Jti: string;
  end;

  TResultadoValidacaoJwt = record
    Valido: Boolean;
    Status: TStatusValidacaoJwt;
    MensagemErro: string;
    Dados: TJwtPayloadDados;
  end;

  (* Objeto de contexto anexado ao THorseRequest apos autenticacao JWT. *)
  TContextoUsuario = class
  private
    FCodigoUsuario: Integer;
    FNome: string;
    FLoja: Integer;
    FPerfil: string;
    FJti: string;
    FExpiraEm: Int64;
  public
    property CodigoUsuario: Integer read FCodigoUsuario write FCodigoUsuario;
    property Nome: string read FNome write FNome;
    property Loja: Integer read FLoja write FLoja;
    property Perfil: string read FPerfil write FPerfil;
    property Jti: string read FJti write FJti;
    property ExpiraEm: Int64 read FExpiraEm write FExpiraEm;
  end;

  TJwtService = class
  private
    class function GerarTokenComTipo(ACodigoUsuario: Integer; const ANome: string;
      ALoja: Integer; const APerfil, ATipoToken, ASegredo: string; AValidadeSegundos: Integer): string;
    class function ValidarTokenComTipo(const AToken, ATipoEsperado, ASegredo: string): TResultadoValidacaoJwt;
  public
    class function AgoraUnixUtc: Int64;
    class function ValidarSegredoConfigurado(const ASegredo: string; out AErro: string): Boolean;
    class function GerarToken(ACodigoUsuario: Integer; const ANome: string;
      ALoja: Integer; const APerfil, ASegredo: string; AValidadeSegundos: Integer = 3600): string;
    class function GerarRefreshToken(ACodigoUsuario: Integer; const ANome: string;
      ALoja: Integer; const APerfil, ASegredo: string; AValidadeSegundos: Integer = 604800): string;
    class function ValidarToken(const AToken, ASegredo: string): TResultadoValidacaoJwt;
    class function ValidarRefreshToken(const AToken, ASegredo: string): TResultadoValidacaoJwt;
    class procedure RevogarJti(const AJti: string; AExpiraEm: Int64);
    class function JtiEstaRevogado(const AJti: string): Boolean;
  end;

implementation

type
  TItemJwtRevogado = record
    Jti: string;
    ExpiraEm: Int64;
  end;

var
  FBlacklistLock: TCriticalSection;
  FJwtRevogados: array of TItemJwtRevogado;

function BytesParaBase64Url(const ABytes: TBytes): string;
var
  Raw: RawByteString;
  B64: string;
begin
  Result := '';
  if Length(ABytes) = 0 then
    Exit;
  SetLength(Raw, Length(ABytes));
  Move(ABytes[0], Raw[1], Length(ABytes));
  B64 := EncodeStringBase64(Raw);
  Result := TBaseJWT.Base64ToBase64URL(B64);
end;

{ TNortesysJWT }

function TNortesysJWT.CreateClaims: TClaims;
begin
  Result := TNortesysClaims.Create;
end;

{ TJwtService }

class function TJwtService.AgoraUnixUtc: Int64;
var
  ST: TSystemTime;
  DT: TDateTime;
begin
  GetSystemTime(ST);
  DT := SystemTimeToDateTime(ST);
  Result := DateTimeToUnix(DT, False);
end;

class function TJwtService.ValidarSegredoConfigurado(const ASegredo: string; out AErro: string): Boolean;
begin
  AErro := '';
  if Trim(ASegredo) = '' then
  begin
    AErro := 'Segredo JWT nao configurado ([JWT] SEGREDO).';
    Exit(False);
  end;
  if Length(ASegredo) < TAMANHO_MINIMO_SEGREDO_JWT then
  begin
    AErro := Format('Segredo JWT deve possuir pelo menos %d caracteres.', [TAMANHO_MINIMO_SEGREDO_JWT]);
    Exit(False);
  end;
  Result := True;
end;

class function TJwtService.GerarTokenComTipo(ACodigoUsuario: Integer; const ANome: string;
  ALoja: Integer; const APerfil, ATipoToken, ASegredo: string; AValidadeSegundos: Integer): string;
var
  ErroSegredo: string;
  Jwt: TNortesysJWT;
  Claims: TNortesysClaims;
  HeaderB64, PayloadB64, SigningInput, SignatureB64: string;
  SigBytes: TBytes;
  Agora: Int64;
begin
  if not ValidarSegredoConfigurado(ASegredo, ErroSegredo) then
    raise Exception.Create(ErroSegredo);

  if ACodigoUsuario <= 0 then
    raise Exception.Create('Codigo do usuario invalido para emissao do JWT.');

  if AValidadeSegundos <= 0 then
    AValidadeSegundos := 3600;

  Agora := AgoraUnixUtc;
  Jwt := TNortesysJWT.Create;
  try
    Jwt.JOSE.alg := ALGORITMO_JWT_PERMITIDO;
    Jwt.JOSE.typ := 'JWT';

    Claims := TNortesysClaims(Jwt.Claims);
    Claims.sub := IntToStr(ACodigoUsuario);
    Claims.nome := ANome;
    Claims.loja := ALoja;
    Claims.perfil := APerfil;
    Claims.tipo_token := ATipoToken;
    Claims.iat := Agora;
    Claims.exp := Agora + AValidadeSegundos;
    Claims.jti := GerarCorrelationId;

    HeaderB64 := Jwt.JOSE.AsEncodedString;
    PayloadB64 := Jwt.Claims.AsEncodedString;
    SigningInput := HeaderB64 + '.' + PayloadB64;

    SigBytes := CalcularHmacSha256Bytes(UTF8Encode(ASegredo), RawByteString(SigningInput));
    SignatureB64 := BytesParaBase64Url(SigBytes);

    Result := SigningInput + '.' + SignatureB64;
  finally
    Jwt.Free;
  end;
end;

class function TJwtService.GerarToken(ACodigoUsuario: Integer; const ANome: string;
  ALoja: Integer; const APerfil, ASegredo: string; AValidadeSegundos: Integer): string;
begin
  Result := GerarTokenComTipo(ACodigoUsuario, ANome, ALoja, APerfil, 'access', ASegredo, AValidadeSegundos);
end;

class function TJwtService.GerarRefreshToken(ACodigoUsuario: Integer; const ANome: string;
  ALoja: Integer; const APerfil, ASegredo: string; AValidadeSegundos: Integer): string;
begin
  Result := GerarTokenComTipo(ACodigoUsuario, ANome, ALoja, APerfil, 'refresh', ASegredo, AValidadeSegundos);
end;

class function TJwtService.ValidarTokenComTipo(const AToken, ATipoEsperado, ASegredo: string): TResultadoValidacaoJwt;
var
  ErroSegredo: string;
  Partes: TStringArray;
  HeaderB64, PayloadB64, SignatureB64, SigningInput, ExpectedSigB64: string;
  ExpectedBytes: TBytes;
  Jwt: TNortesysJWT;
  Claims: TNortesysClaims;
  CodigoUser: Integer;
  Agora: Int64;
begin
  // Inicializacao segura de record contendo strings (evita warning e vazamento)
  Result := Default(TResultadoValidacaoJwt);
  Result.Valido := False;

  if not ValidarSegredoConfigurado(ASegredo, ErroSegredo) then
  begin
    Result.Status := jwtSegredoNaoConfigurado;
    Result.MensagemErro := ErroSegredo;
    Exit;
  end;

  Partes := Trim(AToken).Split(['.']);
  if Length(Partes) <> 3 then
  begin
    Result.Status := jwtFormatoInvalido;
    Result.MensagemErro := 'Token JWT em formato invalido.';
    Exit;
  end;

  HeaderB64 := Partes[0];
  PayloadB64 := Partes[1];
  SignatureB64 := Partes[2];
  if (HeaderB64 = '') or (PayloadB64 = '') or (SignatureB64 = '') then
  begin
    Result.Status := jwtFormatoInvalido;
    Result.MensagemErro := 'Token JWT incompleto.';
    Exit;
  end;

  Jwt := TNortesysJWT.Create;
  try
    try
      Jwt.JOSE.AsEncodedString := HeaderB64;
    except
      Result.Status := jwtFormatoInvalido;
      Result.MensagemErro := 'Cabecalho JWT invalido.';
      Exit;
    end;

    // Rejeita alg=none ou qualquer algoritmo diferente de HS256 antes de verificar assinatura
    if Jwt.JOSE.alg <> ALGORITMO_JWT_PERMITIDO then
    begin
      Result.Status := jwtAlgoritmoInvalido;
      Result.MensagemErro := 'Algoritmo JWT nao permitido.';
      Exit;
    end;

    // Exige typ=JWT no cabecalho JOSE para evitar tokens de outros formatos
    if not SameText(Trim(Jwt.JOSE.typ), 'JWT') then
    begin
      Result.Status := jwtFormatoInvalido;
      Result.MensagemErro := 'Tipo de token JWT invalido (esperado typ=JWT).';
      Exit;
    end;

    SigningInput := HeaderB64 + '.' + PayloadB64;
    ExpectedBytes := CalcularHmacSha256Bytes(UTF8Encode(ASegredo), RawByteString(SigningInput));
    ExpectedSigB64 := BytesParaBase64Url(ExpectedBytes);

    if not CompararTempoConstante(RawByteString(SignatureB64), RawByteString(ExpectedSigB64)) then
    begin
      Result.Status := jwtAssinaturaInvalida;
      Result.MensagemErro := 'Assinatura do token JWT invalida.';
      Exit;
    end;

    try
      Jwt.Claims.AsEncodedString := PayloadB64;
    except
      Result.Status := jwtClaimsInvalidas;
      Result.MensagemErro := 'Payload JWT invalido.';
      Exit;
    end;

    Claims := TNortesysClaims(Jwt.Claims);
    Agora := AgoraUnixUtc;
    if (Claims.exp <= 0) or (Agora >= Claims.exp) then
    begin
      Result.Status := jwtExpirado;
      Result.MensagemErro := 'Token JWT expirado.';
      Exit;
    end;

    // Valida claim nbf (Not Before), quando informada no payload
    if (Claims.nbf > 0) and (Agora < Claims.nbf) then
    begin
      Result.Status := jwtClaimsInvalidas;
      Result.MensagemErro := 'Token JWT ainda nao e valido (nbf).';
      Exit;
    end;

    // Exige sub > 0, loja > 0, jti preenchido e tipo_token compativel (access x refresh)
    if (not TryStrToInt(Claims.sub, CodigoUser)) or (CodigoUser <= 0) or
       (Claims.loja <= 0) or (Trim(Claims.jti) = '') or
       ((ATipoEsperado <> '') and (not SameText(Trim(Claims.tipo_token), ATipoEsperado))) then
    begin
      Result.Status := jwtClaimsInvalidas;
      Result.MensagemErro := 'Claims obrigatorias do JWT ausentes ou invalidas.';
      Exit;
    end;

    if JtiEstaRevogado(Claims.jti) then
    begin
      Result.Status := jwtAssinaturaInvalida;
      Result.MensagemErro := 'Token JWT revogado.';
      Exit;
    end;

    Result.Valido := True;
    Result.Status := jwtValido;
    Result.Dados.CodigoUsuario := CodigoUser;
    Result.Dados.Nome := Claims.nome;
    Result.Dados.Loja := Claims.loja;
    Result.Dados.Perfil := Trim(Claims.perfil);
    Result.Dados.EmitidoEm := Claims.iat;
    Result.Dados.ExpiraEm := Claims.exp;
    Result.Dados.Jti := Claims.jti;
  finally
    Jwt.Free;
  end;
end;

class function TJwtService.ValidarToken(const AToken, ASegredo: string): TResultadoValidacaoJwt;
begin
  Result := ValidarTokenComTipo(AToken, 'access', ASegredo);
end;

class function TJwtService.ValidarRefreshToken(const AToken, ASegredo: string): TResultadoValidacaoJwt;
begin
  Result := ValidarTokenComTipo(AToken, 'refresh', ASegredo);
end;

class procedure TJwtService.RevogarJti(const AJti: string; AExpiraEm: Int64);
var
  JtiLimpo: string;
  Agora: Int64;
  I, N, Escrita: Integer;
begin
  JtiLimpo := Trim(AJti);
  if (JtiLimpo = '') or (FBlacklistLock = nil) then
    Exit;

  Agora := AgoraUnixUtc;
  FBlacklistLock.Enter;
  try
    // Remove entradas ja expiradas para manter a lista enxuta
    Escrita := 0;
    for I := 0 to High(FJwtRevogados) do
    begin
      if FJwtRevogados[I].ExpiraEm > Agora then
      begin
        if FJwtRevogados[I].Jti = JtiLimpo then
          Exit;
        if Escrita <> I then
          FJwtRevogados[Escrita] := FJwtRevogados[I];
        Inc(Escrita);
      end;
    end;
    SetLength(FJwtRevogados, Escrita);

    N := Length(FJwtRevogados);
    SetLength(FJwtRevogados, N + 1);
    FJwtRevogados[N].Jti := JtiLimpo;
    FJwtRevogados[N].ExpiraEm := AExpiraEm;
  finally
    FBlacklistLock.Leave;
  end;
end;

class function TJwtService.JtiEstaRevogado(const AJti: string): Boolean;
var
  JtiLimpo: string;
  Agora: Int64;
  I: Integer;
begin
  Result := False;
  JtiLimpo := Trim(AJti);
  if (JtiLimpo = '') or (FBlacklistLock = nil) then
    Exit;

  Agora := AgoraUnixUtc;
  FBlacklistLock.Enter;
  try
    for I := 0 to High(FJwtRevogados) do
    begin
      if (FJwtRevogados[I].Jti = JtiLimpo) and (FJwtRevogados[I].ExpiraEm > Agora) then
        Exit(True);
    end;
  finally
    FBlacklistLock.Leave;
  end;
end;

initialization
  FBlacklistLock := TCriticalSection.Create;
  SetLength(FJwtRevogados, 0);

finalization
  SetLength(FJwtRevogados, 0);
  FreeAndNil(FBlacklistLock);

end.
