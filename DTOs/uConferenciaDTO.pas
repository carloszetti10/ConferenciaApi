unit uConferenciaDTO;

{$MODE DELPHI}{$H+}

interface

uses
  fpjson;

type

  TGerarTokenDto = record
    NumeroNota: string;
    CodLoja : Integer;
  end;

  TGerarTokenResponseDTO = record
    Sucesso: Boolean;
    Token: string;
    NumeroNota: string;
    CodLoja: Integer;
  end;

  // iniciar converencia
  //"tokenDesbloqueio": "NFE-TOKEN-9F8A7B6C",
  //"idOperacao": "550e8400-e29b-41d4-a716-446655440000"
  TIniciarConferenciaDTO = record
    Token : string;
    CodLoja: Integer;
    IdOperacao : string;
  end;

  TIniciarConferenciaResponseDTO = record
    Sucesso: Boolean;
    Retomada: Boolean;
    IdOperacao : string;
  end;

function GerarTokenResponseParaJson(const AResp: TGerarTokenResponseDTO): TJSONObject;

implementation

function GerarTokenResponseParaJson(const AResp: TGerarTokenResponseDTO): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);
  Result.Add('token', AResp.Token);
  Result.Add('numeroNota', AResp.NumeroNota);
  Result.Add('codLoja', AResp.CodLoja);
end;

end.
