unit uConferenciaDTO;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, uConferenciaModel, uconferenciaItemModel;

type

  TGerarTokenDto = record
    NumeroNota: string;
    CodLoja : Integer;
  end;

  TGerarTokenResponseDTO = record
    Sucesso: Boolean;
    Token: string;
    NumeroNota: string;
    CodLoja: Integer;
  end;


  TIniciarConferenciaDTO = record
    Token : string;
    CodLoja: Integer;
    IdOperacao : string;
  end;

  TIniciarConferenciaResponseDTO = record
    Sucesso: Boolean;
    Retomada: Boolean;
    IdOperacao : string;
    Conferencia: TConferenciaModel;
  end;


  TConsultarStatusConferenciaDTO = record
    Token: string;
    CodLoja: Integer;
    IdOperacao: string;
  end;

  TConsultarStatusConferenciaResponseDTO = record
    Sucesso: Boolean;
    Codigo: Int64;
    TokenNota: string;
    IdOperacao: string;
    CodLoja: Int64;
    NumeroNF: string;
    Status: string;
  end;

  // DTO de entrada para cada item enviado pelo app ao finalizar a conferencia
  TItemFinalizarConferenciaDTO = record
    CodigoItem: Int64;
    CodigoProduto: Int64;
    Item: Integer;
    QuantidadeConferida: Double;
  end;

  // DTO de entrada do endpoint POST /api/v1/conferencias/finalizar
  TFinalizarConferenciaDTO = record
    Token: string;
    CodLoja: Integer;
    IdOperacao: string;
    Itens: array of TItemFinalizarConferenciaDTO;
  end;

  // DTO de resposta da finalizacao da conferencia
  TFinalizarConferenciaResponseDTO = record
    Sucesso: Boolean;
    Codigo: Int64;
    TokenNota: string;
    IdOperacao: string;
    CodLoja: Int64;
    NumeroNF: string;
    Status: string;
  end;

function GerarTokenResponseParaJson(const AResp: TGerarTokenResponseDTO): TJSONObject;
function IniciarConferenciaResponseParaJson(const AResp: TIniciarConferenciaResponseDTO): TJSONObject;
function ConsultarStatusConferenciaResponseParaJson(const AResp: TConsultarStatusConferenciaResponseDTO): TJSONObject;
function FinalizarConferenciaResponseParaJson(const AResp: TFinalizarConferenciaResponseDTO): TJSONObject;

implementation

function GerarTokenResponseParaJson(const AResp: TGerarTokenResponseDTO): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);
  Result.Add('token', AResp.Token);
  Result.Add('numeroNota', AResp.NumeroNota);
  Result.Add('codLoja', AResp.CodLoja);
end;

function IniciarConferenciaResponseParaJson(const AResp: TIniciarConferenciaResponseDTO): TJSONObject;
var
  JsonConf, JsonItem: TJSONObject;
  JsonItens: TJSONArray;
  I: Integer;
  Item: TConferenciaItemModel;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);
  Result.Add('retomada', AResp.Retomada);
  Result.Add('idOperacao', AResp.IdOperacao);

  if Assigned(AResp.Conferencia) then
  begin
    JsonConf := TJSONObject.Create;
    JsonConf.Add('codigo', AResp.Conferencia.Codigo);
    JsonConf.Add('codOperacaoApp', AResp.Conferencia.CodOperacaoApp);
    JsonConf.Add('tokenNota', AResp.Conferencia.TokenNota);
    JsonConf.Add('codLoja', AResp.Conferencia.CodLoja);
    JsonConf.Add('numeroNF', AResp.Conferencia.NumeroNF);
    JsonConf.Add('status', AResp.Conferencia.Status);

    JsonItens := TJSONArray.Create;
    for I := 0 to AResp.Conferencia.Itens.Count - 1 do
    begin
      Item := TConferenciaItemModel(AResp.Conferencia.Itens[I]);
      JsonItem := TJSONObject.Create;
      JsonItem.Add('codigo', Item.Codigo);
      JsonItem.Add('codigoConferencia', Item.CodigoConferencia);
      JsonItem.Add('nome', Item.Nome);
      JsonItem.Add('item', Item.Item);
      JsonItem.Add('codigoEnderecamento', Item.CodigoEnderecamento);
      JsonItem.Add('codigoProduto', Item.CodigoProduto);
      JsonItem.Add('codigoBarra', Item.CodigoBarra);
      JsonItem.Add('etiqueta', Item.CodigoEtiqueta);
      JsonItem.Add('codigoEndereco', Item.CodigoEndereco);
      JsonItem.Add('quantidadeConferida', Item.QuantidadeConferida);
      JsonItem.Add('status', Item.Status);
      JsonItem.Add('unidade', Item.Unidade);
      JsonItem.Add('fatorConversao', Item.FatorConversao);
      JsonItens.Add(JsonItem);
    end;

    JsonConf.Add('itens', JsonItens);
    Result.Add('conferencia', JsonConf);
  end;
end;

function ConsultarStatusConferenciaResponseParaJson(const AResp: TConsultarStatusConferenciaResponseDTO): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);
  Result.Add('codigo', AResp.Codigo);
  Result.Add('tokenNota', AResp.TokenNota);
  Result.Add('idOperacao', AResp.IdOperacao);
  Result.Add('codLoja', AResp.CodLoja);
  Result.Add('numeroNF', AResp.NumeroNF);
  Result.Add('status', AResp.Status);
end;

function FinalizarConferenciaResponseParaJson(const AResp: TFinalizarConferenciaResponseDTO): TJSONObject;
begin
  // Serializa os dados principais retornados apos finalizar a conferencia
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);
  Result.Add('codigo', AResp.Codigo);
  Result.Add('tokenNota', AResp.TokenNota);
  Result.Add('idOperacao', AResp.IdOperacao);
  Result.Add('codLoja', AResp.CodLoja);
  Result.Add('numeroNF', AResp.NumeroNF);
  Result.Add('status', AResp.Status);
end;

end.
