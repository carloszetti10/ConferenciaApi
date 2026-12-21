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
  end;

  { TEnderecoRepository }

  TEnderecoRepository = class
  public
    function BuscarEnderecoProdutoErp(ACodLoja: Integer; AIdProduto: Int64;const ACorrelationId: string): TDadosEnderecoErp;
    function BuscarPorLocal(ACodLoja: Integer; const ABloco, ARua, APlatel, ACorrelationId: string; ABanco: TConexaoBanco = nil): TEnderecoModel;
    function InserirEndereco(ACodLoja: Integer; const ABloco, ARua, APlatel, ACodigoEtiqueta,ACorrelationId: string; ABanco: TConexaoBanco = nil): Int64;
    procedure AtualizarEnderecoProduto(ACodLoja: Integer; AIdProduto, AIdEndereco: Int64;const ACorrelationId: string; ABanco: TConexaoBanco = nil);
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
      'SELECT BLOCO, RUA, PLATEL ' +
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
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TEnderecoRepository.BuscarPorLocal(ACodLoja: Integer;
  const ABloco, ARua,APlatel, ACorrelationId: string;
  ABanco: TConexaoBanco): TEnderecoModel;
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
      'SELECT CODENDERECO, CODLOJA, BLOCO, RUA, PLATEL, CODIGO_ETIQUETA, DATA_CADASTRO ' +
      'FROM CONF_ENDERECOS ' +
      'WHERE CODLOJA = :CODLOJA AND BLOCO = :BLOCO AND RUA = :RUA AND PLATEL = :PLATEL'
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('BLOCO').AsString := Trim(ABloco);
      Query.ParamByName('RUA').AsString := Trim(ARua);
      Query.ParamByName('PLATEL').AsString := Trim(APlatel);
      Query.Open;

      if not Query.IsEmpty then
      begin
        Result := TEnderecoModel.Create;
        Result.Codigo := Query.FieldByName('CODENDERECO').AsLargeInt;
        Result.CodLoja := Query.FieldByName('CODLOJA').AsInteger;
        Result.Bloco := Trim(Query.FieldByName('BLOCO').AsString);
        Result.Rua := Trim(Query.FieldByName('RUA').AsString);
        Result.Platel := Trim(Query.FieldByName('PLATEL').AsString);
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
  const ABloco, ARua, APlatel, ACodigoEtiqueta, ACorrelationId: string;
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
      'INSERT INTO CONF_ENDERECOS (CODLOJA, BLOCO, RUA, PLATEL, CODIGO_ETIQUETA) ' +
      'OUTPUT INSERTED.CODENDERECO ' +
      'VALUES (:CODLOJA, :BLOCO, :RUA, :PLATEL, :CODIGO_ETIQUETA)'
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('BLOCO').AsString := Trim(ABloco);
      Query.ParamByName('RUA').AsString := Trim(ARua);
      Query.ParamByName('PLATEL').AsString := Trim(APlatel);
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



procedure TEnderecoRepository.AtualizarEnderecoProduto(ACodLoja: Integer;
  AIdProduto, AIdEndereco: Int64; const ACorrelationId: string;
  ABanco: TConexaoBanco);
var
  Banco: TConexaoBanco;
  Query, QueryAcao: TZQuery;
  JaExiste: Boolean;
  CodEnderecoAtual: Int64;
begin
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;

    JaExiste := False;
    CodEnderecoAtual := 0;

    Query := Banco.CriarQuery(
      'SELECT TOP 1 CODENDERECO FROM CONF_ENDERECO_PRODUTOS ' +
      'WHERE CODPRODUTO = :CODPRODUTO'
    );
    try
      Query.ParamByName('CODPRODUTO').AsLargeInt := AIdProduto;
      Query.Open;

      if not Query.IsEmpty then
      begin
        JaExiste := True;
        CodEnderecoAtual := Query.FieldByName('CODENDERECO').AsLargeInt;
      end;
    finally
      Query.Free;
    end;

    if not JaExiste then
    begin
      QueryAcao := Banco.CriarQuery(
        'INSERT INTO CONF_ENDERECO_PRODUTOS (CODENDERECO, CODPRODUTO) ' +
        'VALUES (:CODENDERECO, :CODPRODUTO)'
      );
      try
        QueryAcao.ParamByName('CODENDERECO').AsLargeInt := AIdEndereco;
        QueryAcao.ParamByName('CODPRODUTO').AsLargeInt := AIdProduto;
        QueryAcao.ExecSQL;
      finally
        QueryAcao.Free;
      end;
    end
    else if CodEnderecoAtual <> AIdEndereco then
    begin
      QueryAcao := Banco.CriarQuery(
        'UPDATE CONF_ENDERECO_PRODUTOS ' +
        'SET CODENDERECO = :CODENDERECO ' +
        'WHERE CODPRODUTO = :CODPRODUTO'
      );
      try
        QueryAcao.ParamByName('CODENDERECO').AsLargeInt := AIdEndereco;
        QueryAcao.ParamByName('CODPRODUTO').AsLargeInt := AIdProduto;
        QueryAcao.ExecSQL;
      finally
        QueryAcao.Free;
      end;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

end.

