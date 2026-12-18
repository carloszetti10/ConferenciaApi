unit uNotaFiscalModel;

{$MODE DELPHI}{$H+}

interface

type
  (* Modelo base de nota fiscal. TODO: Mapear campos reais do ERP. *)
  TNotaFiscalModel = class
  private
    FCodigo: Integer;
    FNumero: string;
    FStatus: string;
  public
    property Codigo: Integer read FCodigo write FCodigo;
    property Numero: string read FNumero write FNumero;
    property Status: string read FStatus write FStatus;
  end;

implementation

end.
