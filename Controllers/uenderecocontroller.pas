unit uEnderecoController;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, Horse,
  uEnderecoDTO, uEnderecoService, uConferenciaService,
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
  ConferenciaService: TConferenciaService;
  ChaveIntegracao, CorrelationId: string;
  CodLojaIntegracao: Integer;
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

  ChaveIntegracao := Trim(Req.Headers['X-Integracao-Key']);
  if ChaveIntegracao <> '' then
  begin
    CodLojaIntegracao := 0;
    ConferenciaService := TConferenciaService.Create;
    try
      if not ConferenciaService.ValidarChaveIntegracaoERP(ChaveIntegracao, CodLojaIntegracao, CorrelationId) then
      begin
        EnviarJson(Res, 401, CriarRespostaErro('CHAVE_INTEGRACAO_INVALIDA', 'Chave de integracao invalida ou inativa.', CorrelationId));
        Exit;
      end;
    finally
      ConferenciaService.Free;
    end;
    Dto.CodLoja := CodLojaIntegracao;
  end
  else
  begin
    Contexto := ObterUsuarioAutenticado(Req);
    if Contexto = nil then
    begin
      EnviarJson(Res, 401, CriarRespostaErro('NAO_AUTENTICADO', 'E necessario estar autenticado para sincronizar endereco.', CorrelationId));
      Exit;
    end;
    if Dto.CodLoja <= 0 then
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
