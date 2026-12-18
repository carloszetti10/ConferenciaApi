unit uUsuarioModel;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils;

type
  TIntegerArray = array of Integer;

  (* Dados da loja retornados no login; TODO: mapear tabela/colunas reais de loja do ERP. *)
  TDadosLojaModel = record
    Codigo: Integer;
    Nome: string;
    ExigirConferenciaNfEntrada: Boolean;
  end;

  (*
    Modelo de usuario para autenticacao e autorizacao.
    TODO: Mapear campos reais da tabela de usuarios/lojas/permissoes do ERP Nortesys.
  *)
  TUsuarioModel = class
  private
    FCodigo: Integer;
    FLogin: string;
    FNome: string;
    FSenhaHash: string;
    FPerfil: string;
    FLojaPadrao: Integer;
    FLojasPermitidas: TIntegerArray;
    FPermissoes: TStringArray;
    FAtivo: Boolean;
  public
    function PossuiPermissao(const APermissao: string): Boolean;
    function PossuiAcessoLoja(ALoja: Integer): Boolean;

    property Codigo: Integer read FCodigo write FCodigo;
    property Login: string read FLogin write FLogin;
    property Nome: string read FNome write FNome;
    property SenhaHash: string read FSenhaHash write FSenhaHash;
    property Perfil: string read FPerfil write FPerfil;
    property LojaPadrao: Integer read FLojaPadrao write FLojaPadrao;
    property LojasPermitidas: TIntegerArray read FLojasPermitidas write FLojasPermitidas;
    property Permissoes: TStringArray read FPermissoes write FPermissoes;
    property Ativo: Boolean read FAtivo write FAtivo;
  end;

implementation

function TUsuarioModel.PossuiPermissao(const APermissao: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(FPermissoes) do
    if SameText(FPermissoes[I], APermissao) then
      Exit(True);
end;

function TUsuarioModel.PossuiAcessoLoja(ALoja: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  if ALoja <= 0 then
    Exit(False);
  if FLojaPadrao = ALoja then
    Exit(True);
  for I := 0 to High(FLojasPermitidas) do
    if FLojasPermitidas[I] = ALoja then
      Exit(True);
end;

end.
