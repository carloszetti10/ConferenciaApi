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
    CodigoEndereco: Int64;
    Etiqueta: string;
    Nome: string;
    CodigoBarra: string;
    QuantidadeEsperada: Double;
    Unidade: string;
    FatorConversao: Double;
    CodEnderecamento : String;
    Bloco, Rua, Platel, Andar : string;
  end;

  TListaItensNotaErp = array of TDadosItemNotaErp;

  TConferenciaRepository = class
  public
    function TokenNfeExisteNaLoja(const ANfe: string; ACodLoja: Integer; const ACorrelationId: string; ABanco: TConexaoBanco = nil): Boolean;

    function BuscarItensNotaErp(ACodLoja: Integer; const ANumeroNota, ACorrelationId: string): TListaItensNotaErp;
    function InserirCabecalhoConferencia(ACodLoja: Integer; const ANumeroNota, AToken, ACorrelationId: string; ABanco: TConexaoBanco = nil): Int64;
    procedure InserirItemConferencia(ACodigoConferencia: Int64; const AItem: TDadosItemNotaErp; const ACorrelationId: string; ABanco: TConexaoBanco = nil);

    function BuscarPeloTokenELoja(const AToken: string; ACodLoja: Integer;const ACorrelationId: string): TConferenciaModel;
    function BuscarCabecalhoPorTokenELoja(const AToken: string; ACodLoja: Integer; const ACorrelationId: string): TConferenciaModel;
    function BuscarCabecalhoPorIdELoja(AIdConferencia: Int64; ACodLoja: Integer; const ACorrelationId: string): TConferenciaModel;
    function InserirIdOperacao(const AIdOperacao: String; AIdConferencia: Int64;const ACorrelationId: string; ABanco: TConexaoBanco = nil): Boolean;
    procedure AlterarStatus(const AStatus: string; AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure InserirUsuarioInicio(AIdConferencia, AIdUsuario: Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    procedure InserirDataInicio(AIdConferencia : Int64; const ACorrelationId: string; ABanco: TConexaoBanco = nil);
    function AtualizarItemConferenciaFinalizacao(ACodigoConferencia, ACodigoItem: Int64; AQuantidadeConferida: Double; const AStatus, ACorrelationId: string; ABanco: TConexaoBanco = nil): Boolean;
    procedure FinalizarCabecalhoConferencia(AIdConferencia, AIdUsuario: Int64; const AStatus, ACorrelationId: string; ABanco: TConexaoBanco = nil);

    function ValidarChaveERP(const AChave: string; out ACodLoja: Integer; ACorrelationId: string): Boolean;
  end;

implementation

function TConferenciaRepository.TokenNfeExisteNaLoja(const ANfe: string;
  ACodLoja: Integer; const ACorrelationId: string; ABanco: TConexaoBanco): Boolean;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := False;
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;

    Query := Banco.CriarQuery(
      'SELECT TOP 1 1 FROM CONFERENCIA_NF WITH (UPDLOCK, HOLDLOCK) ' +
      'WHERE NUMERONF = :NF AND CODLOJA = :CODLOJA AND STATUS <> ''CANCELADA'' ' );
    try
      Query.ParamByName('NF').AsString := Trim(ANfe);
      Query.ParamByName('CODLOJA').AsInteger := ACodLoja;
      Query.Open;
      Result := not Query.IsEmpty;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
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

                if not QueryItens.FieldByName('CODIGO_ETIQUETA').IsNull then
                  Item.CodigoEtiqueta := QueryItens.FieldByName('CODIGO_ETIQUETA').AsString;

                Item.CodigoProduto := QueryItens.FieldByName('CODIGO_PRODUTO').AsLargeInt;

                Item.CodigoEndereco := QueryItens.FieldByName('CODENDERECO').AsLargeInt;

                if not QueryItens.FieldByName('CODIGO_BARRA').IsNull then
                  Item.CodigoBarra := QueryItens.FieldByName('CODIGO_BARRA').AsString;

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

function TConferenciaRepository.InserirIdOperacao(const AIdOperacao: String;
  AIdConferencia: Int64; const ACorrelationId: string; ABanco: TConexaoBanco): Boolean;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := False;
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;
    Query := Banco.CriarQuery(
      'UPDATE CONFERENCIA_NF SET CODOPERACAOAPP = :CODOPERACAO ' +
      'WHERE CODIGO = :ID ' +
      'AND (CODOPERACAOAPP IS NULL OR CODOPERACAOAPP = '''')');
    try
      Query.ParamByName('CODOPERACAO').AsString := AIdOperacao;
      Query.ParamByName('ID').AsLargeInt := AIdConferencia;
      Query.ExecSQL;
      Result := Query.RowsAffected > 0;   // True = este aparelho ganhou a disputa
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

function TConferenciaRepository.BuscarCabecalhoPorTokenELoja(const AToken: string;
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
      '  PL.PLATEL, ' +
      '  PL.ANDAR ' +
      'FROM NFITENS NI ' +
      'INNER JOIN PRODLOJAS PL ON PL.CODIGO = NI.PRODUTO AND PL.CODLOJA = NI.CODLOJA ' +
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
        Result[Count].CodigoBarra := Query.FieldByName('CBARRA').AsString;
        Result[Count].QuantidadeEsperada := Query.FieldByName('QUANTIDADE').AsFloat;
        Result[Count].Unidade := Query.FieldByName('UNIDADE').AsString;
        Result[Count].FatorConversao := Query.FieldByName('FATOR_CONVERSAO').AsFloat;
        Result[Count].CodEnderecamento := Query.FieldByName('CODIGO_ENDERECAMENTO').AsString;

        Result[Count].Bloco := Query.FieldByName('BLOCO').AsString;
        Result[Count].Rua := Query.FieldByName('RUA').AsString;
        Result[Count].Platel := Query.FieldByName('PLATEL').AsString;
        Result[Count].Andar := Query.FieldByName('ANDAR').AsString;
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
      '  QUANTIDADE_ESPERADA, QUANTIDADE_CONFERIDA, UNIDADE, FATOR_CONVERSAO, ' +
      '  CODENDERECO, CODIGO_ETIQUETA, STATUS, CODIGO_ENDERECAMENTO ' +
      ') VALUES (' +
      '  :CODIGO_CONFERENCIA, :NOME, :ITEM, :CODIGO_PRODUTO, :CODIGO_BARRA, ' +
      '  :QUANTIDADE_ESPERADA, 0, :UNIDADE, :FATOR_CONVERSAO, ' +
      '  :CODENDERECO, :CODIGO_ETIQUETA, ''PENDENTE'', :CODIGO_ENDERECAMENTO ' +
      ')');
    try
      Query.ParamByName('CODIGO_CONFERENCIA').AsLargeInt := ACodigoConferencia;
      Query.ParamByName('NOME').AsString := AItem.Nome;
      Query.ParamByName('ITEM').AsInteger := AItem.Item;
      Query.ParamByName('CODIGO_PRODUTO').AsLargeInt := AItem.CodigoProduto;
      Query.ParamByName('CODIGO_BARRA').AsString := AItem.CodigoBarra;
      Query.ParamByName('QUANTIDADE_ESPERADA').AsFloat := AItem.QuantidadeEsperada;
      Query.ParamByName('UNIDADE').AsString := AItem.Unidade;
      Query.ParamByName('FATOR_CONVERSAO').AsFloat := AItem.FatorConversao;

      if AItem.CodEnderecamento <> '' then
        Query.ParamByName('CODIGO_ENDERECAMENTO').AsString := AItem.CodEnderecamento
      else
      begin
        Query.ParamByName('CODIGO_ENDERECAMENTO').AsString := '';
        Query.ParamByName('CODIGO_ENDERECAMENTO').Clear;
      end;

      if AItem.CodigoEndereco > 0 then
        Query.ParamByName('CODENDERECO').AsLargeInt := AItem.CodigoEndereco
      else
      begin
        Query.ParamByName('CODENDERECO').AsLargeInt := 0;
        Query.ParamByName('CODENDERECO').Clear;
      end;
      if Trim(AItem.Etiqueta) <> '' then
        Query.ParamByName('CODIGO_ETIQUETA').AsString := Trim(AItem.Etiqueta)
      else
      begin
        Query.ParamByName('CODIGO_ETIQUETA').AsString := '';
        Query.ParamByName('CODIGO_ETIQUETA').Clear;
      end;
      Query.ExecSQL;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

function TConferenciaRepository.AtualizarItemConferenciaFinalizacao(
  ACodigoConferencia, ACodigoItem: Int64; AQuantidadeConferida: Double;
  const AStatus, ACorrelationId: string; ABanco: TConexaoBanco): Boolean;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  // Atualiza a quantidade conferida e o status de um item especifico da conferencia
  Result := False;
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;

    Query := Banco.CriarQuery(
      'UPDATE CONFERENCIA_NF_ITENS ' +
      'SET QUANTIDADE_CONFERIDA = :QTD_CONFERIDA, STATUS = :STATUS ' +
      'WHERE CODIGO = :CODIGO_ITEM AND CODIGO_CONFERENCIA = :CODIGO_CONF');
    try
      Query.ParamByName('QTD_CONFERIDA').AsFloat := AQuantidadeConferida;
      Query.ParamByName('STATUS').AsString := Trim(AStatus);
      Query.ParamByName('CODIGO_ITEM').AsLargeInt := ACodigoItem;
      Query.ParamByName('CODIGO_CONF').AsLargeInt := ACodigoConferencia;
      Query.ExecSQL;
      Result := Query.RowsAffected > 0;
    finally
      Query.Free;
    end;
  finally
    if ABanco = nil then
      Banco.Free;
  end;
end;

procedure TConferenciaRepository.FinalizarCabecalhoConferencia(AIdConferencia,
  AIdUsuario: Int64; const AStatus, ACorrelationId: string;
  ABanco: TConexaoBanco);
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  // Grava o status final
  if ABanco <> nil then
    Banco := ABanco
  else
    Banco := TConexaoBanco.Create(ACorrelationId);
  try
    if ABanco = nil then
      Banco.Conectar;

    Query := Banco.CriarQuery(
      'UPDATE CONFERENCIA_NF ' +
      'SET STATUS = :STATUS, USUARIO_TERMINO = :USUARIO, DATA_TERMINO = SYSUTCDATETIME() ' +
      'WHERE CODIGO = :ID');
    try
      Query.ParamByName('STATUS').AsString := Trim(AStatus);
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

function TConferenciaRepository.ValidarChaveERP(const AChave: string;
  out ACodLoja: Integer; ACorrelationId: string): Boolean;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := False;
  ACodLoja := 0;

   Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;

    Query := Banco.CriarQuery(
      'SELECT TOP 1 CODLOJA FROM CONFERENCIA_NF_CONFIGURACOES ' +
      'WHERE CHAVE_INTEGRACAO = :CHAVE');
    try
      Query.ParamByName('CHAVE').AsString := Trim(AChave);
      Query.Open;

      if not Query.IsEmpty then
      begin
        ACodLoja := Query.FieldByName('CODLOJA').AsInteger;
        Result := ACodLoja > 0;
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

end.
