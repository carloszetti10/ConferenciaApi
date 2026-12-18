unit uAuthController;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, Horse, uAuthDTO, uAuthService, uJsonUtils, uErrorMiddleware;

procedure PostLogin(Req: THorseRequest; Res: THorseResponse);
procedure PostRefresh(Req: THorseRequest; Res: THorseResponse);

implementation

procedure PostLogin(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  Dto: TLoginRequestDTO;
  Service: TAuthService;
  Resultado: TResultadoAutenticacao;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.Usuario := '';
  Dto.Senha := '';
  Dto.CodLoja := 0;

  try
    JsonBody := LerJsonCorpo(Req);
  except
    on E: Exception do
    begin
      EnviarJson(Res, 400, CriarRespostaErro('JSON_INVALIDO', E.Message, CorrelationId));
      Exit;
    end;
  end;

  if JsonBody = nil then
  begin
    EnviarJson(Res, 400, CriarRespostaErro('DADOS_INVALIDOS', 'Corpo JSON obrigatorio.', CorrelationId));
    Exit;
  end;

  try
    Dto.Usuario := JsonBody.Get('usuario', '');
    Dto.Senha := JsonBody.Get('senha', '');
    Dto.CodLoja := JsonBody.Get('codLoja', 0);
  finally
    JsonBody.Free;
  end;

  Service := TAuthService.Create;
  try
    Resultado := Service.Autenticar(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  if Resultado.Sucesso then
    EnviarJson(Res, Resultado.HttpStatus, LoginResponseParaJson(Resultado.Resposta))
  else
    EnviarJson(Res, Resultado.HttpStatus,
      CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
end;

procedure PostRefresh(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  Dto: TRefreshRequestDTO;
  Service: TAuthService;
  Resultado: TResultadoRefresh;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.RefreshToken := '';

  try
    JsonBody := LerJsonCorpo(Req);
  except
    on E: Exception do
    begin
      EnviarJson(Res, 400, CriarRespostaErro('JSON_INVALIDO', E.Message, CorrelationId));
      Exit;
    end;
  end;

  if JsonBody = nil then
  begin
    EnviarJson(Res, 400, CriarRespostaErro('DADOS_INVALIDOS', 'Corpo JSON obrigatorio.', CorrelationId));
    Exit;
  end;

  try
    Dto.RefreshToken := JsonBody.Get('refreshToken', '');
  finally
    JsonBody.Free;
  end;

  Service := TAuthService.Create;
  try
    Resultado := Service.RenovarToken(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  if Resultado.Sucesso then
    EnviarJson(Res, Resultado.HttpStatus, RefreshResponseParaJson(Resultado.Resposta))
  else
    EnviarJson(Res, Resultado.HttpStatus,
      CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
end;

end.
