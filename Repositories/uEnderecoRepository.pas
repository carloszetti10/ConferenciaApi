unit uEnderecoRepository;

{$mode Delphi}

interface

uses
  SysUtils, ZDataset, uDatabase, uEnderecoModel;

type
  TDadosEnderecoErp = record
    ProdutoEncontrado: Boolean;
    Bloco: string;
    Rua: string;
    Platel: string;
    Andar: string;
  end;

  { TEnderecoRepository }

  TEnderecoRepository = class
  public
    function BuscarEnderecoProdutoErp(ACodLoja: Integer; AIdProduto: Int64;const ACorrelationId: string): TDadosEnderecoErp;
    function BuscarPorLocal(ACodLoja: Integer; const ABloco, ARua, APlatel, AAndar, ACorrelationId: string; ABanco: TConexaoBanco = nil): TEnderecoModel;
    function InserirEndereco(ACodLoja: Integer; const ABloco, ARua, APlatel, AAndar, ACodigoEtiqueta,ACorrelationId: string; ABanco: TConexaoBanco = nil): Int64;

  end;

implementation

function TEnderecoRepository.BuscarEnderecoProdutoErp(ACodLoja: Integer; AIdProduto: Int64;
  const ACorrelationId: string): TDadosEnderecoErp;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := Default(TDadosEnderecoErp);
  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT BLOCO, RUA, PLATEL, ANDAR ' +
      'FROM PRODLOJAS ' +
      'WHERE CODIGO = :CODIGO AND CODLOJA = :CODLOJA'
    );
    try
      Query.ParamByName('CODIGO').AsLargeInt := AIdProduto;
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.Open;

      if not Query.IsEmpty then
      begin
        Result.ProdutoEncontrado := True;
        Result.Bloco := Trim(Query.FieldByName('BLOCO').AsString);
        Result.Rua := Trim(Query.FieldByName('RUA').AsString);
        Result.Platel := Trim(Query.FieldByName('PLATEL').AsString);
        Result.Andar := Trim(Query.FieldByName('ANDAR').AsString);
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TEnderecoRepository.BuscarPorLocal(ACodLoja: Integer; const ABloco,
  ARua, APlatel, AAndar, ACorrelationId: string; ABanco: TConexaoBanco
  ): TEnderecoModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := nil;
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;

    Query := Banco.CriarQuery(
      'SELECT CODENDERECO, CODLOJA, BLOCO, RUA, PLATEL, ANDAR, CODIGO_ETIQUETA, DATA_CADASTRO ' +
      'FROM CONF_ENDERECOS ' +
      'WHERE CODLOJA = :CODLOJA AND BLOCO = :BLOCO AND RUA = :RUA AND PLATEL = :PLATEL AND ANDAR = :ANDAR'
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('BLOCO').AsString := Trim(ABloco);
      Query.ParamByName('RUA').AsString := Trim(ARua);
      Query.ParamByName('PLATEL').AsString := Trim(APlatel);
      Query.ParamByName('ANDAR').AsString := Trim(AAndar);
      Query.Open;

      if not Query.IsEmpty then
      begin
        Result := TEnderecoModel.Create;
        Result.Codigo := Query.FieldByName('CODENDERECO').AsLargeInt;
        Result.CodLoja := Query.FieldByName('CODLOJA').AsInteger;
        Result.Bloco := Trim(Query.FieldByName('BLOCO').AsString);
        Result.Rua := Trim(Query.FieldByName('RUA').AsString);
        Result.Platel := Trim(Query.FieldByName('PLATEL').AsString);
        Result.Andar := Trim(Query.FieldByName('ANDAR').AsString);
        Result.CodigoEtiqueta := Trim(Query.FieldByName('CODIGO_ETIQUETA').AsString);
        Result.DataCadastro := Query.FieldByName('DATA_CADASTRO').AsDateTime;
      end;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

function TEnderecoRepository.InserirEndereco(ACodLoja: Integer;
  const ABloco, ARua, APlatel, AAndar, ACodigoEtiqueta, ACorrelationId: string;
  ABanco: TConexaoBanco): Int64;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := 0;
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;

    Query := Banco.CriarQuery(
      'INSERT INTO CONF_ENDERECOS (CODLOJA, BLOCO, RUA, PLATEL, ANDAR, CODIGO_ETIQUETA) ' +
      'OUTPUT INSERTED.CODENDERECO ' +
      'VALUES (:CODLOJA, :BLOCO, :RUA, :PLATEL, :ANDAR, :CODIGO_ETIQUETA)'
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('BLOCO').AsString := Trim(ABloco);
      Query.ParamByName('RUA').AsString := Trim(ARua);
      Query.ParamByName('PLATEL').AsString := Trim(APlatel);
      Query.ParamByName('ANDAR').AsString := Trim(AAndar);
      Query.ParamByName('CODIGO_ETIQUETA').AsString := Trim(ACodigoEtiqueta);
      Query.Open;

      if not Query.IsEmpty then
        Result := Query.Fields[0].AsLargeInt;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;



end.

