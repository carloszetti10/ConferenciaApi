unit uDatabase;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, SyncObjs, ZConnection, ZDataset, ZDbcIntfs, uConfig, uDatabaseConfig, uLogger;

type
  TConexaoBanco = class;
  TAcaoTransacional = procedure(ABanco: TConexaoBanco);

  (*
    Encapsula uma conexao exclusiva por requisicao/operacao usando ZeosLib (TZConnection).
    Nao compartilha conexao global entre requisicoes concorrentes.
    TODO: Avaliar adicao de pool de conexoes quando houver carga concorrente em producao.
  *)
  TConexaoBanco = class
  private
    FConexao: TZConnection;
    FConfig: TDatabaseConfig;
    FCorrelationId: string;
    FUsarPool: Boolean;
  public
    constructor Create(const ACfg: TDatabaseConfig; const ACorrelationId: string = ''); overload;
    constructor Create(const ACorrelationId: string = ''); overload;
    destructor Destroy; override;

    procedure Conectar;
    procedure Desconectar;
    function Conectado: Boolean;
    function EmTransacao: Boolean;

    function CriarQuery(const ASql: string = ''): TZQuery;
    procedure IniciarTransacao;
    procedure ConfirmarTransacao;
    procedure DesfazerTransacao;
    procedure ExecutarEmTransacao(AAcao: TAcaoTransacional);

    class function TestarConexao(out AMensagemErro: string; const ACorrelationId: string = ''): Boolean;
    property Conexao: TZConnection read FConexao;
  end;

implementation

uses
  ZDbcDbLib, ZDbcAdo, ZDbcODBCCon;

function MontarDatabaseZeos(const ACfg: TDatabaseConfig): string;
var
  DataSource: string;
