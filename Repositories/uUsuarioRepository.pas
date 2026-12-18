unit uUsuarioRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uUsuarioModel;

type
  (*
    Repositorio de usuarios.
    TODO: Mapear tabela e colunas reais de usuarios do ERP Nortesys antes de implementar.
    NAO utilizar tabelas ou campos ficticios.
  *)
  TUsuarioRepository = class
  public
    function BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel;
  end;

implementation

function TUsuarioRepository.BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := nil;
  // Estrutura pronta para conexao exclusiva e consulta parametrizada:
  // Banco := TConexaoBanco.Create(ACorrelationId);
  // try
  //   Banco.Conectar;
  //   Query := Banco.CriarQuery('SELECT ... WHERE LOGIN = :LOGIN');
  //   try
  //     Query.ParamByName('LOGIN').AsString := ALogin;
  //     Query.Open;
  //   finally
  //     Query.Free;
  //   end;
  // finally
  //   Banco.Free;
  // end;
  if False then
  begin
    Banco := nil;
    Query := nil;
    Banco.Free;
    Query.Free;
  end;
end;

end.
