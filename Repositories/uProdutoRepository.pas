unit uProdutoRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uProdutoModel, uProdutoDTO, uEnderecoModel;

type
  { Repositorio de consulta de produtos nas tabelas PRODLOJAS, PRODUTOS e CONF_ENDERECOS }
  TProdutoRepository = class
  public
    function ConsultarPorCodigo(ACodLoja: Integer;
      const ACodigoEnderecamento, ACodigoBarras, ACorrelationId: string): TProdutoModel;
    function BuscarEnderecoPorIdOuEtiqueta(ACodLoja: Integer; AIdEndereco: Int64;
      const ACodigoEtiqueta, ACorrelationId: string): TEnderecoModel;
    function ListarProdutosPorEndereco(ACodLoja: Integer;
      const AEndereco: TEnderecoModel; const ACorrelationId: string): TListaProdutosModel;
  end;

implementation

function TProdutoRepository.ConsultarPorCodigo(ACodLoja: Integer;
  const ACodigoEnderecamento, ACodigoBarras, ACorrelationId: string): TProdutoModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
  EndLimpo, BarrasLimpo, Filtro: string;
begin
  Result := nil;
  EndLimpo := Trim(ACodigoEnderecamento);
  BarrasLimpo := Trim(ACodigoBarras);

  if (ACodLoja <= 0) or ((EndLimpo = '') and (BarrasLimpo = '')) then
    Exit;

  if (EndLimpo <> '') and (BarrasLimpo <> '') then
    Filtro := ' AND (PL.CODIGO_ENDERECAMENTO = :CODEND OR P.CBARRA = :CBARRA)'
  else if EndLimpo <> '' then
    Filtro := ' AND PL.CODIGO_ENDERECAMENTO = :CODEND'
  else
    Filtro := ' AND P.CBARRA = :CBARRA';

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT TOP 1 ' +
      '  PL.CODIGO, ' +
      '  PL.CODLOJA, ' +
      '  PL.CODIGO_ENDERECAMENTO, ' +
      '  P.NOME, ' +
      '  P.CBARRA, ' +
      '  P.UNIDADE, ' +
      '  P.UNIDADE_COMPRA, ' +
      '  (ISNULL(PL.EST_ATUAL, 0) - ISNULL(PL.EST_RESERVA, 0)) AS QTD_DISPONIVEL, ' +
      '  PL.BLOCO, ' +
      '  PL.RUA, ' +
      '  PL.PLATEL, ' +
      '  PL.ANDAR, ' +
      '  CE.CODENDERECO, ' +
      '  CE.CODIGO_ETIQUETA ' +
      'FROM PRODLOJAS PL ' +
      'INNER JOIN PRODUTOS P ON P.CODIGO = PL.CODIGO ' +
      'LEFT JOIN CONF_ENDERECOS CE ON CE.CODLOJA = PL.CODLOJA ' +
      '  AND ISNULL(CE.BLOCO, '''') = ISNULL(PL.BLOCO, '''') ' +
      '  AND ISNULL(CE.RUA, '''') = ISNULL(PL.RUA, '''') ' +
      '  AND ISNULL(CE.PLATEL, '''') = ISNULL(PL.PLATEL, '''') ' +
      '  AND ISNULL(CE.ANDAR, '''') = ISNULL(PL.ANDAR, '''') ' +
      'WHERE PL.CODLOJA = :CODLOJA' + Filtro
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      if EndLimpo <> '' then
        Query.ParamByName('CODEND').AsString := EndLimpo;
      if BarrasLimpo <> '' then
        Query.ParamByName('CBARRA').AsString := BarrasLimpo;
      Query.Open;

      if not Query.IsEmpty then
      begin
        Result := TProdutoModel.Create;
        try
          Result.Codigo := Query.FieldByName('CODIGO').AsLargeInt;
          Result.CodLoja := Query.FieldByName('CODLOJA').AsInteger;
          Result.CodigoEnderecamento := Trim(Query.FieldByName('CODIGO_ENDERECAMENTO').AsString);
          Result.Descricao := Trim(Query.FieldByName('NOME').AsString);
          Result.CodigoBarras := Trim(Query.FieldByName('CBARRA').AsString);
          Result.Unidade := Trim(Query.FieldByName('UNIDADE').AsString);
          if Result.Unidade = '' then
            Result.Unidade := Trim(Query.FieldByName('UNIDADE_COMPRA').AsString);

          Result.QuantidadeTotalDisponivel := Query.FieldByName('QTD_DISPONIVEL').AsFloat;
          Result.Bloco := Trim(Query.FieldByName('BLOCO').AsString);
          Result.Rua := Trim(Query.FieldByName('RUA').AsString);
          Result.Platel := Trim(Query.FieldByName('PLATEL').AsString);
          Result.Andar := Trim(Query.FieldByName('ANDAR').AsString);

          if not Query.FieldByName('CODENDERECO').IsNull then
          begin
            Result.Endereco := TEnderecoModel.Create;
            Result.Endereco.Codigo := Query.FieldByName('CODENDERECO').AsLargeInt;
            Result.Endereco.CodLoja := Result.CodLoja;
            Result.Endereco.Bloco := Result.Bloco;
            Result.Endereco.Rua := Result.Rua;
            Result.Endereco.Platel := Result.Platel;
            Result.Endereco.Andar := Result.Andar;
            Result.Endereco.CodigoEtiqueta := Trim(Query.FieldByName('CODIGO_ETIQUETA').AsString);
          end;
        except
          Result.Free;
          Result := nil;
          raise;
        end;
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TProdutoRepository.BuscarEnderecoPorIdOuEtiqueta(ACodLoja: Integer;
  AIdEndereco: Int64; const ACodigoEtiqueta, ACorrelationId: string): TEnderecoModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
  EtiquetaLimpa, Filtro: string;
