unit uProdutoModel;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, uEnderecoModel;

type
  { Modelo de produto da loja com estoque disponivel e endereco unico vinculado }
  TProdutoModel = class
  private
    FCodigo: Int64;
    FCodLoja: Integer;
    FCodigoEnderecamento: string;
    FDescricao: string;
    FCodigoBarras: string;
    FUnidade: string;
    FQuantidadeTotalDisponivel: Double;
    FBloco: string;
    FRua: string;
    FPlatel: string;
    FAndar: string;
    FEndereco: TEnderecoModel;
  public
    constructor Create;
    destructor Destroy; override;

    property Codigo: Int64 read FCodigo write FCodigo;
    property CodLoja: Integer read FCodLoja write FCodLoja;
    property CodigoEnderecamento: string read FCodigoEnderecamento write FCodigoEnderecamento;
    property Descricao: string read FDescricao write FDescricao;
    property CodigoBarras: string read FCodigoBarras write FCodigoBarras;
    property Unidade: string read FUnidade write FUnidade;
    property QuantidadeTotalDisponivel: Double read FQuantidadeTotalDisponivel write FQuantidadeTotalDisponivel;
    property Bloco: string read FBloco write FBloco;
    property Rua: string read FRua write FRua;
    property Platel: string read FPlatel write FPlatel;
    property Andar: string read FAndar write FAndar;
    property Endereco: TEnderecoModel read FEndereco write FEndereco;
  end;

implementation

constructor TProdutoModel.Create;
begin
  inherited Create;
  FEndereco := nil;
end;

destructor TProdutoModel.Destroy;
begin
  FreeAndNil(FEndereco);
  inherited Destroy;
end;

end.
