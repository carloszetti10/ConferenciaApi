unit uFrmManager;

{$MODE DELPHI}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  ComCtrls, Menus, IniFiles, Registry, LCLIntf, Clipbrd, uServicoControle,
  unt_nortesys_theme, unt_nortesys_types, unt_nortesys_panel,
  unt_nortesys_card, unt_nortesys_button, unt_nortesys_badge,
  unt_nortesys_edit, unt_nortesys_password, unt_nortesys_combobox,
  unt_nortesys_searchedit;

const
  NOME_SERVICO = 'NortesysConferenciaService';
  EXE_SERVICO  = 'NortesysConferenciaService.exe';

type
  TFrmManager = class(TForm)
    pnlTopo: TNortesysPanel;
    btnInstalar: TNortesysButton;
    btnDesinstalar: TNortesysButton;
    btnIniciar: TNortesysButton;
    btnParar: TNortesysButton;
    btnReiniciar: TNortesysButton;
    pnlSepTopo: TPanel;
    btnSwagger: TNortesysButton;
    badgeStatusServico: TNortesysBadge;

    pgPrincipal: TPageControl;
    tsConfig: TTabSheet;
    sbConfig: TScrollBox;
    gbApi: TNortesysCard;
    lblApiPorta: TLabel;
    edtApiPorta: TNortesysEdit;
    lblApiAmbiente: TLabel;
    cbApiAmbiente: TNortesysComboBox;
    gbLog: TNortesysCard;
    chkLogAtivo: TCheckBox;
    lblLogNivel: TLabel;
    cbLogNivel: TNortesysComboBox;
    lblLogDiretorio: TLabel;
    edtLogDiretorio: TNortesysEdit;
    btnSelecionarLogDir: TNortesysButton;
    gbBanco: TNortesysCard;
    lblBancoHost: TLabel;
    edtBancoHost: TNortesysEdit;
    lblBancoPorta: TLabel;
    edtBancoPorta: TNortesysEdit;
    lblBancoDatabase: TLabel;
    edtBancoDatabase: TNortesysEdit;
    lblBancoProtocolo: TLabel;
    cbBancoProtocolo: TNortesysComboBox;
    lblBancoUsuario: TLabel;
    edtBancoUsuario: TNortesysEdit;
    lblBancoSenha: TLabel;
    edtBancoSenha: TNortesysPassword;
    gbJwt: TNortesysCard;
    lblJwtSegredo: TLabel;
    edtJwtSegredo: TNortesysEdit;
    btnCopiarJwt: TNortesysButton;
    pnlArquivoIni: TNortesysPanel;
    lblArquivoIni: TLabel;
    pnlConfigBotoes: TNortesysPanel;
    btnRecarregarIni: TNortesysButton;
    btnSalvarIni: TNortesysButton;
    btnSalvarEReiniciar: TNortesysButton;

    tsLogs: TTabSheet;
    pnlLogsTopo: TNortesysPanel;
    edtFiltroLog: TNortesysSearchEdit;
    lblNivelFiltro: TLabel;
    cbFiltroNivelLog: TNortesysComboBox;
    btnPausarStream: TNortesysButton;
    btnLimparLogTela: TNortesysButton;
    btnCopiarLogs: TNortesysButton;
    btnAbrirPastaLogs: TNortesysButton;
    pnlLogContainer: TNortesysPanel;
    memLogs: TMemo;
    pnlLogsRodape: TNortesysPanel;
    lblArquivoLog: TLabel;
    chkAutoScroll: TCheckBox;
    btnAtualizarLog: TNortesysButton;

    dlgPasta: TSelectDirectoryDialog;
    TrayIcon: TTrayIcon;
    pmTray: TPopupMenu;
    miAbrir: TMenuItem;
    miSep1: TMenuItem;
    miIniciar: TMenuItem;
    miParar: TMenuItem;
    miReiniciar: TMenuItem;
    miSep2: TMenuItem;
    miSair: TMenuItem;
    tmrStatus: TTimer;
    tmrLogs: TTimer;

    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure TrayIconDblClick(Sender: TObject);
    procedure miAbrirClick(Sender: TObject);
    procedure miIniciarClick(Sender: TObject);
    procedure miPararClick(Sender: TObject);
    procedure miReiniciarClick(Sender: TObject);
    procedure miSairClick(Sender: TObject);
    procedure btnInstalarClick(Sender: TObject);
    procedure btnDesinstalarClick(Sender: TObject);
    procedure btnIniciarClick(Sender: TObject);
    procedure btnPararClick(Sender: TObject);
    procedure btnReiniciarClick(Sender: TObject);
    procedure btnSwaggerClick(Sender: TObject);
    procedure btnSelecionarLogDirClick(Sender: TObject);
    procedure btnCopiarJwtClick(Sender: TObject);
    procedure btnRecarregarIniClick(Sender: TObject);
    procedure btnSalvarIniClick(Sender: TObject);
    procedure btnSalvarEReiniciarClick(Sender: TObject);
    procedure btnPausarStreamClick(Sender: TObject);
    procedure btnAtualizarLogClick(Sender: TObject);
    procedure btnLimparLogTelaClick(Sender: TObject);
    procedure btnCopiarLogsClick(Sender: TObject);
    procedure btnAbrirPastaLogsClick(Sender: TObject);
    procedure FiltroLogChanged(Sender: TObject);
    procedure edtFiltroLogSearch(Sender: TObject; const AText: string);
    procedure tmrStatusTimer(Sender: TObject);
    procedure tmrLogsTimer(Sender: TObject);
  private
    FDiretorioBase: string;
    FCaminhoIni: string;
    FUltimoArquivoLog: string;
    FUltimaPosicaoLog: Int64;
    FEncerrandoApp: Boolean;
    FAvisoTrayExibido: Boolean;
    FLogAoVivo: Boolean;
    FLogLinhas: TStringList;
    procedure CarregarIni;
    function SalvarIni: Boolean;
    procedure AtualizarStatusServico;
    function ResolverDiretorioLogs: string;
    function ObterArquivoLogHoje: string;
    procedure LerNovosLogs(ARecarregarTudo: Boolean = False);
    procedure AplicarFiltroLogs;
    procedure ExecutarAcaoServico(const AComando, AParametros, ADescricao: string);
    procedure ReiniciarServico;
    function DriverOdbc17Instalado: Boolean;
    function GarantirDriverOdbcSeNecessario: Boolean;
  public
  end;