begin
  Result := nil;
  EtiquetaLimpa := Trim(ACodigoEtiqueta);
  if (ACodLoja <= 0) or ((AIdEndereco <= 0) and (EtiquetaLimpa = '')) then
    Exit;

  if (AIdEndereco > 0) and (EtiquetaLimpa <> '') then
    Filtro := ' AND (CODENDERECO = :IDENDERECO OR CODIGO_ETIQUETA = :ETIQUETA)'
  else if AIdEndereco > 0 then
    Filtro := ' AND CODENDERECO = :IDENDERECO'
  else
    Filtro := ' AND CODIGO_ETIQUETA = :ETIQUETA';

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT TOP 1 CODENDERECO, CODLOJA, BLOCO, RUA, PLATEL, ANDAR, CODIGO_ETIQUETA, DATA_CADASTRO ' +
      'FROM CONF_ENDERECOS ' +
      'WHERE CODLOJA = :CODLOJA' + Filtro
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      if AIdEndereco > 0 then
        Query.ParamByName('IDENDERECO').AsLargeInt := AIdEndereco;
      if EtiquetaLimpa <> '' then
        Query.ParamByName('ETIQUETA').AsString := EtiquetaLimpa;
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
    Banco.Free;
  end;
end;

function TProdutoRepository.ListarProdutosPorEndereco(ACodLoja: Integer;
  const AEndereco: TEnderecoModel; const ACorrelationId: string): TListaProdutosModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
  Prod: TProdutoModel;
  Count, I: Integer;
begin
  Result := nil;
  Count := 0;
  if (ACodLoja <= 0) or (AEndereco = nil) then
    Exit;

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT ' +
      '  PL.CODIGO, ' +
      '  PL.CODLOJA, ' +
      '  PL.CODIGO_ENDERECAMENTO, ' +
      '  P.NOME, ' +
      '  P.CBARRA, ' +
      '  P.UNIDADE, ' +
      '  P.UNIDADE_COMPRA, ' +
      '  (ISNULL(PL.EST_ATUAL, 0) - ISNULL(PL.EST_RESERVA, 0)) AS QTD_DISPONIVEL ' +
      'FROM PRODLOJAS PL ' +
      'INNER JOIN PRODUTOS P ON P.CODIGO = PL.CODIGO ' +
      'WHERE PL.CODLOJA = :CODLOJA ' +
      '  AND ISNULL(PL.BLOCO, '''') = :BLOCO ' +
      '  AND ISNULL(PL.RUA, '''') = :RUA ' +
      '  AND ISNULL(PL.PLATEL, '''') = :PLATEL ' +
      '  AND ISNULL(PL.ANDAR, '''') = :ANDAR ' +
      'ORDER BY P.NOME'
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('BLOCO').AsString := Trim(AEndereco.Bloco);
      Query.ParamByName('RUA').AsString := Trim(AEndereco.Rua);
      Query.ParamByName('PLATEL').AsString := Trim(AEndereco.Platel);
      Query.ParamByName('ANDAR').AsString := Trim(AEndereco.Andar);
      Query.Open;

      try
        while not Query.EOF do
        begin
          Prod := TProdutoModel.Create;
          Prod.Codigo := Query.FieldByName('CODIGO').AsLargeInt;
          Prod.CodLoja := Query.FieldByName('CODLOJA').AsInteger;
          Prod.CodigoEnderecamento := Trim(Query.FieldByName('CODIGO_ENDERECAMENTO').AsString);
          Prod.Descricao := Trim(Query.FieldByName('NOME').AsString);
          Prod.CodigoBarras := Trim(Query.FieldByName('CBARRA').AsString);
          Prod.Unidade := Trim(Query.FieldByName('UNIDADE').AsString);
          if Prod.Unidade = '' then
            Prod.Unidade := Trim(Query.FieldByName('UNIDADE_COMPRA').AsString);
          Prod.QuantidadeTotalDisponivel := Query.FieldByName('QTD_DISPONIVEL').AsFloat;

          SetLength(Result, Count + 1);
          Result[Count] := Prod;
          Inc(Count);
          Query.Next;
        end;
      except
        for I := 0 to High(Result) do
          Result[I].Free;
        Result := nil;
        raise;
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

end.
