program NortesysConferenciaManager;

{$MODE DELPHI}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces,
  Forms,
  uFrmManager,
  uServicoControle;

begin
  RequireDerivedFormResource := True;
  Application.Title := 'Nortesys Conferencia API - Gerenciador';
  Application.Scaled := True;
  Application.Initialize;
  Application.CreateForm(TFrmManager, FrmManager);
  Application.Run;
end.
