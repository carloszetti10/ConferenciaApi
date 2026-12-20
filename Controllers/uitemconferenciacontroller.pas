unit uItemConferenciaController;

{$MODE DELPHI}{$H+}

interface

uses
  Horse, uJsonUtils, uErrorMiddleware;

procedure GetItemPorCodigoBarras(Req: THorseRequest; Res: THorseResponse);

implementation

procedure GetItemPorCodigoBarras(Req: THorseRequest; Res: THorseResponse);
var
  //Service: TProdutoService;
  //Dto: TConsultaProdutoDTO;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  //Dto.CodigoBarras := Req.Params['codigoBarras'];

  //Service := TProdutoService.Create;
  //try
  //  Service.ConsultarPorCodigoBarras(Dto, CorrelationId);
  //finally
  //  Service.Free;
  //end;

  EnviarJson(Res, 501, CriarRespostaErro('NAO_IMPLEMENTADO', 'Endpoint de consulta de produto ainda nao implementado.', CorrelationId));
end;

end.
