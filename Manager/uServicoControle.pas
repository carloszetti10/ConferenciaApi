unit uServicoControle;

{$MODE DELPHI}{$H+}

interface

uses
  Windows, SysUtils, ShellApi, JwaWinSvc;

type
  TEstadoServico = (
    esNaoInstalado,
    esParado,
    esIniciando,
    esParando,
    esRodando,
    esDesconhecido
  );

function ConsultarEstadoServico(const ANomeServico: string): TEstadoServico;
function DescricaoEstadoServico(AEstado: TEstadoServico): string;
function ExecutarComandoElevado(const AArquivo, AParametros, ADiretorio: string;
  out AErro: string): Boolean;

implementation

function ConsultarEstadoServico(const ANomeServico: string): TEstadoServico;
var
  SCM, Svc: SC_HANDLE;
  Status: TServiceStatus;
begin
  Result := esDesconhecido;
  SCM := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if SCM = 0 then
    Exit;
  try
    Svc := OpenService(SCM, PChar(ANomeServico), SERVICE_QUERY_STATUS);
    if Svc = 0 then
    begin
      if GetLastError = ERROR_SERVICE_DOES_NOT_EXIST then
        Result := esNaoInstalado;
      Exit;
    end;
    try
      FillChar(Status, SizeOf(Status), 0);
      if QueryServiceStatus(Svc, Status) then
      begin
        case Status.dwCurrentState of
          SERVICE_STOPPED:          Result := esParado;
          SERVICE_START_PENDING:    Result := esIniciando;
          SERVICE_STOP_PENDING:     Result := esParando;
          SERVICE_RUNNING:          Result := esRodando;
        else
          Result := esDesconhecido;
        end;
      end;
    finally
      CloseServiceHandle(Svc);
    end;
  finally
    CloseServiceHandle(SCM);
  end;
end;

function DescricaoEstadoServico(AEstado: TEstadoServico): string;
begin
  case AEstado of
    esNaoInstalado: Result := 'Nao instalado';
    esParado:       Result := 'Parado';
    esIniciando:    Result := 'Iniciando...';
    esParando:      Result := 'Parando...';
    esRodando:      Result := 'Rodando';
  else
    Result := 'Desconhecido';
  end;
end;

function ExecutarComandoElevado(const AArquivo, AParametros, ADiretorio: string;
  out AErro: string): Boolean;
var
  Info: TShellExecuteInfoA;
  ExitCode: DWORD;
begin
  AErro := '';
  FillChar(Info, SizeOf(Info), 0);
  Info.cbSize := SizeOf(Info);
  Info.fMask := SEE_MASK_NOCLOSEPROCESS or SEE_MASK_FLAG_NO_UI;
  Info.lpVerb := 'runas';
  Info.lpFile := PAnsiChar(AnsiString(AArquivo));
  Info.lpParameters := PAnsiChar(AnsiString(AParametros));
  if ADiretorio <> '' then
    Info.lpDirectory := PAnsiChar(AnsiString(ADiretorio));
  Info.nShow := SW_HIDE;

  Result := ShellExecuteExA(@Info);
  if not Result then
  begin
    AErro := SysErrorMessage(GetLastError);
    Exit;
  end;

  if Info.hProcess <> 0 then
  begin
    try
      WaitForSingleObject(Info.hProcess, 30000);
      ExitCode := 0;
      if GetExitCodeProcess(Info.hProcess, ExitCode) and (ExitCode <> 0) then
      begin
        AErro := 'Comando retornou codigo ' + IntToStr(ExitCode);
        Result := False;
      end;
    finally
      CloseHandle(Info.hProcess);
    end;
  end;
end;

end.
