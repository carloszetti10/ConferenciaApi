unit uHealthController;

{$MODE DELPHI}{$H+}

interface

uses
  fpjson, Horse, uJsonUtils;

procedure GetHealth(Req: THorseRequest; Res: THorseResponse);

implementation

procedure GetHealth(Req: THorseRequest; Res: THorseResponse);
var
  Json: TJSONObject;
begin
  Json := TJSONObject.Create;
  Json.Add('status', 'ok');
  Json.Add('mensagem', 'API funcionando');
  EnviarJson(Res, 200, Json);
end;

end.
