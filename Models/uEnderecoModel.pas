unit uEnderecoModel;

{$mode Delphi}

interface

uses
  Classes, SysUtils;


type
  TEnderecoModel = class
  private
    FCodigo: Int64;
    FCodLoja: Integer;
    FBloco: string;
    FRua: string;
    FPlatel: string;
    FAndar: string;
    FCodigoEtiqueta: string;
    FDataCadastro: TDateTime;
  public
    property Codigo: Int64 read FCodigo write FCodigo;
    property CodLoja: Integer read FCodLoja write FCodLoja;
    property Bloco: string read FBloco write FBloco;
    property Rua: string read FRua write FRua;
    property Platel: string read FPlatel write FPlatel;
    property Andar: string read FAndar write FAndar;
    property CodigoEtiqueta: string read FCodigoEtiqueta write FCodigoEtiqueta;
    property DataCadastro: TDateTime read FDataCadastro write FDataCadastro;
  end;

implementation

end.
