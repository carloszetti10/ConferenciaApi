unit uHealthController;

{$MODE DELPHI}{$H+}

interface

uses
  {$IFDEF MSWINDOWS}
  Windows,
  {$ENDIF}
  SysUtils, fpjson, Horse, uJsonUtils;

const
  VERSAO_API = '1.0.0';

procedure GetHealth(Req: THorseRequest; Res: THorseResponse);

implementation

function FormatarTimestampIso8601Local: string;
var
  OffsetMin: Integer;
  Sinal: Char;
  Horas, Minutos: Integer;
  {$IFDEF MSWINDOWS}
  TZI: TTimeZoneInformation;
  TZResult: DWORD;
  {$ENDIF}
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss', Now);
  OffsetMin := 0;

  {$IFDEF MSWINDOWS}
  TZResult := GetTimeZoneInformation(TZI);
  if TZResult = TIME_ZONE_ID_DAYLIGHT then
    OffsetMin := -(TZI.Bias + TZI.DaylightBias)
  else if TZResult <> TIME_ZONE_ID_INVALID then
    OffsetMin := -(TZI.Bias + TZI.StandardBias);
  {$ENDIF}

  if OffsetMin < 0 then
  begin
    Sinal := '-';
    OffsetMin := -OffsetMin;
  end
  else
    Sinal := '+';

  Horas := OffsetMin div 60;
  Minutos := OffsetMin mod 60;
  Result := Result + Format('%s%.2d:%.2d', [Sinal, Horas, Minutos]);
end;

procedure GetHealth(Req: THorseRequest; Res: THorseResponse);
var
  Json: TJSONObject;
begin
  Json := TJSONObject.Create;
  Json.Add('sucesso', True);
  Json.Add('status', 'ONLINE');
  Json.Add('versaoApi', VERSAO_API);
  Json.Add('timestamp', FormatarTimestampIso8601Local);
  EnviarJson(Res, 200, Json);
end;

end.
