unit uEnderecoController;

{$MODE DELPHI}{$H+}

interface

uses
  Horse, uEnderecoDTO, uEnderecoService, uJsonUtils, uErrorMiddleware;

procedure GetEndereco(Req: THorseRequest; Res: THorseResponse);

implementation

procedure GetEndereco(Req: THorseRequest; Res: THorseResponse);
var
  Service: TEnderecoService;
  Dto: TConsultaEnderecoDTO;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.CodigoEndereco := Req.Params['id'];

  Service := TEnderecoService.Create;
  try
    Service.ConsultarEndereco(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  EnviarJson(Res, 501, CriarRespostaErro('NAO_IMPLEMENTADO', 'Endpoint de endereco ainda nao implementado.', CorrelationId));
end;

end.
