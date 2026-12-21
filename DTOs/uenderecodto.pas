unit uEnderecoDTO;

{$mode Delphi}

interface

uses
  SysUtils, fpjson, uEnderecoModel;

type
  TSincronizarEnderecoDTO = record
    CodLoja: Integer;
    IdProduto: Int64;
  end;

  TSincronizarEnderecoResponseDTO = record
    Sucesso: Boolean;
    Reutilizado: Boolean;
    IdProduto: Int64;
    CodLoja: Integer;
    Endereco: TEnderecoModel;
  end;

function SincronizarEnderecoResponseParaJson(const AResp: TSincronizarEnderecoResponseDTO): TJSONObject;

implementation

function SincronizarEnderecoResponseParaJson(const AResp: TSincronizarEnderecoResponseDTO): TJSONObject;
var
  JsonEndereco: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);
  Result.Add('reutilizado', AResp.Reutilizado);
  Result.Add('idProduto', AResp.IdProduto);
  Result.Add('codLoja', AResp.CodLoja);

  if Assigned(AResp.Endereco) then
  begin
    JsonEndereco := TJSONObject.Create;
    JsonEndereco.Add('idEndereco', AResp.Endereco.Codigo);
    JsonEndereco.Add('codLoja', AResp.Endereco.CodLoja);
    JsonEndereco.Add('bloco', AResp.Endereco.Bloco);
    JsonEndereco.Add('rua', AResp.Endereco.Rua);
    JsonEndereco.Add('platel', AResp.Endereco.Platel);
    JsonEndereco.Add('andar', AResp.Endereco.Andar);
    JsonEndereco.Add('codigoEtiqueta', AResp.Endereco.CodigoEtiqueta);
    Result.Add('endereco', JsonEndereco);
  end;
end;

end.

