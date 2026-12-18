unit uProdutoModel;

{$MODE DELPHI}{$H+}

interface

type
  (* Modelo base de produto. TODO: Mapear campos reais da tabela de produtos do ERP. *)
  TProdutoModel = class
  private
    FCodigo: Integer;
    FDescricao: string;
    FCodigoBarras: string;
  public
    property Codigo: Integer read FCodigo write FCodigo;
    property Descricao: string read FDescricao write FDescricao;
    property CodigoBarras: string read FCodigoBarras write FCodigoBarras;
  end;

implementation

end.
