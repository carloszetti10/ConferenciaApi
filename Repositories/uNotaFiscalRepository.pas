unit uNotaFiscalRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uNotaFiscalModel;

type
  (*
    Repositorio de notas fiscais.
    TODO: Mapear tabelas reais de entrada/notas fiscais do ERP Nortesys.
  *)
  TNotaFiscalRepository = class
  public
    function BuscarPorNumero(const ANumeroNota, ACorrelationId: string): TNotaFiscalModel;
  end;

implementation

function TNotaFiscalRepository.BuscarPorNumero(const ANumeroNota, ACorrelationId: string): TNotaFiscalModel;
begin
  Result := nil;
  // TODO: Implementar usando TConexaoBanco.Create(ACorrelationId) e TZQuery parametrizada.
end;

end.
