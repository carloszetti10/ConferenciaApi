unit uUsuarioModel;

{$MODE DELPHI}{$H+}

interface

type
  (* Modelo base de usuario. TODO: Mapear campos reais da tabela de usuarios do ERP. *)
  TUsuarioModel = class
  private
    FCodigo: Integer;
    FLogin: string;
    FNome: string;
    FPerfil: string;
    FAtivo: Boolean;
  public
    property Codigo: Integer read FCodigo write FCodigo;
    property Login: string read FLogin write FLogin;
    property Nome: string read FNome write FNome;
    property Perfil: string read FPerfil write FPerfil;
    property Ativo: Boolean read FAtivo write FAtivo;
  end;

implementation

end.
