unit uProdutoDTO;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson, uProdutoModel, uEnderecoModel;

type
  TConsultarProdutoDTO = record
    CodLoja: Integer;
    CodigoEnderecamento: string;
    CodigoBarras: string;
  end;

  TConsultarProdutoResponseDTO = record
    Sucesso: Boolean;
    Produto: TProdutoModel;
  end;

  TConsultarProdutosPorEnderecoDTO = record
    CodLoja: Integer;
    IdEndereco: Int64;
    CodigoEtiqueta: string;
  end;

  TListaProdutosModel = array of TProdutoModel;

  TConsultarProdutosPorEnderecoResponseDTO = record
    Sucesso: Boolean;
    Endereco: TEnderecoModel;
    Produtos: TListaProdutosModel;
  end;

function ConsultarProdutoResponseParaJson(const AResp: TConsultarProdutoResponseDTO): TJSONObject;
function ConsultarProdutosPorEnderecoResponseParaJson(const AResp: TConsultarProdutosPorEnderecoResponseDTO): TJSONObject;

implementation

function ConsultarProdutoResponseParaJson(const AResp: TConsultarProdutoResponseDTO): TJSONObject;
var
  JsonProduto, JsonEndereco: TJSONObject;
  IdEndStr: string;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);

  if Assigned(AResp.Produto) then
  begin
    JsonProduto := TJSONObject.Create;
    JsonProduto.Add('codigoProduto', IntToStr(AResp.Produto.Codigo));
    JsonProduto.Add('codigoEnderecamento', AResp.Produto.CodigoEnderecamento);
    JsonProduto.Add('descricao', AResp.Produto.Descricao);
    JsonProduto.Add('codigoBarras', AResp.Produto.CodigoBarras);
    JsonProduto.Add('unidade', AResp.Produto.Unidade);
    Result.Add('produto', JsonProduto);

    JsonEndereco := TJSONObject.Create;
    if Assigned(AResp.Produto.Endereco) and (AResp.Produto.Endereco.Codigo > 0) then
      IdEndStr := IntToStr(AResp.Produto.Endereco.Codigo)
    else
      IdEndStr := '';

    JsonEndereco.Add('idEndereco', IdEndStr);
    JsonEndereco.Add('rua', AResp.Produto.Rua);
    JsonEndereco.Add('bloco', AResp.Produto.Bloco);
    JsonEndereco.Add('platel', AResp.Produto.Platel);
    JsonEndereco.Add('andar', AResp.Produto.Andar);
    Result.Add('endereco', JsonEndereco);

    Result.Add('quantidadeTotalDisponivel', AResp.Produto.QuantidadeTotalDisponivel);
  end;
end;

function ConsultarProdutosPorEnderecoResponseParaJson(const AResp: TConsultarProdutosPorEnderecoResponseDTO): TJSONObject;
var
  JsonEndereco, JsonItem: TJSONObject;
  JsonProdutos: TJSONArray;
  I: Integer;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);

  if Assigned(AResp.Endereco) then
  begin
    JsonEndereco := TJSONObject.Create;
    JsonEndereco.Add('idEndereco', IntToStr(AResp.Endereco.Codigo));
    JsonEndereco.Add('codigoEtiqueta', AResp.Endereco.CodigoEtiqueta);
    JsonEndereco.Add('rua', AResp.Endereco.Rua);
    JsonEndereco.Add('bloco', AResp.Endereco.Bloco);
    JsonEndereco.Add('platel', AResp.Endereco.Platel);
    JsonEndereco.Add('andar', AResp.Endereco.Andar);
    Result.Add('endereco', JsonEndereco);
  end;

  Result.Add('totalProdutos', Length(AResp.Produtos));

  JsonProdutos := TJSONArray.Create;
  for I := 0 to High(AResp.Produtos) do
  begin
    if Assigned(AResp.Produtos[I]) then
    begin
      JsonItem := TJSONObject.Create;
      JsonItem.Add('codigoProduto', IntToStr(AResp.Produtos[I].Codigo));
      JsonItem.Add('codigoEnderecamento', AResp.Produtos[I].CodigoEnderecamento);
      JsonItem.Add('descricao', AResp.Produtos[I].Descricao);
      JsonItem.Add('codigoBarras', AResp.Produtos[I].CodigoBarras);
      JsonItem.Add('unidade', AResp.Produtos[I].Unidade);
      JsonItem.Add('quantidadeTotalDisponivel', AResp.Produtos[I].QuantidadeTotalDisponivel);
      JsonProdutos.Add(JsonItem);
    end;
  end;
  Result.Add('produtos', JsonProdutos);
end;

end.