var
  FrmManager: TFrmManager;

implementation

{$R *.lfm}

procedure TFrmManager.FormCreate(Sender: TObject);
begin
  BorderStyle := bsSingle;
  BorderIcons := [biSystemMenu, biMinimize];

  FLogLinhas := TStringList.Create;
  FLogAoVivo := True;

  FDiretorioBase := IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(ParamStr(0))));
  FCaminhoIni := FDiretorioBase + 'Config.ini';
  if (not FileExists(FCaminhoIni)) and
     FileExists(ExpandFileName(FDiretorioBase + '..' + PathDelim + 'Config' + PathDelim + 'Config.ini')) then
    FCaminhoIni := ExpandFileName(FDiretorioBase + '..' + PathDelim + 'Config' + PathDelim + 'Config.ini');

  lblArquivoIni.Caption := 'Arquivo: ' + FCaminhoIni;
  FUltimoArquivoLog := '';
  FUltimaPosicaoLog := 0;
  FEncerrandoApp := False;
  FAvisoTrayExibido := False;

  TrayIcon.Icon := Application.Icon;
  TrayIcon.Hint := 'Nortesys Conferencia API - Gerenciador';
  TrayIcon.Visible := True;

  CarregarIni;
  AtualizarStatusServico;
  LerNovosLogs(True);
end;

procedure TFrmManager.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FLogLinhas);
end;

