unit uConferenciaItemModel;

{$MODE DELPHI}{$H+}

interface

type
  TConferenciaItemModel = class
  private
    FCodigo: Int64;
    FCodigoConferencia: Int64;
    FNome: string;
    FItem: Integer;
    FCodigoEnderecamento: string;
    FCodigoEndereco: Int64;
    FCodigoProduto: Int64;
    FCodigoEtiqueta: string;
    FCodigoBarra: Int64;
    FQuantidadeEsperada: Double;
    FQuantidadeConferida: Double;
    FStatus: string;
    FUnidade: string;
    FFatorConversao: Double;
    FEndereco: String;
  public
    property Codigo: Int64 read FCodigo write FCodigo;
    property CodigoConferencia: Int64 read FCodigoConferencia write FCodigoConferencia;
    property Nome: string read FNome write FNome;
    property Item: Integer read FItem write FItem;
    property CodigoEnderecamento: string read FCodigoEnderecamento write FCodigoEnderecamento;
    property CodigoProduto: Int64 read FCodigoProduto write FCodigoProduto;
    property CodigoEndereco: Int64 read FCodigoEndereco write FCodigoEndereco;
    property CodigoEtiqueta: string read FCodigoEtiqueta write FCodigoEtiqueta;
    property CodigoBarra: Int64 read FCodigoBarra write FCodigoBarra;
    property QuantidadeEsperada: Double read FQuantidadeEsperada write FQuantidadeEsperada;
    property QuantidadeConferida: Double read FQuantidadeConferida write FQuantidadeConferida;
    property Status: string read FStatus write FStatus;
    property Unidade: string read FUnidade write FUnidade;
    property FatorConversao: Double read FFatorConversao write FFatorConversao;
  end;

implementation

end.

