unit uConferenciaRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uConferenciaModel,uconferenciaItemModel;

type
  { TConferenciaRepository }

  TDadosItemNotaErp = record
    Item: Integer;
    CodigoProduto: Int64;
    Nome: string;
    CodigoBarra: Int64;
    QuantidadeEsperada: Double;
    Unidade: string;
    FatorConversao: Double;
    CodEnderecamento : String;
    Bloco, Rua, Platel : string;
  end;

  TListaItensNotaErp = array of TDadosItemNotaErp;

  TConferenciaRepository = class
  public
    function BuscarPorId(const AId: Integer; const ACorrelationId: string): TConferenciaModel;
    function TokenNfeExisteNaLoja(const ANfe: string; ACodLoja: Integer; const ACorrelationId: string): Boolean;

    function BuscarItensNotaErp(ACodLoja: Integer; const ANumeroNota, ACorrelationId: string): TListaItensNotaErp;
    function InserirCabecalhoConferencia(ACodLoja: Integer; const ANumeroNota, AToken, ACorrelationId: string; ABanco: TConexaoBanco = nil): Int64;
    procedure InserirItemConferencia(ACodigoConferencia: Int64; const AItem: TDadosItemNotaErp; const ACorrelationId: string; ABanco: TConexaoBanco = nil);


    function BuscarPeloTokenELoja(const AToken: string; ACodLoja: Integer;const ACorrelationId: string): TConferenciaModel;
    function BuscarCabecalhoPorIdELoja(AIdConferencia: Int64; ACodLoja: Integer; const ACorrelationId: string): TConferenciaModel;
    procedure InserirIdOperacao(const AIdOperacao : String; AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure AlterarStatus(const AStatus: string; AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure InserirUsuarioInicio(AIdConferencia, AIdUsuario: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure InserirDataInicio(AIdConferencia : Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    function BuscarItemPorCodigo(AIdConferencia: Int64;const ACodigoEnderecamento, ACodigoBarras: string;const ACorrelationId: String): TConferenciaItemModel;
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
            Result.JustificativaLiberacao := Query.FieldByName('JUSTIFICATIVA_LIBERACAO').AsString;

          // Buscar os itens da conferência
          QueryItens := Banco.CriarQuery(
            'SELECT * FROM CONFERENCIA_NF_ITENS ' +
            'WHERE CODIGO_CONFERENCIA = :CODIGO ' +
            'AND STATUS <> ''PENDENTE'' ' +
            'ORDER BY ITEM');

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

                if not QueryItens.FieldByName('NOME').IsNull then
                  Item.Nome := QueryItens.FieldByName('NOME').AsString;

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

function TConferenciaRepository.BuscarCabecalhoPorIdELoja(AIdConferencia: Int64;
  ACodLoja: Integer; const ACorrelationId: string): TConferenciaModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := nil;
  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    try
      Banco.Conectar;
      Query := Banco.CriarQuery(
        'SELECT CODIGO, CODOPERACAOAPP, TOKENNOTA, CODLOJA, NUMERONF, STATUS ' +
        'FROM CONFERENCIA_NF ' +
        'WHERE CODIGO = :CODIGO AND CODLOJA = :CODLOJA'
      );
      try
        Query.ParamByName('CODIGO').AsLargeInt := AIdConferencia;
        Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
        Query.Open;

        if not Query.IsEmpty then
        begin
          Result := TConferenciaModel.Create;
          Result.Codigo := Query.FieldByName('CODIGO').AsLargeInt;
          if not Query.FieldByName('CODOPERACAOAPP').IsNull then
            Result.CodOperacaoApp := Query.FieldByName('CODOPERACAOAPP').AsString;
          if not Query.FieldByName('TOKENNOTA').IsNull then
            Result.TokenNota := Query.FieldByName('TOKENNOTA').AsString;
          Result.CodLoja := Query.FieldByName('CODLOJA').AsLargeInt;
          if not Query.FieldByName('NUMERONF').IsNull then
            Result.NumeroNF := Query.FieldByName('NUMERONF').AsString;
          if not Query.FieldByName('STATUS').IsNull then
            Result.Status := Query.FieldByName('STATUS').AsString;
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

function TConferenciaRepository.BuscarItemPorCodigo(AIdConferencia: Int64;
  const ACodigoEnderecamento, ACodigoBarras: string;
  const ACorrelationId: String): TConferenciaItemModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
  EnderecamentoLimpo, BarrasLimpo: string;
  TemEnderecamento, TemBarras: Boolean;
  CodigoBarraNum: Int64;
begin
  Result := nil;

  EnderecamentoLimpo := Trim(ACodigoEnderecamento);
  BarrasLimpo := Trim(ACodigoBarras);
  TemEnderecamento := EnderecamentoLimpo <> '';
  TemBarras := (BarrasLimpo <> '') and TryStrToInt64(BarrasLimpo, CodigoBarraNum);

  if (not TemEnderecamento) and (not TemBarras) then
    Exit;

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;

    Query := Banco.CriarQuery(
      'SELECT * FROM CONFERENCIA_NF_ITENS ' +
      'WHERE CODIGO_CONFERENCIA = :CODIGO_CONFERENCIA ' +
      'AND ( ' +
      '  (:TEM_ENDERECAMENTO = 1 AND CODIGO_ENDERECAMENTO = :CODIGO_ENDERECAMENTO) ' +
      '  OR ' +
      '  (:TEM_BARRAS = 1 AND CODIGO_BARRA = :CODIGO_BARRAS) ' +
      ')'
    );

    try
      Query.ParamByName('CODIGO_CONFERENCIA').AsLargeInt := AIdConferencia;

      if TemEnderecamento then
      begin
        Query.ParamByName('TEM_ENDERECAMENTO').AsInteger := 1;
        Query.ParamByName('CODIGO_ENDERECAMENTO').AsString := EnderecamentoLimpo;
      end
      else
      begin
        Query.ParamByName('TEM_ENDERECAMENTO').AsInteger := 0;
        Query.ParamByName('CODIGO_ENDERECAMENTO').AsString := '';
      end;

      if TemBarras then
      begin
        Query.ParamByName('TEM_BARRAS').AsInteger := 1;
        Query.ParamByName('CODIGO_BARRAS').AsLargeInt := CodigoBarraNum;
      end
      else
      begin
        Query.ParamByName('TEM_BARRAS').AsInteger := 0;
        Query.ParamByName('CODIGO_BARRAS').AsLargeInt := 0;
      end;

      Query.Open;

      if not Query.IsEmpty then
      begin
        Result := TConferenciaItemModel.Create;
        try
          Result.Codigo := Query.FieldByName('CODIGO').AsLargeInt;
          Result.CodigoConferencia := Query.FieldByName('CODIGO_CONFERENCIA').AsLargeInt;
          Result.Item := Query.FieldByName('ITEM').AsInteger;
          if not Query.FieldByName('NOME').IsNull then
            Result.Nome := Query.FieldByName('NOME').AsString;
          if not Query.FieldByName('CODIGO_ENDERECAMENTO').IsNull then
            Result.CodigoEnderecamento := Query.FieldByName('CODIGO_ENDERECAMENTO').AsString;
          if not Query.FieldByName('ENDERECO').IsNull then
            Result.Endereco := Query.FieldByName('ENDERECO').AsString;
          if not Query.FieldByName('CODIGO_PRODUTO').IsNull then
            Result.CodigoProduto := Query.FieldByName('CODIGO_PRODUTO').AsLargeInt;
          if not Query.FieldByName('CODIGO_BARRA').IsNull then
            Result.CodigoBarra := Query.FieldByName('CODIGO_BARRA').AsLargeInt;
          if not Query.FieldByName('QUANTIDADE_ESPERADA').IsNull then
            Result.QuantidadeEsperada := Query.FieldByName('QUANTIDADE_ESPERADA').AsFloat;
          if not Query.FieldByName('QUANTIDADE_CONFERIDA').IsNull then
            Result.QuantidadeConferida := Query.FieldByName('QUANTIDADE_CONFERIDA').AsFloat;
          if not Query.FieldByName('STATUS').IsNull then
            Result.Status := Query.FieldByName('STATUS').AsString;
          if not Query.FieldByName('UNIDADE').IsNull then
            Result.Unidade := Query.FieldByName('UNIDADE').AsString;
          if not Query.FieldByName('FATOR_CONVERSAO').IsNull then
            Result.FatorConversao := Query.FieldByName('FATOR_CONVERSAO').AsFloat;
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


//BUSCAR PRODUTOS DA NOTA
function TConferenciaRepository.BuscarItensNotaErp(ACodLoja: Integer;
    const ANumeroNota, ACorrelationId: string): TListaItensNotaErp;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
  Count: Integer;
begin
  Result := nil;
  Count := 0;
  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT ' +
      '  NI.ITEM, ' +
      '  NI.PRODUTO, ' +
      '  P.NOME, ' +
      '  P.CBARRA, ' +
      '  NI.QUANTIDADE, ' +
      '  P.UNIDADE_COMPRA AS UNIDADE, ' +
      '  NI.EMBALAGEM AS FATOR_CONVERSAO, ' +
      '  PL.CODIGO_ENDERECAMENTO, ' +
      '  PL.BLOCO, ' +
      '  PL.RUA, ' +
      '  PL.PLATEL ' +
      'FROM NFITENS NI ' +
      'INNER JOIN PRODLOJAS PL ON PL.CODIGO = NI.PRODUTO ' +
      'INNER JOIN PRODUTOS P ON P.CODIGO = PL.CODIGO ' +
      'WHERE NI.NNF = :NUMERONF ' +
      'AND NI.CODLOJA = :CODLOJA ' +
      'ORDER BY NI.ITEM');
    try
      Query.ParamByName('NUMERONF').AsString := Trim(ANumeroNota);
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.Open;

      while not Query.EOF do
      begin
        SetLength(Result, Count + 1);
        Result[Count].Item := Query.FieldByName('ITEM').AsInteger;
        Result[Count].CodigoProduto := Query.FieldByName('PRODUTO').AsLargeInt;
        Result[Count].Nome := Query.FieldByName('NOME').AsString;
        Result[Count].CodigoBarra := Query.FieldByName('CBARRA').AsLargeInt;
        Result[Count].QuantidadeEsperada := Query.FieldByName('QUANTIDADE').AsFloat;
        Result[Count].Unidade := Query.FieldByName('UNIDADE').AsString;
        Result[Count].FatorConversao := Query.FieldByName('FATOR_CONVERSAO').AsFloat;
        Result[Count].CodEnderecamento := Query.FieldByName('CODIGO_ENDERECAMENTO').AsString;

        Result[Count].Bloco := Query.FieldByName('BLOCO').AsString;
        Result[Count].Rua := Query.FieldByName('RUA').AsString;
        Result[Count].Platel := Query.FieldByName('PLATEL').AsString;
        Inc(Count);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TConferenciaRepository.InserirCabecalhoConferencia(ACodLoja: Integer;const ANumeroNota, AToken, ACorrelationId: string;ABanco: TConexaoBanco): Int64;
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
      'INSERT INTO CONFERENCIA_NF (CODLOJA, NUMERONF, TOKENNOTA) ' +
      'OUTPUT INSERTED.CODIGO ' +
      'VALUES (:CODLOJA, :NUMERONF, :TOKEN)');
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.ParamByName('NUMERONF').AsString := Trim(ANumeroNota);
      Query.ParamByName('TOKEN').AsString := AToken;
      Query.Open;

      if not Query.IsEmpty then
        Result := Query.FieldByName('CODIGO').AsLargeInt;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

procedure TConferenciaRepository.InserirItemConferencia(
    ACodigoConferencia: Int64; const AItem: TDadosItemNotaErp;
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
      'INSERT INTO CONFERENCIA_NF_ITENS (' +
      '  CODIGO_CONFERENCIA, NOME, ITEM, CODIGO_PRODUTO, CODIGO_BARRA, ' +
      '  QUANTIDADE_ESPERADA, QUANTIDADE_CONFERIDA, UNIDADE, FATOR_CONVERSAO, STATUS' +
      ') VALUES (' +
      '  :CODIGO_CONFERENCIA, :NOME, :ITEM, :CODIGO_PRODUTO, :CODIGO_BARRA, ' +
      '  :QUANTIDADE_ESPERADA, 0, :UNIDADE, :FATOR_CONVERSAO, ''PENDENTE''' +
      ')');
    try
      Query.ParamByName('CODIGO_CONFERENCIA').AsLargeInt := ACodigoConferencia;
      Query.ParamByName('NOME').AsString := AItem.Nome;
      Query.ParamByName('ITEM').AsInteger := AItem.Item;
      Query.ParamByName('CODIGO_PRODUTO').AsLargeInt := AItem.CodigoProduto;
      Query.ParamByName('CODIGO_BARRA').AsLargeInt := AItem.CodigoBarra;
      Query.ParamByName('QUANTIDADE_ESPERADA').AsFloat := AItem.QuantidadeEsperada;
      Query.ParamByName('UNIDADE').AsString := AItem.Unidade;
      Query.ParamByName('FATOR_CONVERSAO').AsFloat := AItem.FatorConversao;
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
