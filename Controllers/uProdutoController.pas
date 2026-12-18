unit uProdutoController;

{$MODE DELPHI}{$H+}

interface

uses
  Horse, uProdutoDTO, uProdutoService, uJsonUtils, uErrorMiddleware;

procedure GetProdutoPorCodigoBarras(Req: THorseRequest; Res: THorseResponse);

implementation

procedure GetProdutoPorCodigoBarras(Req: THorseRequest; Res: THorseResponse);
var
  Service: TProdutoService;
  Dto: TConsultaProdutoDTO;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.CodigoBarras := Req.Params['codigoBarras'];

  Service := TProdutoService.Create;
  try
    Service.ConsultarPorCodigoBarras(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  EnviarJson(Res, 501, CriarRespostaErro('NAO_IMPLEMENTADO', 'Endpoint de consulta de produto ainda nao implementado.', CorrelationId));
end;

end.
