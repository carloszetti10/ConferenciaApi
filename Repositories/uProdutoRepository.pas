unit uProdutoRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase,uconferenciaItemModel;

type
  (*
    Repositorio de produtos.
    TODO: Mapear tabela e colunas reais de produtos/codigos de barras do ERP Nortesys.
  *)

  { TProdutoRepository }

  TProdutoRepository = class
  public
    function BuscarPorCodigoBarras(const ACodigoBarras, ACorrelationId: string): TConferenciaItemModel;
  end;

implementation

function TProdutoRepository.BuscarPorCodigoBarras(const ACodigoBarras,
  ACorrelationId: string): TConferenciaItemModel;
begin
  Result := nil;
  // TODO: Implementar usando TConexaoBanco.Create(ACorrelationId) e TZQuery parametrizada.
end;

end.