procedure TFrmManager.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if not FEncerrandoApp then
  begin
    CanClose := False;
    Hide;
    if not FAvisoTrayExibido then
    begin
      FAvisoTrayExibido := True;
      TrayIcon.BalloonTitle := 'Nortesys Conferencia API';
      TrayIcon.BalloonHint := 'O gerenciador continua rodando em segundo plano. Clique duas vezes no icone para reabrir.';
      TrayIcon.ShowBalloonHint;
    end;
  end
  else
    CanClose := True;
end;

procedure TFrmManager.TrayIconDblClick(Sender: TObject);
begin
  miAbrirClick(Sender);
end;

procedure TFrmManager.miAbrirClick(Sender: TObject);
begin
  Show;
  WindowState := wsNormal;
  BringToFront;
end;

procedure TFrmManager.miIniciarClick(Sender: TObject);
begin
  btnIniciarClick(Sender);
end;

procedure TFrmManager.miPararClick(Sender: TObject);
begin
  btnPararClick(Sender);
end;

procedure TFrmManager.miReiniciarClick(Sender: TObject);
begin
  btnReiniciarClick(Sender);
end;

procedure TFrmManager.miSairClick(Sender: TObject);
begin
  FEncerrandoApp := True;
  TrayIcon.Visible := False;
  Close;
end;

procedure TFrmManager.CarregarIni;
var
  Ini: TMemIniFile;
  CaminhoLeitura: string;
begin
  CaminhoLeitura := FCaminhoIni;
  if (not FileExists(CaminhoLeitura)) and
     FileExists(ExpandFileName(FDiretorioBase + '..' + PathDelim + 'Config' + PathDelim + 'Config.ini.example')) then
    CaminhoLeitura := ExpandFileName(FDiretorioBase + '..' + PathDelim + 'Config' + PathDelim + 'Config.ini.example');

  Ini := TMemIniFile.Create(CaminhoLeitura);
  try
    edtApiPorta.Text := IntToStr(Ini.ReadInteger('API', 'PORTA', 9000));
    cbApiAmbiente.Text := Ini.ReadString('API', 'AMBIENTE', 'DESENVOLVIMENTO');

    edtBancoHost.Text := Ini.ReadString('BANCO', 'HOST', 'localhost');
    edtBancoPorta.Text := IntToStr(Ini.ReadInteger('BANCO', 'PORTA', 1433));
    edtBancoDatabase.Text := Ini.ReadString('BANCO', 'DATABASE', 'NORTESYS');
    edtBancoUsuario.Text := Ini.ReadString('BANCO', 'USUARIO', '');
    edtBancoSenha.Text := Ini.ReadString('BANCO', 'SENHA', '');
    cbBancoProtocolo.Text := Ini.ReadString('BANCO', 'PROTOCOLO', 'odbc_w');

    chkLogAtivo.Checked := Ini.ReadInteger('LOG', 'ATIVO', 1) <> 0;
    edtLogDiretorio.Text := Ini.ReadString('LOG', 'DIRETORIO', 'Logs');
    cbLogNivel.Text := Ini.ReadString('LOG', 'NIVEL', 'DEBUG');

    edtJwtSegredo.Text := Ini.ReadString('JWT', 'SEGREDO', '');
  finally
    Ini.Free;
  end;
end;

function TFrmManager.SalvarIni: Boolean;
var
  Ini: TMemIniFile;
  PortaApi, PortaBanco: Integer;
