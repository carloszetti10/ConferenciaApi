unit uLogger;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, SyncObjs, uConfig;

type
  TLogger = class
  private
    class var FSecaoCritica: TCriticalSection;
    class procedure Gravar(const ANivel, AMensagem, ACorrelationId: string);
  public
    class constructor Create;
    class destructor Destroy;
    class procedure Info(const AMensagem: string; const ACorrelationId: string = '');
    class procedure Debug(const AMensagem: string; const ACorrelationId: string = '');
    class procedure Aviso(const AMensagem: string; const ACorrelationId: string = '');
    class procedure Erro(const AMensagem: string; const ACorrelationId: string = '');
  end;

implementation

class constructor TLogger.Create;
begin
  FSecaoCritica := TCriticalSection.Create;
end;

class destructor TLogger.Destroy;
begin
  FreeAndNil(FSecaoCritica);
end;

class procedure TLogger.Gravar(const ANivel, AMensagem, ACorrelationId: string);
var
  Pasta, Arquivo, Linha, Corr: string;
  F: TextFile;
begin
  if not ConfigApi.LogAtivo then
    Exit;

  if (ANivel = 'DEBUG') and (ConfigApi.LogNivel <> 'DEBUG') then
    Exit;

  Pasta := ConfigApi.LogDiretorio;
  if Pasta = '' then
    Pasta := ExtractFilePath(ParamStr(0)) + 'Logs';

  if ACorrelationId <> '' then
    Corr := ' [cid=' + ACorrelationId + ']'
  else
    Corr := '';

  Linha := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) +
           ' [' + Format('%-5s', [ANivel]) + ']' + Corr + ' ' + AMensagem;

  if FSecaoCritica = nil then
    Exit;

  FSecaoCritica.Enter;
  try
    try
      if not DirectoryExists(Pasta) then
        ForceDirectories(Pasta);

      Arquivo := IncludeTrailingPathDelimiter(Pasta) +
                 'api_' + FormatDateTime('yyyymmdd', Date) + '.log';

      AssignFile(F, Arquivo);
      if FileExists(Arquivo) then
        Append(F)
      else
        Rewrite(F);
      try
        Writeln(F, Linha);
      finally
        CloseFile(F);
      end;
    except
      // Nao interrompe a API caso o disco esteja inacessivel para log
    end;
  finally
    FSecaoCritica.Leave;
  end;
end;

class procedure TLogger.Info(const AMensagem, ACorrelationId: string);
begin
  Gravar('INFO', AMensagem, ACorrelationId);
end;

class procedure TLogger.Debug(const AMensagem, ACorrelationId: string);
begin
  Gravar('DEBUG', AMensagem, ACorrelationId);
end;

class procedure TLogger.Aviso(const AMensagem, ACorrelationId: string);
begin
  Gravar('AVISO', AMensagem, ACorrelationId);
end;

class procedure TLogger.Erro(const AMensagem, ACorrelationId: string);
begin
  Gravar('ERRO', AMensagem, ACorrelationId);
end;

end.
