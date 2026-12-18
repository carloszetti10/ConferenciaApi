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

  { TConferenciaRepository }

  TConferenciaRepository = class
  public
    function BuscarPorId(const AId: Integer; const ACorrelationId: string): TConferenciaModel;
    function TokenExisteNaLoja(const AToken: string; ACodLoja: Integer; const ACorrelationId: string): Boolean;
    procedure SalvarTokenConferencia(ACodLoja: Integer; const ANumeroNota, AToken, ACorrelationId: string);
  end;

implementation

function TConferenciaRepository.BuscarPorId(const AId: Integer; const ACorrelationId: string): TConferenciaModel;
begin
  Result := nil;
  // TODO: Implementar usando TConexaoBanco.Create(ACorrelationId) e TZQuery parametrizada.
end;


function TConferenciaRepository.TokenExisteNaLoja(const AToken: string;
      ACodLoja: Integer; const ACorrelationId: string): Boolean;
var
      Banco: TConexaoBanco;
      Query: TZQuery;
 begin
      Result := False;
      Banco := TConexaoBanco.Create(ACorrelationId);
      try
        Banco.Conectar;
        Query := Banco.CriarQuery(
          'SELECT TOP 1 1 FROM CONFERENCIA_NF ' +
          'WHERE TOKENNOTA = :TOKEN AND CODLOJA = :CODLOJA'
        );
        try
          Query.ParamByName('TOKEN').AsString := AToken;
          Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
          Query.Open;
          Result := not Query.IsEmpty;
        finally
          Query.Free;
        end;
      finally
        Banco.Free;
      end;
end;

procedure TConferenciaRepository.SalvarTokenConferencia(ACodLoja: Integer;
   const ANumeroNota, AToken, ACorrelationId: string);
var
Banco: TConexaoBanco;
Query: TZQuery;
begin
  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
          'INSERT INTO SUA_TABELA_TOKEN (CODLOJA, NUMERONOTA, TOKEN) ' +
          'VALUES (:CODLOJA, :NUMERONOTA, :TOKEN)');
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('NUMERONOTA').AsString := Trim(ANumeroNota);
      Query.ParamByName('TOKEN').AsString := AToken;
      Query.ExecSQL;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;


end.
