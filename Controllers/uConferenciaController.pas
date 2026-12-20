unit uConferenciaController;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, Horse, uConferenciaDTO, uConferenciaService,
  uAuthMiddleware, uJwtService, uJsonUtils, uErrorMiddleware;

procedure PostIniciarConferencia(Req: THorseRequest; Res: THorseResponse);
procedure PostGerarTokenConferencia(Req: THorseRequest; Res: THorseResponse);
procedure PostValidarProdutoConferencia(Req: THorseRequest;Res: THorseResponse);

implementation

procedure PostIniciarConferencia(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  Service: TConferenciaService;
  Dto: TIniciarConferenciaDTO;
  Contexto: TContextoUsuario;
  Resultado: TResultadoIniciarConferencia;
  CorrelationId: string;
  CodUser : Integer;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.IdOperacao := '';
  Dto.Token := '';

  if not TentarLerJsonCorpo(Req, Res, CorrelationId, JsonBody) then
    Exit;

  try
    Dto.IdOperacao := JsonBody.Get('idOperacao', '');
    Dto.Token := JsonBody.Get('token', '');
    Dto.CodLoja := JsonBody.Get('codLoja', 0);
  finally
    JsonBody.Free;
  end;

  //pega o id do user da acao
  Contexto := ObterUsuarioAutenticado(Req);
  if Contexto <> nil then
    CodUser := Contexto.CodigoUsuario
  else
    CodUser := 0;

  if Dto.CodLoja <= 0 then
  begin
    if Contexto <> nil then
      Dto.CodLoja := Contexto.Loja;
  end;

  Resultado := Default(TResultadoIniciarConferencia);
  Service := TConferenciaService.Create;
  try
    Resultado := Service.IniciarConferencia(Dto, CorrelationId, CodUser);
    if Resultado.Sucesso then
      EnviarJson(Res, Resultado.HttpStatus, IniciarConferenciaResponseParaJson(Resultado.Resposta))
    else
      EnviarJson(Res, Resultado.HttpStatus, CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
  finally
    Resultado.Resposta.Conferencia.Free;
    Service.Free;
  end;
end;

procedure PostGerarTokenConferencia(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  Service: TConferenciaService;
  Dto: TGerarTokenDto;
  Contexto: TContextoUsuario;
  Resultado: TResultadoGerarToken;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto.NumeroNota := '';
  Dto.CodLoja := 0;

  if not TentarLerJsonCorpo(Req, Res, CorrelationId, JsonBody) then
    Exit;

  try
    Dto.NumeroNota := JsonBody.Get('numeroNota', '');
    Dto.CodLoja := JsonBody.Get('codLoja', 0);
  finally
    JsonBody.Free;
  end;

  if Dto.CodLoja <= 0 then
  begin
    Contexto := ObterUsuarioAutenticado(Req);
    if Contexto <> nil then
      Dto.CodLoja := Contexto.Loja;
  end;

  Service := TConferenciaService.Create;
  try
    Resultado := Service.GerarToken(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  if Resultado.Sucesso then
    EnviarJson(Res, Resultado.HttpStatus, GerarTokenResponseParaJson(Resultado.Resposta))
  else
    EnviarJson(Res, Resultado.HttpStatus, CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
end;



procedure PostValidarProdutoConferencia(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  Service: TConferenciaService;
  Dto: TValidarProdutoDTO;
  Contexto: TContextoUsuario;
  Resultado: TResultadoValidarProduto;
  CorrelationId: string;
  CodUser: Integer;
  IdConferencia: Int64;
begin
  CorrelationId := ObterCorrelationId(Req);

  Dto.IdConferencia := 0;
  Dto.CodLoja := 0;
  Dto.CodigoEnderecamento := '';
  Dto.CodigoBarras := '';

  // Obtém o ID da conferência pela URL
  if (not TryStrToInt64(Req.Params['id'], IdConferencia)) or (IdConferencia <= 0) then
  begin
    EnviarJson(Res,400, CriarRespostaErro( 'DADOS_INVALIDOS','ID da conferência inválido.',CorrelationId));
    Exit;
  end;
  Dto.IdConferencia := IdConferencia;

  // Lê o corpo da requisição
  if not TentarLerJsonCorpo(Req, Res, CorrelationId, JsonBody) then
    Exit;

  try
    Dto.CodigoEnderecamento := Trim(JsonBody.Get('codigoEnderecamento', ''));
    Dto.CodigoBarras := Trim(JsonBody.Get('codigoBarras', ''));
  finally
    JsonBody.Free;
  end;

  // Pelo menos um código deve ser informado
  if (Dto.CodigoEnderecamento = '') and (Dto.CodigoBarras = '') then
  begin
    EnviarJson(Res,400,CriarRespostaErro( 'DADOS_INVALIDOS', 'Informe o código de endereçamento ou o código de barras.', CorrelationId ));
    Exit;
  end;

  // Obtém o usuário autenticado
  Contexto := ObterUsuarioAutenticado(Req);

  if Contexto <> nil then
  begin
    CodUser := Contexto.CodigoUsuario;
    Dto.CodLoja := Contexto.Loja;
  end
  else
    CodUser := 0;

  Resultado := Default(TResultadoValidarProduto);

  Service := TConferenciaService.Create;
  try
    Resultado := Service.ValidarProduto(Dto,CorrelationId);

    if Resultado.Sucesso then
      EnviarJson( Res,Resultado.HttpStatus,ValidarProdutoResponseParaJson(Resultado.Resposta))
    else
      EnviarJson(Res,Resultado.HttpStatus,CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));

  finally
    Resultado.Resposta.Produto.Free;
    Service.Free;
  end;
end;

end.
