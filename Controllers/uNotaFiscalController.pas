unit uNotaFiscalController;

{$MODE DELPHI}{$H+}

interface

uses
  Horse, uNotaFiscalRepository, uJsonUtils, uErrorMiddleware;

procedure GetNotasPendentes(Req: THorseRequest; Res: THorseResponse);

implementation

procedure GetNotasPendentes(Req: THorseRequest; Res: THorseResponse);
var
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  EnviarJson(Res, 501, CriarRespostaErro('NAO_IMPLEMENTADO', 'Endpoint de notas fiscais ainda nao implementado.', CorrelationId));
end;

end.