begin
  Result := False;
  if not TryStrToInt(Trim(edtApiPorta.Text), PortaApi) or (PortaApi < 1) or (PortaApi > 65535) then
  begin
    MessageDlg('Porta da API invalida (1..65535).', mtWarning, [mbOK], 0);
    edtApiPorta.SetFocus;
    Exit;
  end;

  if not TryStrToInt(Trim(edtBancoPorta.Text), PortaBanco) or (PortaBanco < 1) or (PortaBanco > 65535) then
  begin
    MessageDlg('Porta do banco invalida (1..65535).', mtWarning, [mbOK], 0);
    edtBancoPorta.SetFocus;
    Exit;
  end;

  GarantirDriverOdbcSeNecessario;

  ForceDirectories(ExtractFilePath(FCaminhoIni));
  Ini := TMemIniFile.Create(FCaminhoIni);
  try
    Ini.WriteInteger('API', 'PORTA', PortaApi);
    Ini.WriteString('API', 'AMBIENTE', Trim(cbApiAmbiente.Text));

    Ini.WriteString('BANCO', 'HOST', Trim(edtBancoHost.Text));
    Ini.WriteInteger('BANCO', 'PORTA', PortaBanco);
    Ini.WriteString('BANCO', 'DATABASE', Trim(edtBancoDatabase.Text));
    Ini.WriteString('BANCO', 'USUARIO', Trim(edtBancoUsuario.Text));
    Ini.WriteString('BANCO', 'SENHA', edtBancoSenha.Text);
    Ini.WriteString('BANCO', 'PROTOCOLO', Trim(cbBancoProtocolo.Text));

    if chkLogAtivo.Checked then
      Ini.WriteInteger('LOG', 'ATIVO', 1)
    else
      Ini.WriteInteger('LOG', 'ATIVO', 0);
    Ini.WriteString('LOG', 'DIRETORIO', Trim(edtLogDiretorio.Text));
    Ini.WriteString('LOG', 'NIVEL', Trim(cbLogNivel.Text));

    Ini.WriteString('JWT', 'SEGREDO', edtJwtSegredo.Text);
    Ini.UpdateFile;
    Result := True;
  finally
    Ini.Free;
  end;
end;

procedure TFrmManager.AtualizarStatusServico;
var
  Estado: TEstadoServico;
begin
  Estado := ConsultarEstadoServico(NOME_SERVICO);
  badgeStatusServico.Caption := 'Servico Windows: ' + DescricaoEstadoServico(Estado);

  case Estado of
    esRodando:
      begin
        badgeStatusServico.BackgroundColor := NORTESYS_VERDE_CLARO;
        badgeStatusServico.TextColor := NORTESYS_SUCESSO;
        badgeStatusServico.BorderColor := TColor($00B7DFC8);
      end;
    esParado:
      begin
        badgeStatusServico.BackgroundColor := TColor($00ECECFF);
        badgeStatusServico.TextColor := NORTESYS_ERRO;
        badgeStatusServico.BorderColor := TColor($00C8C8F5);
      end;
    esIniciando,
    esParando:
      begin
        badgeStatusServico.BackgroundColor := TColor($00DCF5FF);
        badgeStatusServico.TextColor := TColor($00006699);
        badgeStatusServico.BorderColor := TColor($0099D6F5);
      end;
  else
    badgeStatusServico.BackgroundColor := TColor($00EFEFEF);
    badgeStatusServico.TextColor := NORTESYS_TEXTO_SECUNDARIO;
    badgeStatusServico.BorderColor := NORTESYS_BORDA;
  end;

  btnInstalar.Enabled := Estado = esNaoInstalado;
  btnDesinstalar.Enabled := Estado = esParado;
  btnIniciar.Enabled := Estado = esParado;
  btnParar.Enabled := Estado = esRodando;
  btnReiniciar.Enabled := Estado = esRodando;

  miIniciar.Enabled := btnIniciar.Enabled;
  miParar.Enabled := btnParar.Enabled;
  miReiniciar.Enabled := btnReiniciar.Enabled;
end;

procedure TFrmManager.ExecutarAcaoServico(const AComando, AParametros, ADescricao: string);
var
  Erro: string;
begin
  Screen.Cursor := crHourGlass;
  try
    if not ExecutarComandoElevado(AComando, AParametros, FDiretorioBase, Erro) then
      MessageDlg('Falha ao ' + ADescricao + ': ' + Erro, mtError, [mbOK], 0);
  finally
    Screen.Cursor := crDefault;
    AtualizarStatusServico;
  end;
end;

procedure TFrmManager.ReiniciarServico;
var
  Erro: string;
  Tentativas: Integer;
