unit uAuthDTO;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, fpjson;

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

function LoginResponseParaJson(const ADto: TLoginResponseDTO): TJSONObject;
function RefreshResponseParaJson(const ADto: TRefreshResponseDTO): TJSONObject;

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

end.
