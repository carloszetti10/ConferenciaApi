program NortesysConferenciaApi;

{$MODE DELPHI}{$H+}
{$CODEPAGE UTF8}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  {$IFDEF MSWINDOWS}
  Windows,
  {$ENDIF}
  SysUtils, Classes, uJsonUtils, uConfig, uDatabase, uLogger, uServidor,
  uconferenciaItemModel, uItemConferenciaController, uEnderecoController, uEnderecoModel,
  uEnderecoRepository, uEnderecoService;

{$IFDEF MSWINDOWS}

//netsh advfirewall firewall add rule name="NortesysConferenciaApi 9000" dir=in action=allow protocol=TCPlocalport=9000
(*
  O Windows executa este tratador em uma thread propria criada pelo sistema.
  - CTRL_C / CTRL_BREAK: solicita o encerramento ordenado (PararServidor) e retorna True,
    impedindo que o processo seja finalizado abruptamente. THorse.Listen retorna na thread
    principal, que conclui a finalizacao normal do programa (finalization das units).
  - CTRL_CLOSE / LOGOFF / SHUTDOWN: o Windows finaliza o processo assim que o tratador
    retorna, por isso o encerramento completo (com log) e feito aqui antes de retornar.
  PararServidor e idempotente: chamadas repetidas (ex.: Ctrl+C pressionado duas vezes)
  apenas aguardam a conclusao da primeira.
*)
function TratadorCtrlC(ACtrlType: DWORD): BOOL; stdcall;
begin
  case ACtrlType of
    CTRL_C_EVENT,
    CTRL_BREAK_EVENT,
    CTRL_CLOSE_EVENT,
    CTRL_LOGOFF_EVENT,
    CTRL_SHUTDOWN_EVENT:
      begin
        if not EncerramentoSolicitado then
          TLogger.Info('Sinal de console recebido (tipo ' + IntToStr(ACtrlType) + '); iniciando encerramento ordenado.');
        PararServidor;
        Result := True;
      end;
  else
    Result := False;
  end;
end;
{$ENDIF}

begin
  try
    CarregarConfiguracoes;
    ConfigurarServidor;
    {$IFDEF MSWINDOWS}
    SetConsoleCtrlHandler(@TratadorCtrlC, True);
    {$ENDIF}
    try
      Writeln('Nortesys Conferencia API rodando na porta ', ConfigApi.Porta);
      Writeln('Swagger UI: http://localhost:', ConfigApi.Porta, '/swagger');
      Writeln('Healthcheck: http://localhost:', ConfigApi.Porta, '/api/v1/health');
      Writeln('Pressione Ctrl+C para encerrar.');
      IniciarServidor;
    finally
      // Se o encerramento foi iniciado pelo Ctrl+C, apenas aguarda sua conclusao;
      // caso contrario (ex.: falha no Listen), executa o encerramento aqui.
      PararServidor;
      {$IFDEF MSWINDOWS}
      SetConsoleCtrlHandler(@TratadorCtrlC, False);
      {$ENDIF}
    end;
    Writeln('Nortesys Conferencia API encerrada.');
  except
    on E: Exception do
    begin
      TLogger.Erro('Falha fatal na inicializacao: ' + E.ClassName + ' - ' + E.Message);
      Writeln(ErrOutput, 'Erro fatal: ', E.Message);
      // ExitCode em vez de Halt: permite que a finalizacao normal das units seja executada
      ExitCode := 1;
    end;
  end;
end.