begin
  Screen.Cursor := crHourGlass;
  try
    if ConsultarEstadoServico(NOME_SERVICO) = esRodando then
    begin
      if not ExecutarComandoElevado('sc.exe', 'stop ' + NOME_SERVICO, FDiretorioBase, Erro) then
      begin
        MessageDlg('Falha ao parar servico: ' + Erro, mtError, [mbOK], 0);
        Exit;
      end;
      Tentativas := 0;
      while (ConsultarEstadoServico(NOME_SERVICO) <> esParado) and (Tentativas < 20) do
      begin
        Sleep(300);
        Application.ProcessMessages;
        Inc(Tentativas);
      end;
    end;

    if not ExecutarComandoElevado('sc.exe', 'start ' + NOME_SERVICO, FDiretorioBase, Erro) then
      MessageDlg('Falha ao iniciar servico: ' + Erro, mtError, [mbOK], 0);
  finally
    Screen.Cursor := crDefault;
    AtualizarStatusServico;
  end;
end;

procedure TFrmManager.btnInstalarClick(Sender: TObject);
var
  CaminhoExe: string;
begin
  CaminhoExe := FDiretorioBase + EXE_SERVICO;
  if not FileExists(CaminhoExe) then
  begin
    MessageDlg('Executavel do servico nao encontrado em: ' + CaminhoExe, mtError, [mbOK], 0);
    Exit;
  end;
  GarantirDriverOdbcSeNecessario;
  ExecutarAcaoServico(CaminhoExe, '--install', 'instalar o servico');
end;

procedure TFrmManager.btnDesinstalarClick(Sender: TObject);
var
  CaminhoExe: string;
begin
  CaminhoExe := FDiretorioBase + EXE_SERVICO;
  if not FileExists(CaminhoExe) then
  begin
    MessageDlg('Executavel do servico nao encontrado em: ' + CaminhoExe, mtError, [mbOK], 0);
    Exit;
  end;
  ExecutarAcaoServico(CaminhoExe, '--uninstall', 'desinstalar o servico');
end;

procedure TFrmManager.btnIniciarClick(Sender: TObject);
begin
  GarantirDriverOdbcSeNecessario;
  ExecutarAcaoServico('sc.exe', 'start ' + NOME_SERVICO, 'iniciar o servico');
end;

function TFrmManager.DriverOdbc17Instalado: Boolean;
var
  Reg: TRegistry;
begin
  Result := False;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    if Reg.KeyExists('SOFTWARE\ODBC\ODBCINST.INI\ODBC Driver 17 for SQL Server') or
       Reg.KeyExists('SOFTWARE\WOW6432Node\ODBC\ODBCINST.INI\ODBC Driver 17 for SQL Server') then
      Result := True;
  finally
    Reg.Free;
  end;
end;

function TFrmManager.GarantirDriverOdbcSeNecessario: Boolean;
var
  CaminhoMsi, Erro: string;
