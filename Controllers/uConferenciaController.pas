unit uConferenciaController;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, Horse, uConferenciaDTO, uConferenciaService,
  uAuthMiddleware, uJwtService, uJsonUtils, uErrorMiddleware;

procedure PostIniciarConferencia(Req: THorseRequest; Res: THorseResponse);
procedure PostGerarTokenConferencia(Req: THorseRequest; Res: THorseResponse);
procedure GetStatusConferencia(Req: THorseRequest; Res: THorseResponse);
procedure PostFinalizarConferencia(Req: THorseRequest; Res: THorseResponse);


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

//procedure PostGerarTokenConferencia(Req: THorseRequest; Res: THorseResponse);
//var
//  JsonBody: TJSONObject;
//  Service: TConferenciaService;
//  Dto: TGerarTokenDto;
//  Contexto: TContextoUsuario;
//  Resultado: TResultadoGerarToken;
//  CorrelationId: string;
//begin
//  CorrelationId := ObterCorrelationId(Req);
//  Dto.NumeroNota := '';
//  Dto.CodLoja := 0;
//
//  if not TentarLerJsonCorpo(Req, Res, CorrelationId, JsonBody) then
//    Exit;
//
//  try
//    Dto.NumeroNota := JsonBody.Get('numeroNota', '');
//    Dto.CodLoja := JsonBody.Get('codLoja', 0);
//  finally
//    JsonBody.Free;
//  end;
//
//  if Dto.CodLoja <= 0 then
//  begin
//    Contexto := ObterUsuarioAutenticado(Req);
//    if Contexto <> nil then
//      Dto.CodLoja := Contexto.Loja;
//  end;
//
//  Service := TConferenciaService.Create;
//  try
//    Resultado := Service.GerarToken(Dto, CorrelationId);
//  finally
//    Service.Free;
//  end;
//
//  if Resultado.Sucesso then
//    EnviarJson(Res, Resultado.HttpStatus, GerarTokenResponseParaJson(Resultado.Resposta))
//  else
//    EnviarJson(Res, Resultado.HttpStatus, CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
//end;

