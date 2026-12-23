unit uUsuarioModel;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils;

type
  TIntegerArray = array of Integer;

  { Dados da loja consultados em EMPRESA }
  TDadosLojaModel = record
    Codigo: Integer;
    Nome: string;
    ExigirConferenciaNfEntrada: Boolean;
    Fluxo : Integer;
  end;
  TListaLojasModel = array of TDadosLojaModel;

  { Modelo de usuario da tabela USUARIONEW + FUNCIONARIO }
  TUsuarioModel = class
  private
    FCodigo: Integer;
    FLogin: string;
    FNome: string;
    FSenhaHash: string;
    FPerfil: string;
    FLojaPadrao: Integer;
    FLojasPermitidas: TIntegerArray;
  public
    function PossuiAcessoLoja(ALoja: Integer): Boolean;

    property Codigo: Integer read FCodigo write FCodigo;
    property Login: string read FLogin write FLogin;
    property Nome: string read FNome write FNome;
    property SenhaHash: string read FSenhaHash write FSenhaHash;
    property Perfil: string read FPerfil write FPerfil;
    property LojaPadrao: Integer read FLojaPadrao write FLojaPadrao;
    property LojasPermitidas: TIntegerArray read FLojasPermitidas write FLojasPermitidas;
  end;

implementation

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
