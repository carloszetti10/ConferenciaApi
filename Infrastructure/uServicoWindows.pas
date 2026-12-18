unit uServicoWindows;

{$MODE DELPHI}{$H+}

interface

uses
  Classes, SysUtils, DaemonApp,
  uJsonUtils, uConfig, uDatabase, uLogger, uServidor;

type
  TThreadServidorHorse = class(TThread)
  protected
    procedure Execute; override;
  end;

  TNortesysConferenciaDaemon = class(TCustomDaemon)
  private
    FThreadServidor: TThreadServidorHorse;
  public
    function Start: Boolean; override;
    function Stop: Boolean; override;
    function Pause: Boolean; override;
    function Continue: Boolean; override;
    function Execute: Boolean; override;
    function ShutDown: Boolean; override;
    function Install: Boolean; override;
    function UnInstall: Boolean; override;
  end;

  TNortesysConferenciaMapper = class(TCustomDaemonMapper)
  public
    constructor Create(AOwner: TComponent); override;
  end;

implementation

{ TThreadServidorHorse }

procedure TThreadServidorHorse.Execute;
begin
  try
    ConfigurarServidor;
    // Bloqueia ate PararServidor (chamado por Stop/ShutDown) encerrar o Listen.
    IniciarServidor;
    TLogger.Info('Thread do servidor Horse (servico Windows) finalizada.');
  except
    on E: Exception do
      TLogger.Erro('Erro na thread do servidor Horse (servico Windows): ' + E.ClassName + ' - ' + E.Message);
  end;
end;

{ TNortesysConferenciaDaemon }

function TNortesysConferenciaDaemon.Start: Boolean;
begin
  CarregarConfiguracoes;
  TLogger.Info('Servico Windows NortesysConferenciaService iniciando...');
  FThreadServidor := TThreadServidorHorse.Create(False);
  Result := True;
end;

function TNortesysConferenciaDaemon.Stop: Boolean;
begin
  TLogger.Info('Servico Windows NortesysConferenciaService recebendo comando Stop/ShutDown...');
  // PararServidor e idempotente (Stop seguido de ShutDown nao encerra duas vezes)
  // e aguarda o dreno das requisicoes em andamento antes de retornar.
  PararServidor;
  if Assigned(FThreadServidor) then
  begin
    FThreadServidor.WaitFor;
    FreeAndNil(FThreadServidor);
    TLogger.Info('Servico Windows NortesysConferenciaService parado.');
  end;
  Result := True;
end;

function TNortesysConferenciaDaemon.Pause: Boolean;
begin
  Result := False;
end;

function TNortesysConferenciaDaemon.Continue: Boolean;
begin
  Result := False;
end;

function TNortesysConferenciaDaemon.Execute: Boolean;
begin
  // Deve retornar False para que o DaemonApp entre no loop CheckControlMessage
  // e continue recebendo os comandos Stop/ShutDown do Windows (evita erro 1061).
  Result := False;
end;

function TNortesysConferenciaDaemon.ShutDown: Boolean;
begin
  Result := Stop;
end;

function TNortesysConferenciaDaemon.Install: Boolean;
begin
  CarregarConfiguracoes;
  TLogger.Info('Servico Windows NortesysConferenciaService instalado.');
  Result := inherited Install;
end;

function TNortesysConferenciaDaemon.UnInstall: Boolean;
begin
  CarregarConfiguracoes;
  TLogger.Info('Servico Windows NortesysConferenciaService removido.');
  Result := inherited UnInstall;
end;

{ TNortesysConferenciaMapper }

constructor TNortesysConferenciaMapper.Create(AOwner: TComponent);
var
  D: TDaemonDef;
begin
  inherited Create(AOwner);
  D := DaemonDefs.Add as TDaemonDef;
  D.DisplayName := 'Nortesys Conferencia API';
  D.Name := 'NortesysConferenciaService';
  D.DaemonClassName := 'TNortesysConferenciaDaemon';
  D.WinBindings.ServiceType := stWin32;
  D.WinBindings.StartType := stAuto;
  D.WinBindings.ErrorSeverity := esIgnore;
end;

initialization
  RegisterDaemonClass(TNortesysConferenciaDaemon);
  RegisterDaemonMapper(TNortesysConferenciaMapper);

end.
