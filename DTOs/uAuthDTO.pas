unit uAuthDTO;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson,uUsuarioModel;

type
  TLoginRequestDTO = record
    Usuario: string;
    Senha: string;
    CodLoja: Integer;
  end;

  TUsuarioAuthDTO = record
    Id: string;
    Usuario: string;
    Nome: string;
    Perfil: string;
  end;

  TLojaAuthDTO = record
    Codigo: Integer;
    Nome: string;
    ExigirConferenciaNfEntrada: Boolean;
    fluxo: Integer;
  end;

  TLoginResponseDTO = record
    Sucesso: Boolean;
    AccessToken: string;
    RefreshToken: string;
    ExpiraEm: Integer;
    Usuario: TUsuarioAuthDTO;
    Loja: TLojaAuthDTO;
  end;

  TRefreshRequestDTO = record
    RefreshToken: string;
  end;

  TRefreshResponseDTO = record
    Sucesso: Boolean;
    AccessToken: string;
    RefreshToken: string;
    ExpiraEm: Integer;
  end;


  TLojasResponseDTO  = record
    Sucesso: Boolean;
    Lojas: TListaLojasModel;
  end;

function LoginResponseParaJson(const ADto: TLoginResponseDTO): TJSONObject;
function RefreshResponseParaJson(const ADto: TRefreshResponseDTO): TJSONObject;

function LojasResponseParaJson(const AResp: TLojasResponseDTO): TJSONObject;

implementation

function LoginResponseParaJson(const ADto: TLoginResponseDTO): TJSONObject;
var
  JsonUsuario, JsonLoja: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', ADto.Sucesso);
  Result.Add('accessToken', ADto.AccessToken);
  Result.Add('refreshToken', ADto.RefreshToken);
  Result.Add('expiraEm', ADto.ExpiraEm);

  JsonUsuario := TJSONObject.Create;
  JsonUsuario.Add('id', ADto.Usuario.Id);
  JsonUsuario.Add('usuario', ADto.Usuario.Usuario);
  JsonUsuario.Add('nome', ADto.Usuario.Nome);
  JsonUsuario.Add('perfil', ADto.Usuario.Perfil);
  Result.Add('usuario', JsonUsuario);

  JsonLoja := TJSONObject.Create;
  JsonLoja.Add('codigo', ADto.Loja.Codigo);
  JsonLoja.Add('nome', ADto.Loja.Nome);
  JsonLoja.Add('exigirConferenciaNfEntrada', ADto.Loja.ExigirConferenciaNfEntrada);
  JsonLoja.Add('fluxo', ADto.Loja.fluxo);
  Result.Add('loja', JsonLoja);
end;

function RefreshResponseParaJson(const ADto: TRefreshResponseDTO): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', ADto.Sucesso);
  Result.Add('accessToken', ADto.AccessToken);
  Result.Add('refreshToken', ADto.RefreshToken);
  Result.Add('expiraEm', ADto.ExpiraEm);
end;


function LojasResponseParaJson(const AResp: TLojasResponseDTO): TJSONObject;
var
  JsonItem: TJSONObject;
  JsonLojas: TJSONArray;
  I: Integer;
begin
  Result := TJSONObject.Create;
  Result.Add('sucesso', AResp.Sucesso);

  JsonLojas := TJSONArray.Create;
  for I := 0 to High(AResp.Lojas) do
  begin
    JsonItem := TJSONObject.Create;
    JsonItem.Add('codLoja', AResp.Lojas[I].Codigo);
    JsonItem.Add('exigeConf', AResp.Lojas[I].ExigirConferenciaNfEntrada);
    JsonItem.Add('fluxo', AResp.Lojas[I].Fluxo);
    JsonItem.Add('nome', AResp.Lojas[I].Nome);
    JsonLojas.Add(JsonItem);
  end;
  Result.Add('lojas', JsonLojas);
end;

end.
