program NortesysConferenciaService;

{$MODE DELPHI}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  DaemonApp,
  uServicoWindows;

begin
  Application.Title := 'Nortesys Conferencia API Service';
  Application.Initialize;
  Application.Run;
end.
