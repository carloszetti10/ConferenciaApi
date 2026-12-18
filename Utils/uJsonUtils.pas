unit uJsonUtils;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, jsonparser, Horse;

function CriarRespostaSucesso(const AMensagem: string = ''): TJSONObject;
function CriarRespostaErro(const ACodigo, AMensagem, ACorrelationId: string): TJSONObject;
function LerJsonCorpo(Req: THorseRequest): TJSONObject;
procedure EnviarJson(Res: THorseResponse; AStatusCode: Integer; AJson: TJSONData);

implementation

function CriarRespostaSucesso(const AMensagem: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', True);
  if AMensagem <> '' then
    Result.Add('mensagem', AMensagem);
end;

function CriarRespostaErro(const ACodigo, AMensagem, ACorrelationId: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', False);
  Result.Add('codigo', ACodigo);
  Result.Add('mensagem', AMensagem);
  Result.Add('detalhes', TJSONObject.Create);
  if ACorrelationId <> '' then
    Result.Add('correlationId', ACorrelationId);
end;

function LerJsonCorpo(Req: THorseRequest): TJSONObject;
var
  Dados: TJSONData;
  Corpo: string;
begin
  Result := nil;
  Corpo := Trim(Req.Body);
  if Corpo = '' then
    Exit;

  Dados := GetJSON(Corpo);
  if Dados is TJSONObject then
    Result := TJSONObject(Dados)
  else
  begin
    Dados.Free;
    raise Exception.Create('Corpo da requisicao deve ser um objeto JSON valido.');
  end;
end;

procedure EnviarJson(Res: THorseResponse; AStatusCode: Integer; AJson: TJSONData);
begin
  try
    Res.ContentType('application/json; charset=utf-8');
    Res.Status(AStatusCode).Send(AJson.AsJSON);
  finally
    AJson.Free;
  end;
end;

end.
