unit uEnderecoModel;

{$MODE DELPHI}{$H+}

interface

type
  (* Modelo base de endereco de estoque. TODO: Mapear campos reais do ERP. *)
  TEnderecoModel = class
  private
    FCodigo: Integer;
    FIdentificador: string;
    FAtivo: Boolean;
  public
    property Codigo: Integer read FCodigo write FCodigo;
    property Identificador: string read FIdentificador write FIdentificador;
    property Ativo: Boolean read FAtivo write FAtivo;
  end;

implementation

end.
