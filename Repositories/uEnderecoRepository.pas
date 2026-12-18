unit uEnderecoRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uEnderecoModel;

type
  (*
    Repositorio de enderecos de estoque.
    TODO: Mapear tabelas reais de enderecamento do ERP Nortesys.
  *)
  TEnderecoRepository = class
  public
    function BuscarPorIdentificador(const AIdentificador, ACorrelationId: string): TEnderecoModel;
  end;

implementation

function TEnderecoRepository.BuscarPorIdentificador(const AIdentificador, ACorrelationId: string): TEnderecoModel;
begin
  Result := nil;
  // TODO: Implementar usando TConexaoBanco.Create(ACorrelationId) e TZQuery parametrizada.
end;

end.