begin
  Result := True;
  if not SameText(Trim(cbBancoProtocolo.Text), 'odbc_w') then
    Exit;

  if DriverOdbc17Instalado then
    Exit;

  CaminhoMsi := FDiretorioBase + 'drivers' + PathDelim + 'msodbcsql_x86.msi';
  if not FileExists(CaminhoMsi) then
  begin
    MessageDlg('O driver "ODBC Driver 17 for SQL Server" (32-bit) nao esta instalado e o instalador nao foi encontrado em:' +
      LineEnding + CaminhoMsi, mtWarning, [mbOK], 0);
    Result := False;
    Exit;
  end;

  if MessageDlg('O driver "ODBC Driver 17 for SQL Server" (32-bit) nao foi encontrado nesta maquina.' + LineEnding +
    'Deseja instalar agora automaticamente?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
  begin
    Result := False;
    Exit;
  end;

  Screen.Cursor := crHourGlass;
  try
    if not ExecutarComandoElevado('msiexec.exe',
      '/i "' + CaminhoMsi + '" IACCEPTMSODBCSQLLICENSETERMS=YES /qn /norestart',
      FDiretorioBase, Erro) then
    begin
      MessageDlg('Falha ao instalar o ODBC Driver 17: ' + Erro, mtError, [mbOK], 0);
      Result := False;
      Exit;
    end;
  finally
    Screen.Cursor := crDefault;
  end;

  Result := DriverOdbc17Instalado;
  if Result then
    MessageDlg('ODBC Driver 17 for SQL Server (32-bit) instalado com sucesso.', mtInformation, [mbOK], 0)
  else
    MessageDlg('A instalacao do ODBC Driver 17 foi executada, mas o driver ainda nao foi detectado no registro.', mtWarning, [mbOK], 0);
end;

procedure TFrmManager.btnPararClick(Sender: TObject);
begin
  ExecutarAcaoServico('sc.exe', 'stop ' + NOME_SERVICO, 'parar o servico');
end;

procedure TFrmManager.btnReiniciarClick(Sender: TObject);
begin
  ReiniciarServico;
end;

procedure TFrmManager.btnSwaggerClick(Sender: TObject);
var
  Porta: Integer;
begin
  if not TryStrToInt(Trim(edtApiPorta.Text), Porta) then
    Porta := 9000;
  OpenURL('http://localhost:' + IntToStr(Porta) + '/swagger');
end;

procedure TFrmManager.btnSelecionarLogDirClick(Sender: TObject);
begin
  dlgPasta.InitialDir := ResolverDiretorioLogs;
  if dlgPasta.Execute then
    edtLogDiretorio.Text := dlgPasta.FileName;
end;

procedure TFrmManager.btnCopiarJwtClick(Sender: TObject);
begin
  if edtJwtSegredo.Text <> '' then
    Clipboard.AsText := edtJwtSegredo.Text;
end;

procedure TFrmManager.btnRecarregarIniClick(Sender: TObject);
begin
  CarregarIni;
  LerNovosLogs(True);
end;

procedure TFrmManager.btnSalvarIniClick(Sender: TObject);
begin
  if SalvarIni then
    MessageDlg('Configuracoes salvas em ' + FCaminhoIni, mtInformation, [mbOK], 0);
end;

procedure TFrmManager.btnSalvarEReiniciarClick(Sender: TObject);
begin
  if SalvarIni then
  begin
    if ConsultarEstadoServico(NOME_SERVICO) in [esRodando, esParado] then
      ReiniciarServico
    else
      MessageDlg('Configuracoes salvas. Instale o servico para inicia-lo.', mtInformation, [mbOK], 0);
  end;
end;

function TFrmManager.ResolverDiretorioLogs: string;
var
  Dir: string;
begin
  Dir := Trim(edtLogDiretorio.Text);
  if Dir = '' then
    Dir := 'Logs';
  if ExtractFileDrive(Dir) = '' then
    Result := ExpandFileName(FDiretorioBase + Dir)
  else
    Result := ExpandFileName(Dir);
end;

function TFrmManager.ObterArquivoLogHoje: string;
begin
  Result := IncludeTrailingPathDelimiter(ResolverDiretorioLogs) +
    'api_' + FormatDateTime('yyyymmdd', Now) + '.log';
end;

procedure TFrmManager.AplicarFiltroLogs;
var
  I: Integer;
  Termo, Nivel, Linha, LinhaUpper: string;
  Filtrado: TStringList;
begin
  Termo := UpperCase(Trim(edtFiltroLog.Text));
  Nivel := UpperCase(Trim(cbFiltroNivelLog.Text));

  memLogs.Lines.BeginUpdate;
  try
    if (Termo = '') and ((Nivel = '') or (Nivel = 'TODOS')) then
    begin
      memLogs.Lines.Assign(FLogLinhas);
    end
    else
    begin
      Filtrado := TStringList.Create;
      try
        for I := 0 to FLogLinhas.Count - 1 do
        begin
          Linha := FLogLinhas[I];
          LinhaUpper := UpperCase(Linha);
          if ((Nivel = '') or (Nivel = 'TODOS') or (Pos(Nivel, LinhaUpper) > 0)) and
             ((Termo = '') or (Pos(Termo, LinhaUpper) > 0)) then
            Filtrado.Add(Linha);
        end;
        memLogs.Lines.Assign(Filtrado);
      finally
        Filtrado.Free;
      end;
    end;

    if chkAutoScroll.Checked then
    begin
      memLogs.SelStart := Length(memLogs.Text);
      memLogs.SelLength := 0;
    end;
  finally
    memLogs.Lines.EndUpdate;
  end;
end;

procedure TFrmManager.LerNovosLogs(ARecarregarTudo: Boolean);
var
  ArquivoLog: string;
  FS: TFileStream;
  Tamanho, QtdLer: Int64;
  Buffer: RawByteString;
  NovasLinhas: TStringList;
begin
  ArquivoLog := ObterArquivoLogHoje;
  if ArquivoLog <> FUltimoArquivoLog then
  begin
    FUltimoArquivoLog := ArquivoLog;
    FUltimaPosicaoLog := 0;
    lblArquivoLog.Caption := 'Diretorio de logs: ' + ArquivoLog;
    FLogLinhas.Clear;
    memLogs.Clear;
  end;

  if not FileExists(ArquivoLog) then
    Exit;

  try
    FS := TFileStream.Create(ArquivoLog, fmOpenRead or fmShareDenyNone);
    try
      Tamanho := FS.Size;
      if ARecarregarTudo or (Tamanho < FUltimaPosicaoLog) then
      begin
        FUltimaPosicaoLog := 0;
        FLogLinhas.Clear;
        memLogs.Clear;
      end;

      if Tamanho > FUltimaPosicaoLog then
      begin
        QtdLer := Tamanho - FUltimaPosicaoLog;
        FS.Position := FUltimaPosicaoLog;
        SetLength(Buffer, QtdLer);
        if QtdLer > 0 then
          FS.ReadBuffer(Buffer[1], QtdLer);
        FUltimaPosicaoLog := Tamanho;

        NovasLinhas := TStringList.Create;
        try
          NovasLinhas.Text := string(Buffer);
          FLogLinhas.AddStrings(NovasLinhas);
        finally
          NovasLinhas.Free;
        end;

        AplicarFiltroLogs;
      end;
    finally
      FS.Free;
    end;
  except
    // Ignora falha transitoria de leitura concorrente
  end;
end;

procedure TFrmManager.btnPausarStreamClick(Sender: TObject);
begin
  FLogAoVivo := not FLogAoVivo;
  if FLogAoVivo then
    btnPausarStream.Caption := 'Pausar stream'
  else
    btnPausarStream.Caption := 'Retomar stream';
end;

procedure TFrmManager.btnAtualizarLogClick(Sender: TObject);
begin
  LerNovosLogs(False);
end;

procedure TFrmManager.btnLimparLogTelaClick(Sender: TObject);
begin
  FLogLinhas.Clear;
  memLogs.Clear;
end;

procedure TFrmManager.btnCopiarLogsClick(Sender: TObject);
begin
  if memLogs.Text <> '' then
    Clipboard.AsText := memLogs.Text;
end;

procedure TFrmManager.btnAbrirPastaLogsClick(Sender: TObject);
var
  DirLogs: string;
begin
  DirLogs := ResolverDiretorioLogs;
  ForceDirectories(DirLogs);
  OpenDocument(DirLogs);
end;

procedure TFrmManager.FiltroLogChanged(Sender: TObject);
begin
  AplicarFiltroLogs;
end;

procedure TFrmManager.edtFiltroLogSearch(Sender: TObject; const AText: string);
begin
  AplicarFiltroLogs;
end;

procedure TFrmManager.tmrStatusTimer(Sender: TObject);
begin
  AtualizarStatusServico;
end;

procedure TFrmManager.tmrLogsTimer(Sender: TObject);
begin
  if FLogAoVivo and Visible and (pgPrincipal.ActivePage = tsLogs) then
    LerNovosLogs(False);
end;

end.