begin
  Result := Trim(ACfg.Database);
  if (Result = '') or (Pos('=', Result) > 0) then
    Exit;

  DataSource := Trim(ACfg.Host);
  if (ACfg.Porta > 0) and (Pos(',', DataSource) = 0) and (Pos('\', DataSource) = 0) then
    DataSource := DataSource + ',' + IntToStr(ACfg.Porta);

  if SameText(ACfg.Protocolo, 'ado') then
    Result := 'Provider=SQLOLEDB;Data Source=' + DataSource + ';Initial Catalog=' + Result + ';'
  else if SameText(ACfg.Protocolo, 'odbc_w') or SameText(ACfg.Protocolo, 'odbc_a') then
    Result := 'Driver={ODBC Driver 17 for SQL Server};Server=' + DataSource +
      ';Database=' + Result + ';TrustServerCertificate=yes;MARS_Connection=Yes;';
end;

const
  MAX_POOL_CONEXOES = 20;

var
  FPoolLock: TCriticalSection;
  FPoolConexoes: array of TZConnection;

function CriarNovaConexao(const ACfg: TDatabaseConfig): TZConnection;
begin
  Result := TZConnection.Create(nil);
  Result.LoginPrompt := False;
  Result.AutoCommit := True;
  Result.TransactIsolationLevel := tiReadCommitted;
  Result.Protocol := ACfg.Protocolo;
  Result.HostName := ACfg.Host;
  Result.Port := ACfg.Porta;
  Result.Database := MontarDatabaseZeos(ACfg);
  Result.User := ACfg.Usuario;
  Result.Password := ACfg.Senha;
end;

function ObterConexaoDoPool: TZConnection;
var
  Ultimo: Integer;
begin
  Result := nil;
  if FPoolLock = nil then
    Exit;
  FPoolLock.Enter;
  try
    Ultimo := High(FPoolConexoes);
    if Ultimo >= 0 then
    begin
      Result := FPoolConexoes[Ultimo];
      SetLength(FPoolConexoes, Ultimo);
    end;
  finally
    FPoolLock.Leave;
  end;
end;

function DevolverConexaoAoPool(AConexao: TZConnection): Boolean;
var
  Tam: Integer;
begin
  Result := False;
  if (FPoolLock = nil) or (AConexao = nil) then
    Exit;
  FPoolLock.Enter;
  try
    Tam := Length(FPoolConexoes);
    if Tam < MAX_POOL_CONEXOES then
    begin
      SetLength(FPoolConexoes, Tam + 1);
      FPoolConexoes[Tam] := AConexao;
      Result := True;
    end;
  finally
    FPoolLock.Leave;
  end;
end;

procedure LimparPoolConexoes;
var
  I: Integer;
begin
  if FPoolLock = nil then
    Exit;
  FPoolLock.Enter;
  try
    for I := 0 to High(FPoolConexoes) do
    begin
      try
        if Assigned(FPoolConexoes[I]) then
        begin
          if FPoolConexoes[I].Connected then
            FPoolConexoes[I].Disconnect;
          FPoolConexoes[I].Free;
        end;
      except
      end;
    end;
    SetLength(FPoolConexoes, 0);
  finally
    FPoolLock.Leave;
  end;
end;

constructor TConexaoBanco.Create(const ACfg: TDatabaseConfig; const ACorrelationId: string);
begin
  inherited Create;
  FConfig := ACfg;
  FCorrelationId := ACorrelationId;
  FUsarPool := False;
  FConexao := CriarNovaConexao(ACfg);
end;

constructor TConexaoBanco.Create(const ACorrelationId: string);
begin
  inherited Create;
  FConfig := ConfigApi.Banco;
  FCorrelationId := ACorrelationId;
  FUsarPool := True;
  FConexao := ObterConexaoDoPool;
  if FConexao = nil then
    FConexao := CriarNovaConexao(FConfig);
end;

destructor TConexaoBanco.Destroy;
begin
  // Garantia final: nenhuma transacao pode sobreviver ao objeto de conexao.
  if EmTransacao then
  begin
    TLogger.Aviso('Transacao ainda aberta no destrutor de TConexaoBanco; executando rollback automatico.', FCorrelationId);
    try
      DesfazerTransacao;
    except
      on E: Exception do
        TLogger.Erro('Falha ao executar rollback automatico no destrutor: ' + E.Message, FCorrelationId);
    end;
  end;

  if FUsarPool and Assigned(FConexao) and FConexao.Connected and (not FConexao.InTransaction) then
  begin
    if DevolverConexaoAoPool(FConexao) then
    begin
      FConexao := nil;
      inherited Destroy;
      Exit;
    end;
  end;

  try
    Desconectar;
  except
    on E: Exception do
      TLogger.Erro('Falha ao desconectar no destrutor de TConexaoBanco: ' + E.Message, FCorrelationId);
  end;
  FreeAndNil(FConexao);
  inherited Destroy;
end;

procedure TConexaoBanco.Conectar;
begin
  if FConfig.Database = '' then
    raise Exception.Create('Configuracao do banco incompleta (DATABASE nao informado no Config.ini).');

  try
    if not FConexao.Connected then
      FConexao.Connect;
  except
    on E: Exception do
    begin
      TLogger.Erro('Falha ao conectar no SQL Server (' + FConfig.Host + '/' + FConfig.Database + '): ' + E.Message, FCorrelationId);
      raise;
    end;
  end;
end;

procedure TConexaoBanco.Desconectar;
begin
  if Assigned(FConexao) and FConexao.Connected then
    FConexao.Disconnect;
end;

function TConexaoBanco.Conectado: Boolean;
begin
  Result := Assigned(FConexao) and FConexao.Connected;
end;

function TConexaoBanco.EmTransacao: Boolean;
begin
  Result := Assigned(FConexao) and FConexao.Connected and FConexao.InTransaction;
end;

function TConexaoBanco.CriarQuery(const ASql: string): TZQuery;
begin
  Result := TZQuery.Create(nil);
  Result.Connection := FConexao;
  if ASql <> '' then
    Result.SQL.Text := ASql;
end;

procedure TConexaoBanco.IniciarTransacao;
begin
  Conectar;
  if not FConexao.InTransaction then
    FConexao.StartTransaction;
end;

procedure TConexaoBanco.ConfirmarTransacao;
begin
  if Assigned(FConexao) and FConexao.Connected and FConexao.InTransaction then
    FConexao.Commit;
end;

procedure TConexaoBanco.DesfazerTransacao;
begin
  if Assigned(FConexao) and FConexao.Connected and FConexao.InTransaction then
    FConexao.Rollback;
end;

procedure TConexaoBanco.ExecutarEmTransacao(AAcao: TAcaoTransacional);
begin
  // Transacao local a esta conexao exclusiva (nunca global): inicia, executa,
  // confirma explicitamente em caso de sucesso e desfaz em caso de excecao.
  IniciarTransacao;
  try
    if Assigned(AAcao) then
      AAcao(Self);
    if not EmTransacao then
      raise Exception.Create('Transacao foi encerrada pela acao antes do commit explicito.');
    ConfirmarTransacao;
  except
    on E: Exception do
    begin
      TLogger.Erro('Excecao durante transacao; executando rollback: ' + E.Message, FCorrelationId);
      try
        DesfazerTransacao;
      except
        on ERollback: Exception do
          TLogger.Erro('Erro ao desfazer transacao apos excecao: ' + ERollback.Message, FCorrelationId);
      end;
      raise;
    end;
  end;
end;

class function TConexaoBanco.TestarConexao(out AMensagemErro: string; const ACorrelationId: string): Boolean;
var
  Banco: TConexaoBanco;
  Q: TZQuery;
begin
  Result := False;
  AMensagemErro := '';
  if ConfigApi.Banco.Database = '' then
  begin
    AMensagemErro := 'DATABASE nao configurado em Config.ini';
    Exit;
  end;

  Banco := TConexaoBanco.Create(ACorrelationId);
  try
    try
      Banco.Conectar;
      Q := Banco.CriarQuery('SELECT 1 AS OK');
      try
        Q.Open;
        Result := not Q.IsEmpty;
      finally
        Q.Free;
      end;
    except
      on E: Exception do
      begin
        AMensagemErro := E.Message;
        Result := False;
      end;
    end;
  finally
    Banco.Free;
  end;
end;

initialization
  FPoolLock := TCriticalSection.Create;
  SetLength(FPoolConexoes, 0);

finalization
  LimparPoolConexoes;
  FreeAndNil(FPoolLock);

end.
