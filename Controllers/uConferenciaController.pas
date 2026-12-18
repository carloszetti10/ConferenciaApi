unit uConferenciaController;

{$MODE DELPHI}{$H+}

interface

uses
  Horse, uConferenciaDTO, uConferenciaService, uJsonUtils, uErrorMiddleware;

procedure PostIniciarConferencia(Req: THorseRequest; Res: THorseResponse);
procedure PostGerarTokenConferencia(Req: THorseRequest; Res: THorseResponse);

implementation

procedure PostIniciarConferencia(Req: THorseRequest; Res: THorseResponse);
var
  Service: TConferenciaService;
  Dto: TIniciarConferenciaDTO;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.NumeroNota := '';

  Service := TConferenciaService.Create;
  try
    Service.IniciarConferencia(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  EnviarJson(Res, 501, CriarRespostaErro('NAO_IMPLEMENTADO', 'Endpoint de conferencia ainda nao implementado.', CorrelationId));
end;

procedure PostGerarTokenConferencia(Req: THorseRequest; Res: THorseResponse);
var
  Service: TConferenciaService;
  Dto: TGerarTokenDto;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.NumeroNota := '';
  Dto.CodLoja := 0;

  Service := TConferenciaService.Create;
  try
    Service.IniciarConferencia(Dto, CorrelationId);
  finally
    Service.Free;
  end;

end;

end.
