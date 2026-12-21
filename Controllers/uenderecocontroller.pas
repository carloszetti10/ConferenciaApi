unit uEnderecoController;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, Horse,
  uEnderecoDTO, uEnderecoService,
  uAuthMiddleware, uJwtService, uJsonUtils, uErrorMiddleware;

procedure PostSincronizarEndereco(Req: THorseRequest; Res: THorseResponse);

implementation

procedure PostSincronizarEndereco(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  Service: TEnderecoService;
  Dto: TSincronizarEnderecoDTO;
  Contexto: TContextoUsuario;
  Resultado: TResultadoSincronizarEndereco;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.CodLoja := 0;
  Dto.IdProduto := 0;

  if not TentarLerJsonCorpo(Req, Res, CorrelationId, JsonBody) then
    Exit;

  try
    Dto.CodLoja := JsonBody.Get('codLoja', 0);
    Dto.IdProduto := JsonBody.Get('idProduto', Int64(0));
  finally
    JsonBody.Free;
  end;

  if Dto.CodLoja <= 0 then
  begin
    Contexto := ObterUsuarioAutenticado(Req);
    if Contexto <> nil then
      Dto.CodLoja := Contexto.Loja;
  end;

  Resultado := Default(TResultadoSincronizarEndereco);
  Service := TEnderecoService.Create;
  try
    Resultado := Service.SincronizarEndereco(Dto, CorrelationId);
    if Resultado.Sucesso then
      EnviarJson(Res, Resultado.HttpStatus, SincronizarEnderecoResponseParaJson(Resultado.Resposta))
    else
      EnviarJson(Res, Resultado.HttpStatus,
        CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
  finally
    Resultado.Resposta.Endereco.Free;
    Service.Free;
  end;
end;



end.
