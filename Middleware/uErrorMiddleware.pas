unit uErrorMiddleware;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, Horse, uLogger, uJsonUtils, uValidacoes;

(*
  Middleware global de tratamento de erros e correlacao.
  1. Garante um X-Correlation-Id para rastrear a requisicao nos logs.
  2. Registra inicio/fim da requisicao e captura excecoes inesperadas.
*)
procedure ErrorMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
function ObterCorrelationId(Req: THorseRequest): string;

implementation

uses
  fpjson;

function ObterCorrelationId(Req: THorseRequest): string;
begin
  Result := Trim(Req.Headers['X-Correlation-Id']);
  if Result = '' then
    Result := GerarCorrelationId;
end;

procedure ErrorMiddleware(Req: THorseRequest; Res: THorseResponse; Next: TNextProc);
var
  CorrelationId: string;
  JsonErro: TJSONObject;
begin
  CorrelationId := ObterCorrelationId(Req);
  Req.Headers.Dictionary.AddOrSetValue('X-Correlation-Id', CorrelationId);
  Res.RawWebResponse.SetCustomHeader('X-Correlation-Id', CorrelationId);

  TLogger.Debug('Requisicao recebida: ' + Req.RawWebRequest.Method + ' ' + Req.RawWebRequest.PathInfo, CorrelationId);

  try
    Next;
  except
    on E: EHorseCallbackInterrupted do
      raise;
    on E: Exception do
    begin
      TLogger.Erro('Erro inesperado: ' + E.ClassName + ' - ' + E.Message, CorrelationId);
      JsonErro := CriarRespostaErro('ERRO_INTERNO', 'Erro interno ao processar a requisicao.', CorrelationId);
      EnviarJson(Res, 500, JsonErro);
    end;
  end;
end;

end.
