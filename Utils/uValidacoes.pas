unit uValidacoes;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils;

function TextoPreenchido(const AValor: string): Boolean;
function GerarCorrelationId: string;

implementation

function TextoPreenchido(const AValor: string): Boolean;
begin
  Result := Trim(AValor) <> '';
end;

function GerarCorrelationId: string;
var
  Guid: TGuid;
begin
  CreateGUID(Guid);
  Result := LowerCase(StringReplace(StringReplace(GUIDToString(Guid), '{', '', [rfReplaceAll]), '}', '', [rfReplaceAll]));
end;

end.
