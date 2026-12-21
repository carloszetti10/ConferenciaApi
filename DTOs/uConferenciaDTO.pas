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

  TValidarProdutoDTO = record
    IdConferencia: Int64;
    CodLoja: Integer;
    CodigoEnderecamento: string;
    CodigoBarras: string;
  end;

  TValidarProdutoRespostaDTO = record
     Sucesso: Boolean;
     Produto: TConferenciaItemModel;
  end;

function GerarTokenResponseParaJson(const AResp: TGerarTokenResponseDTO): TJSONObject;
function IniciarConferenciaResponseParaJson(const AResp: TIniciarConferenciaResponseDTO): TJSONObject;
function ValidarProdutoResponseParaJson(const AResp: TValidarProdutoRespostaDTO): TJSONObject;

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
      //JsonItem.Add('quantidadeEsperada', Item.QuantidadeEsperada);
      JsonItem.Add('quantidadeConferida', Item.QuantidadeConferida);
      JsonItem.Add('status', Item.Status);
      JsonItem.Add('unidade', Item.Unidade);
      JsonItem.Add('fatorConversao', Item.FatorConversao);
      JsonItem.Add('endereco', Item.Endereco);
      JsonItens.Add(JsonItem);
    end;

    JsonConf.Add('itens', JsonItens);
    Result.Add('conferencia', JsonConf);
  end;
end;

function ValidarProdutoResponseParaJson(const AResp: TValidarProdutoRespostaDTO): TJSONObject;
var
  JsonProduto: TJSONObject;
begin
  Result := TJSONObject.Create;

  Result.Add('sucesso', AResp.Sucesso);

  if Assigned(AResp.Produto) then
  begin
    JsonProduto := TJSONObject.Create;

    JsonProduto.Add('codigoProduto', AResp.Produto.CodigoProduto);
    JsonProduto.Add('nome', AResp.Produto.Nome);
    JsonProduto.Add('codigoEnderecamento', AResp.Produto.CodigoEnderecamento);
    JsonProduto.Add('codigoBarra', AResp.Produto.CodigoBarra);
    JsonProduto.Add('unidade', AResp.Produto.Unidade);
    JsonProduto.Add('fatorConversao', AResp.Produto.FatorConversao);

    Result.Add('produto', JsonProduto);
  end;
end;

end.
