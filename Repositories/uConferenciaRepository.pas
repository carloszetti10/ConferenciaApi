unit uConferenciaRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uConferenciaModel,uconferenciaItemModel;

type
  { TConferenciaRepository }

  TConferenciaRepository = class
  public
    function BuscarPorId(const AId: Integer; const ACorrelationId: string): TConferenciaModel;
    function TokenNfeExisteNaLoja(const ANfe: string; ACodLoja: Integer; const ACorrelationId: string): Boolean;
    procedure SalvarTokenConferencia(ACodLoja: Integer; const ANumeroNota, AToken, ACorrelationId: string);

    function BuscarPeloTokenELoja(const AToken: string; ACodLoja: Integer;const ACorrelationId: string): TConferenciaModel;
    procedure InserirIdOperacao(const AIdOperacao : String; AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure AlterarStatus(const AStatus: string; AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure InserirUsuarioInicio(AIdConferencia, AIdUsuario: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure InserirDataInicio(AIdConferencia : Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
  end;

implementation

function TConferenciaRepository.BuscarPorId(const AId: Integer; const ACorrelationId: string): TConferenciaModel;
begin
  Result := nil;
  // TODO: Implementar usando TConexaoBanco.Create(ACorrelationId) e TZQuery parametrizada.
end;


function TConferenciaRepository.TokenNfeExisteNaLoja(const ANfe: string;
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
        'WHERE NUMERONF = :NF AND CODLOJA = :CODLOJA' );
      try
        Query.ParamByName('NF').AsString := ANfe;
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
          'INSERT INTO CONFERENCIA_NF (CODLOJA, NUMERONF, TOKENNOTA) ' +
          'VALUES (:CODLOJA, :NUMERONF, :TOKEN)');
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('NUMERONF').AsString := Trim(ANumeroNota);
      Query.ParamByName('TOKEN').AsString := AToken;
      Query.ExecSQL;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TConferenciaRepository.BuscarPeloTokenELoja(
  const AToken: string;
  ACodLoja: Integer;
  const ACorrelationId: string
): TConferenciaModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
  QueryItens: TZQuery;
  Item: TConferenciaItemModel;
begin
  Result := nil;

  try

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;

    Query := Banco.CriarQuery(
      'SELECT * FROM CONFERENCIA_NF ' +
      'WHERE TOKENNOTA = :TOKEN AND CODLOJA = :CODLOJA'
    );

    try
      Query.ParamByName('TOKEN').AsString := Trim(AToken);
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.Open;

      if not Query.IsEmpty then
      begin
        Result := TConferenciaModel.Create;

        Result.Codigo := Query.FieldByName('CODIGO').AsLargeInt;

        if not Query.FieldByName('CODOPERACAOAPP').IsNull then
          Result.CodOperacaoApp := Query.FieldByName('CODOPERACAOAPP').AsString;

        Result.TokenNota := Query.FieldByName('TOKENNOTA').AsString;
        Result.CodLoja := Query.FieldByName('CODLOJA').AsLargeInt;
        Result.NumeroNF := Query.FieldByName('NUMERONF').AsString;
        Result.Status := Query.FieldByName('STATUS').AsString;

        if not Query.FieldByName('USUARIO_INICIO').IsNull then
          Result.UsuarioInicio := Query.FieldByName('USUARIO_INICIO').AsLargeInt;

        if not Query.FieldByName('USUARIO_TERMINO').IsNull then
          Result.UsuarioTermino := Query.FieldByName('USUARIO_TERMINO').AsLargeInt;

        if not Query.FieldByName('USUARIO_LIBERACAO').IsNull then
          Result.UsuarioLiberacao := Query.FieldByName('USUARIO_LIBERACAO').AsLargeInt;

        if not Query.FieldByName('DATA_INICIO').IsNull then
          Result.DataInicio := Query.FieldByName('DATA_INICIO').AsDateTime;

        if not Query.FieldByName('DATA_TERMINO').IsNull then
          Result.DataTermino := Query.FieldByName('DATA_TERMINO').AsDateTime;

        Result.DataCadastro := Query.FieldByName('DATA_CADASTRO').AsDateTime;

        if not Query.FieldByName('DATA_LIBERACAO').IsNull then
          Result.DataLiberacao := Query.FieldByName('DATA_LIBERACAO').AsDateTime;

        if not Query.FieldByName('JUSTIFICATIVA_LIBERACAO').IsNull then
          Result.JustificativaLiberacao :=
            Query.FieldByName('JUSTIFICATIVA_LIBERACAO').AsString;

        // Buscar os itens da conferência
        QueryItens := Banco.CriarQuery(
          'SELECT * FROM CONFERENCIA_NF_ITENS ' +
          'WHERE CODIGO_CONFERENCIA = :CODIGO ' +
          'ORDER BY ITEM'
        );

        try
          QueryItens.ParamByName('CODIGO').AsLargeInt := Result.Codigo;
          QueryItens.Open;

          while not QueryItens.EOF do
          begin
            Item := TConferenciaItemModel.Create;
            try
              Item.Codigo := QueryItens.FieldByName('CODIGO').AsLargeInt;
              Item.CodigoConferencia := QueryItens.FieldByName('CODIGO_CONFERENCIA').AsLargeInt;
              Item.Item := QueryItens.FieldByName('ITEM').AsInteger;

              if not QueryItens.FieldByName('CODIGO_ENDERECAMENTO').IsNull then
                Item.CodigoEnderecamento := QueryItens.FieldByName('CODIGO_ENDERECAMENTO').AsString;

              if not QueryItens.FieldByName('ENDERECO').IsNull then
                Item.Endereco := QueryItens.FieldByName('ENDERECO').AsString;

              Item.CodigoProduto := QueryItens.FieldByName('CODIGO_PRODUTO').AsLargeInt;
              Item.CodigoBarra := QueryItens.FieldByName('CODIGO_BARRA').AsLargeInt;

              Item.QuantidadeEsperada := QueryItens.FieldByName('QUANTIDADE_ESPERADA').AsFloat;

              Item.QuantidadeConferida := QueryItens.FieldByName('QUANTIDADE_CONFERIDA').AsFloat;

              Item.Status := QueryItens.FieldByName('STATUS').AsString;

              if not QueryItens.FieldByName('UNIDADE').IsNull then
                Item.Unidade := QueryItens.FieldByName('UNIDADE').AsString;

              Item.FatorConversao := QueryItens.FieldByName('FATOR_CONVERSAO').AsFloat;

              Result.Itens.Add(Item);
              Item := nil;
            finally
              Item.Free;
            end;

            QueryItens.Next;
          end;

        finally
          QueryItens.Free;
        end;

      end;

    finally
      Query.Free;
    end;

  except
    Result.Free;
    Result := nil;
    raise;
  end;


  finally
    Banco.Free;
  end;
end;

procedure TConferenciaRepository.InserirIdOperacao(const AIdOperacao: String;
  AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco);
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;
    Query := Banco.CriarQuery(
      'UPDATE CONFERENCIA_NF SET CODOPERACAOAPP = :CODOPERACAO WHERE CODIGO = :ID');
    try
      Query.ParamByName('CODOPERACAO').AsString := AIdOperacao;
      Query.ParamByName('ID').AsLargeInt := AIdConferencia;
      Query.ExecSQL;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

procedure TConferenciaRepository.AlterarStatus(const AStatus: string;
  AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco);
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;
    Query := Banco.CriarQuery(
      'UPDATE CONFERENCIA_NF SET STATUS = :STATUS WHERE CODIGO = :ID');
    try
      Query.ParamByName('STATUS').AsString := Trim(AStatus);
      Query.ParamByName('ID').AsLargeInt := AIdConferencia;
      Query.ExecSQL;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

procedure TConferenciaRepository.InserirUsuarioInicio(AIdConferencia,
  AIdUsuario: Int64; const ACorrelationId: string; ABanco: TConexaoBanco);
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;
    Query := Banco.CriarQuery(
      'UPDATE CONFERENCIA_NF SET USUARIO_INICIO = :USUARIO WHERE CODIGO = :ID');
    try
      Query.ParamByName('USUARIO').AsLargeInt := AIdUsuario;
      Query.ParamByName('ID').AsLargeInt := AIdConferencia;
      Query.ExecSQL;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

procedure TConferenciaRepository.InserirDataInicio(AIdConferencia: Int64;
  const ACorrelationId: string; ABanco: TConexaoBanco);
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;
    Query := Banco.CriarQuery(
      'UPDATE CONFERENCIA_NF SET DATA_INICIO = SYSUTCDATETIME() WHERE CODIGO = :ID AND DATA_INICIO IS NULL');
    try
      Query.ParamByName('ID').AsLargeInt := AIdConferencia;
      Query.ExecSQL;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;




end.
