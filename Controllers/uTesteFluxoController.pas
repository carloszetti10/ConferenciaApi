unit uTesteFluxoController;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, Horse, uTesteFluxoService, uTesteFluxoRepository,
  uJsonUtils, uErrorMiddleware, uLogger;

(*
  Rota didatica para demonstrar o fluxo completo da arquitetura:
  Middleware (Error + Auth + Permissao) -> Controller -> Service -> Repository -> ZeosLib/Banco -> Logs.
*)
procedure GetTesteFluxo(Req: THorseRequest; Res: THorseResponse);

implementation

procedure GetTesteFluxo(Req: THorseRequest; Res: THorseResponse);
var
  Service: TTesteFluxoService;
  ResultadoBanco: TResultadoTesteBanco;
  CorrelationId: string;
  Json, BancoJson: TJSONObject;
  Etapas: TJSONArray;
begin
  CorrelationId := ObterCorrelationId(Req);
  TLogger.Info('Controller (uTesteFluxoController): requisicao recebida em /api/v1/teste-fluxo.', CorrelationId);

  Service := TTesteFluxoService.Create;
  try
    ResultadoBanco := Service.ExecutarFluxo(CorrelationId);
  finally
    Service.Free;
  end;

  Etapas := nil;
  BancoJson := nil;
  Json := nil;
  try
    Etapas := TJSONArray.Create;
    Etapas.Add('1. uErrorMiddleware: gerou/capturou X-Correlation-Id e envolveu a execucao em try/except');
    Etapas.Add('2. uAuthMiddleware: ponto de extensao JWT Bearer (sem validacao ativa nesta fase)');
    Etapas.Add('3. uPermissaoMiddleware: ponto de extensao de perfil (sem bloqueio ativo nesta fase)');
    Etapas.Add('4. uTesteFluxoController: recebeu HTTP GET e chamou TTesteFluxoService');
    Etapas.Add('5. uTesteFluxoService: orquestrou a chamada para TTesteFluxoRepository');
    Etapas.Add('6. uTesteFluxoRepository: abriu conexao exclusiva ZeosLib (TConexaoBanco) e executou SELECT 1');
    Etapas.Add('7. uLogger: gravou todo o rastreamento com correlationId em Logs/api_YYYYMMDD.log');

    BancoJson := TJSONObject.Create;
    BancoJson.Add('conectado', ResultadoBanco.Conectado);
    BancoJson.Add('mensagem', ResultadoBanco.Mensagem);

    Json := CriarRespostaSucesso('Fluxo completo executado com sucesso.');
    Json.Add('correlationId', CorrelationId);
    Json.Add('etapasExecutadas', Etapas);
    Etapas := nil; // propriedade transferida para Json
    Json.Add('banco', BancoJson);
    BancoJson := nil; // propriedade transferida para Json
  except
    Etapas.Free;
    BancoJson.Free;
    Json.Free;
    raise;
  end;

  EnviarJson(Res, 200, Json);
end;

end.