procedure GetStatusConferencia(Req: THorseRequest; Res: THorseResponse);
var
  Service: TConferenciaService;
  Dto: TConsultarStatusConferenciaDTO;
  Contexto: TContextoUsuario;
  Resultado: TResultadoConsultarStatusConferencia;
  CorrelationId, LojaStr: string;
  LojaInt: Integer;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto := Default(TConsultarStatusConferenciaDTO);

  Dto.Token := Trim(Req.Query['token']);
  Dto.IdOperacao := Trim(Req.Query['idOperacao']);

  LojaStr := Trim(Req.Headers['X-Loja-Id']);
  if LojaStr = '' then
    LojaStr := Trim(Req.Query['codLoja']);
  if LojaStr = '' then
    LojaStr := Trim(Req.Query['loja']);
  if (LojaStr <> '') and TryStrToInt(LojaStr, LojaInt) then
    Dto.CodLoja := LojaInt;

  if Dto.CodLoja <= 0 then
  begin
    Contexto := ObterUsuarioAutenticado(Req);
    if Contexto <> nil then
      Dto.CodLoja := Contexto.Loja;
  end;

  Resultado := Default(TResultadoConsultarStatusConferencia);
  Service := TConferenciaService.Create;
  try
    Resultado := Service.ConsultarStatusConferencia(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  if Resultado.Sucesso then
    EnviarJson(Res, Resultado.HttpStatus, ConsultarStatusConferenciaResponseParaJson(Resultado.Resposta))
  else
    EnviarJson(Res, Resultado.HttpStatus, CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
end;

procedure PostFinalizarConferencia(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  JsonItens: TJSONArray;
  JsonItem: TJSONObject;
  Service: TConferenciaService;
  Dto: TFinalizarConferenciaDTO;
  Contexto: TContextoUsuario;
  Resultado: TResultadoFinalizarConferencia;
  CorrelationId: string;
  CodUser, I: Integer;
begin
  CorrelationId := ObterCorrelationId(Req);
  Dto := Default(TFinalizarConferenciaDTO);

  // Le e valida o JSON do corpo da requisicao
  if not TentarLerJsonCorpo(Req, Res, CorrelationId, JsonBody) then
    Exit;

  try
    Dto.Token := JsonBody.Get('token', '');
    Dto.IdOperacao := JsonBody.Get('idOperacao', '');
    Dto.CodLoja := JsonBody.Get('codLoja', 0);

    // Extrai a lista de itens conferidos enviados pelo aplicativo
    if JsonBody.Find('itens', JsonItens) then
    begin
      SetLength(Dto.Itens, JsonItens.Count);
      for I := 0 to JsonItens.Count - 1 do
      begin
        if JsonItens.Items[I] is TJSONObject then
        begin
          JsonItem := TJSONObject(JsonItens.Items[I]);
          Dto.Itens[I].CodigoItem := JsonItem.Get('codigoItem', Int64(0));
          Dto.Itens[I].CodigoProduto := JsonItem.Get('codigoProduto', Int64(0));
          Dto.Itens[I].Item := JsonItem.Get('item', 0);
          Dto.Itens[I].QuantidadeConferida := JsonItem.Get('quantidadeConferida', 0.0);
        end;
      end;
    end;
  finally
    JsonBody.Free;
  end;

  // Recupera o usuario autenticado e usa a loja do JWT caso nao venha no JSON
  Contexto := ObterUsuarioAutenticado(Req);
  if Contexto <> nil then
    CodUser := Contexto.CodigoUsuario
  else
    CodUser := 0;

  if (Dto.CodLoja <= 0) and (Contexto <> nil) then
    Dto.CodLoja := Contexto.Loja;

  // Delega a validacao e finalizacao para o Service
  Resultado := Default(TResultadoFinalizarConferencia);
  Service := TConferenciaService.Create;
  try
    Resultado := Service.FinalizarConferencia(Dto, CorrelationId, CodUser);
  finally
    Service.Free;
  end;

  if Resultado.Sucesso then
    EnviarJson(Res, Resultado.HttpStatus, FinalizarConferenciaResponseParaJson(Resultado.Resposta))
  else
    EnviarJson(Res, Resultado.HttpStatus, CriarRespostaErro(Resultado.CodigoErro, Resultado.MensagemErro, CorrelationId));
end;



procedure PostGerarTokenConferencia(Req: THorseRequest; Res: THorseResponse);
var
  JsonBody: TJSONObject;
  Service: TConferenciaService;
  Dto: TGerarTokenDto;
  Contexto: TContextoUsuario;
  Resultado: TResultadoGerarToken;
  ChaveIntegracao: string;
  CodLojaIntegracao: Integer;
  CorrelationId: string;
begin
  CorrelationId := ObterCorrelationId(Req);

  Dto.NumeroNota := '';
  Dto.CodLoja := 0;
  CodLojaIntegracao := 0;

  if not TentarLerJsonCorpo(Req, Res, CorrelationId, JsonBody) then
    Exit;

  try
    Dto.NumeroNota := JsonBody.Get('numeroNota', '');
    Dto.CodLoja := JsonBody.Get('codLoja', 0);
  finally
    JsonBody.Free;
  end;

  ChaveIntegracao := Trim(Req.Headers['X-Integracao-Key']);

  Service := TConferenciaService.Create;
  try
    if ChaveIntegracao <> '' then
    begin

      if not Service.ValidarChaveIntegracaoERP(ChaveIntegracao,CodLojaIntegracao,CorrelationId) then
      begin
        EnviarJson(Res,401,CriarRespostaErro('CHAVE_INTEGRACAO_INVALIDA','Chave de integração inválida ou inativa.',CorrelationId));
        Exit;
      end;

      Dto.CodLoja := CodLojaIntegracao;

    end
    else
    begin
      Contexto := ObterUsuarioAutenticado(Req);
      if Contexto <> nil then
        Dto.CodLoja := Contexto.Loja
      else
      begin
        EnviarJson( Res,401,CriarRespostaErro('NAO_AUTENTICADO','É necessário estar autenticado para gerar o token.',CorrelationId));Exit;
      end;
    end;

    Resultado := Service.GerarToken(Dto, CorrelationId);
  finally
    Service.Free;
  end;

  if Resultado.Sucesso then
    EnviarJson(Res,Resultado.HttpStatus,GerarTokenResponseParaJson(Resultado.Resposta))
  else
    EnviarJson(Res, Resultado.HttpStatus,CriarRespostaErro(Resultado.CodigoErro,Resultado.MensagemErro,CorrelationId));
end;
end.
