unit uUsuarioRepository;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, ZDataset, uDatabase, uLogger, uUsuarioModel;

type
  { Repositorio de acesso as tabelas USUARIONEW, FUNCIONARIO e EMPRESA no SQL Server }

  { TUsuarioRepository }

  TUsuarioRepository = class
  public
    function BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel; virtual;
    function BuscarPorCodigo(ACodigoUsuario: Integer; const ACorrelationId: string): TUsuarioModel; virtual;
    function UsuarioPossuiAcessoLoja(ACodigoUsuario, ACodigoLoja: Integer;const ACorrelationId: string): Boolean; virtual;
    function BuscarDadosLoja(ACodigoLoja: Integer; const ACorrelationId: string;out ADadosLoja: TDadosLojaModel): Boolean; virtual;
    function BuscarTodasLojas(const ACorrelationId: string): TListaLojasModel;
  end;

implementation

function TUsuarioRepository.BuscarPorLogin(const ALogin, ACorrelationId: string): TUsuarioModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := nil;
  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    // Busca login na USUARIONEW e nome completo na FUNCIONARIO (via CODFUNC)
    Query := Banco.CriarQuery(
      'SELECT U.CODIGO, U.NOME, U.SENHA, U.ESUPERV, U.CODLOJA, ' +
      '       COALESCE(NULLIF(LTRIM(RTRIM(F.NOME)), ''''), U.NOME) AS NOME_COMPLETO ' +
      'FROM USUARIONEW U ' +
      'LEFT JOIN FUNCIONARIO F ON F.CODIGO = U.CODFUNC ' +
      'WHERE U.NOME = :NOME'
    );
    try
      Query.ParamByName('NOME').AsString := Trim(ALogin);
      Query.Open;

      if not Query.IsEmpty then
      begin
        Result := TUsuarioModel.Create;
        Result.Codigo := Query.FieldByName('CODIGO').AsInteger;
        Result.Login := Trim(Query.FieldByName('NOME').AsString);
        Result.Nome := Trim(Query.FieldByName('NOME_COMPLETO').AsString);
        Result.SenhaHash := Trim(Query.FieldByName('SENHA').AsString);
        Result.LojaPadrao := Query.FieldByName('CODLOJA').AsInteger;

        if SameText(Trim(Query.FieldByName('ESUPERV').AsString), 'S') then
          Result.Perfil := 'SUPERVISOR'
        else
          Result.Perfil := 'ESTOQUISTA';
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TUsuarioRepository.BuscarPorCodigo(ACodigoUsuario: Integer;
  const ACorrelationId: string): TUsuarioModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := nil;
  if ACodigoUsuario <= 0 then
    Exit;

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT U.CODIGO, U.NOME, U.SENHA, U.ESUPERV, U.CODLOJA, ' +
      '       COALESCE(NULLIF(LTRIM(RTRIM(F.NOME)), ''''), U.NOME) AS NOME_COMPLETO ' +
      'FROM USUARIONEW U ' +
      'LEFT JOIN FUNCIONARIO F ON F.CODIGO = U.CODFUNC ' +
      'WHERE U.CODIGO = :CODIGO'
    );
    try
      Query.ParamByName('CODIGO').AsInteger := ACodigoUsuario;
      Query.Open;

      if not Query.IsEmpty then
      begin
        Result := TUsuarioModel.Create;
        Result.Codigo := Query.FieldByName('CODIGO').AsInteger;
        Result.Login := Trim(Query.FieldByName('NOME').AsString);
        Result.Nome := Trim(Query.FieldByName('NOME_COMPLETO').AsString);
        Result.SenhaHash := Trim(Query.FieldByName('SENHA').AsString);
        Result.LojaPadrao := Query.FieldByName('CODLOJA').AsInteger;

        if SameText(Trim(Query.FieldByName('ESUPERV').AsString), 'S') then
          Result.Perfil := 'SUPERVISOR'
        else
          Result.Perfil := 'ESTOQUISTA';
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TUsuarioRepository.UsuarioPossuiAcessoLoja(ACodigoUsuario, ACodigoLoja: Integer;
  const ACorrelationId: string): Boolean;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := False;
  if (ACodigoUsuario <= 0) or (ACodigoLoja <= 0) then
    Exit;

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT CODLOJA ' +
      'FROM USUARIONEW ' +
      'WHERE CODIGO = :CODIGO AND CODLOJA = :CODLOJA'
    );
    try
      Query.ParamByName('CODIGO').AsInteger := ACodigoUsuario;
      Query.ParamByName('CODLOJA').AsInteger := ACodigoLoja;
      Query.Open;
      Result := not Query.IsEmpty;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TUsuarioRepository.BuscarDadosLoja(ACodigoLoja: Integer; const ACorrelationId: string;
  out ADadosLoja: TDadosLojaModel): Boolean;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
begin
  Result := False;
  ADadosLoja := Default(TDadosLojaModel);
  if ACodigoLoja <= 0 then
    Exit;

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT E.CODIGO, E.NOME, CF.EXIGIR_CONFERENCIA_NF_ENTRADA, CF.FLUXO ' +
      'FROM EMPRESA E ' +
      'INNER JOIN CONFERENCIA_NF_CONFIGURACOES CF ON CF.CODLOJA = E.CODIGO WHERE E.CODIGO = :CODLOJA'
    );
    try
      Query.ParamByName('CODLOJA').AsInteger := ACodigoLoja;
      Query.Open;

      if not Query.IsEmpty then
      begin
        ADadosLoja.Codigo := Query.FieldByName('CODIGO').AsInteger;
        ADadosLoja.Nome := Trim(Query.FieldByName('NOME').AsString);
        ADadosLoja.ExigirConferenciaNfEntrada := Query.FieldByName('EXIGIR_CONFERENCIA_NF_ENTRADA').AsInteger = 1;
        ADadosLoja.Fluxo := Query.FieldByName('FLUXO').AsInteger;
        Result := True;
      end;
    finally
      Query.Free;
    end;
  finally
    Banco.Free;
  end;
end;

function TUsuarioRepository.BuscarTodasLojas(const ACorrelationId: string): TListaLojasModel;
var
  Banco: TConexaoBanco;
  Query: TZQuery;
  Loja: TDadosLojaModel;
  Count: Integer;
begin
  Result := nil;
  Count := 0;
  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    Banco.Conectar;
    Query := Banco.CriarQuery(
      'SELECT CF.CODLOJA, E.NOME, CF.EXIGIR_CONFERENCIA_NF_ENTRADA, CF.FLUXO ' +
      'FROM CONFERENCIA_NF_CONFIGURACOES CF ' +
      'INNER JOIN EMPRESA E ON E.CODIGO = CF.CODLOJA ' +
      'ORDER BY CF.CODLOJA'
    );
    try
      Query.Open;

      while not Query.EOF do
      begin
        Loja := Default(TDadosLojaModel);
        Loja.Codigo := Query.FieldByName('CODLOJA').AsInteger;
        Loja.Fluxo := Query.FieldByName('FLUXO').AsInteger;
        Loja.Nome := Trim(Query.FieldByName('NOME').AsString);
        Loja.ExigirConferenciaNfEntrada := Query.FieldByName('EXIGIR_CONFERENCIA_NF_ENTRADA').AsInteger = 1;

        SetLength(Result, Count + 1);
        Result[Count] := Loja;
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


end.
