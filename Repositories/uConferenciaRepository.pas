unit uConferenciaRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uConferenciaModel;

type
  (*
    Repositorio de conferencias de estoque.
    TODO: Mapear tabelas de conferencia e implementar gravacao com suporte a transacao
    (Banco.IniciarTransacao / Banco.ConfirmarTransacao / Banco.DesfazerTransacao).
  *)
  TConferenciaRepository = class
  public
    function BuscarPorId(const AId: Integer; const ACorrelationId: string): TConferenciaModel;
  end;

implementation

function TConferenciaRepository.BuscarPorId(const AId: Integer; const ACorrelationId: string): TConferenciaModel;
begin
  Result := nil;
  // TODO: Implementar usando TConexaoBanco.Create(ACorrelationId) e TZQuery parametrizada.
end;

end.
