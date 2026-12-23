unit uConfig;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, IniFiles, uDatabaseConfig;

const
  NOME_ARQUIVO_CONFIG = 'Config.ini';

type
  TConfiguracaoApi = record
    DiretorioBase: string;    // pasta do executavel (independe do diretorio de trabalho atual)
    DiretorioConfig: string;  // pasta onde o Config.ini foi localizado (ou pasta do executavel)
    ArquivoConfig: string;
    ConfigEncontrado: Boolean;
    ErroConfig: string;       // mensagens de erro/aviso de configuracao (registradas no log ao iniciar)
    Porta: Integer;
    Ambiente: string;
    Banco: TDatabaseConfig;
    LogAtivo: Boolean;
    LogDiretorio: string;
    LogNivel: string;
    JwtSegredo: string;
    JwtExpiracaoSegundos: Integer;
    JwtRefreshExpiracaoSegundos: Integer;
  end;

var
  ConfigApi: TConfiguracaoApi;

(*
  Localizacao do Config.ini (sempre a partir da pasta do executavel, ParamStr(0),
  nunca do diretorio de trabalho atual - importante para o servico Windows,
  cujo diretorio de trabalho e C:\Windows\System32):
    1. ACaminhoIni, quando informado explicitamente;
    2. <pasta do executavel>\Config.ini            (padrao: bin\Config.ini)
    3. <pasta do executavel>\..\Config\Config.ini  (apoio ao desenvolvimento)
  Caminhos relativos em [LOG] DIRETORIO sao resolvidos a partir da pasta do executavel.
*)
procedure CarregarConfiguracoes(const ACaminhoIni: string = '');

implementation

const
  SECOES_OBRIGATORIAS: array[0..3] of string = ('API', 'BANCO', 'LOG', 'JWT');

procedure AdicionarErro(const AMensagem: string);
begin
  if ConfigApi.ErroConfig <> '' then
    ConfigApi.ErroConfig := ConfigApi.ErroConfig + ' | ';
  ConfigApi.ErroConfig := ConfigApi.ErroConfig + AMensagem;
end;

procedure CarregarConfiguracoes(const ACaminhoIni: string = '');
var
  Ini: TMemIniFile;
  Arquivo: string;
  PastaExe, PastaConfig: string;
  I: Integer;
begin
  PastaExe := IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(ParamStr(0))));
  ConfigApi.DiretorioBase := PastaExe;

  if ACaminhoIni <> '' then
  begin
    // Caminho relativo informado explicitamente e resolvido a partir da pasta do executavel
    if ExtractFileDrive(ACaminhoIni) = '' then
      Arquivo := ExpandFileName(PastaExe + ACaminhoIni)
    else
      Arquivo := ExpandFileName(ACaminhoIni);
  end
  else
  begin
    Arquivo := PastaExe + NOME_ARQUIVO_CONFIG;
    if not FileExists(Arquivo) then
    begin
      PastaConfig := ExpandFileName(PastaExe + '..' + PathDelim + 'Config' + PathDelim + NOME_ARQUIVO_CONFIG);
      if FileExists(PastaConfig) then
        Arquivo := PastaConfig;
    end;
  end;

  ConfigApi.ArquivoConfig := Arquivo;
  ConfigApi.ConfigEncontrado := FileExists(Arquivo);
  if ConfigApi.ConfigEncontrado then
    ConfigApi.DiretorioConfig := ExtractFilePath(Arquivo)
  else
    ConfigApi.DiretorioConfig := PastaExe;
  ConfigApi.ErroConfig := '';

  // Valores padrao seguros para desenvolvimento
  ConfigApi.Porta := 9000;
  ConfigApi.Ambiente := 'DESENVOLVIMENTO';
  ConfigApi.Banco.Host := 'localhost';
  ConfigApi.Banco.Porta := 1433;
  ConfigApi.Banco.Database := '';
  ConfigApi.Banco.Usuario := '';
  ConfigApi.Banco.Senha := '';
  ConfigApi.Banco.Protocolo := 'odbc_w';
  ConfigApi.LogAtivo := True;
  ConfigApi.LogDiretorio := PastaExe + 'Logs';
  ConfigApi.LogNivel := 'DEBUG';
  ConfigApi.JwtSegredo := '';
  ConfigApi.JwtExpiracaoSegundos := 3600;
  ConfigApi.JwtRefreshExpiracaoSegundos := 604800;

  if not ConfigApi.ConfigEncontrado then
  begin
    AdicionarErro('Arquivo ' + NOME_ARQUIVO_CONFIG + ' nao encontrado em "' + Arquivo +
      '". Usando valores padrao. Copie Config\Config.ini.example para "' + PastaExe + NOME_ARQUIVO_CONFIG + '".');
    Exit;
  end;

  try
    Ini := TMemIniFile.Create(Arquivo);
    try
      for I := Low(SECOES_OBRIGATORIAS) to High(SECOES_OBRIGATORIAS) do
        if not Ini.SectionExists(SECOES_OBRIGATORIAS[I]) then
          AdicionarErro('Secao [' + SECOES_OBRIGATORIAS[I] + '] ausente no ' + NOME_ARQUIVO_CONFIG + '; usando valores padrao.');

      ConfigApi.Porta := Ini.ReadInteger('API', 'PORTA', 9000);
      if (ConfigApi.Porta <= 0) or (ConfigApi.Porta > 65535) then
      begin
        AdicionarErro('[API] PORTA invalida no ' + NOME_ARQUIVO_CONFIG + '; usando padrao 9000.');
        ConfigApi.Porta := 9000;
      end;
      ConfigApi.Ambiente := UpperCase(Trim(Ini.ReadString('API', 'AMBIENTE', 'DESENVOLVIMENTO')));

      ConfigApi.Banco.Host := Trim(Ini.ReadString('BANCO', 'HOST', 'localhost'));
      ConfigApi.Banco.Porta := Ini.ReadInteger('BANCO', 'PORTA', 1433);
      ConfigApi.Banco.Database := Trim(Ini.ReadString('BANCO', 'DATABASE', ''));
      ConfigApi.Banco.Usuario := Trim(Ini.ReadString('BANCO', 'USUARIO', ''));
      ConfigApi.Banco.Senha := Ini.ReadString('BANCO', 'SENHA', '');
      ConfigApi.Banco.Protocolo := Trim(Ini.ReadString('BANCO', 'PROTOCOLO', 'odbc_w'));

      ConfigApi.LogAtivo := Ini.ReadInteger('LOG', 'ATIVO', 1) = 1;
      ConfigApi.LogDiretorio := Trim(Ini.ReadString('LOG', 'DIRETORIO', 'Logs'));
      if ConfigApi.LogDiretorio = '' then
        ConfigApi.LogDiretorio := PastaExe + 'Logs'
      else if ExtractFileDrive(ConfigApi.LogDiretorio) = '' then
        ConfigApi.LogDiretorio := ExpandFileName(PastaExe + ConfigApi.LogDiretorio);
      ConfigApi.LogNivel := UpperCase(Trim(Ini.ReadString('LOG', 'NIVEL', 'DEBUG')));

      ConfigApi.JwtSegredo := Ini.ReadString('JWT', 'SEGREDO', '');
      ConfigApi.JwtExpiracaoSegundos := Ini.ReadInteger('JWT', 'EXPIRACAO_SEGUNDOS', 3600);
      if ConfigApi.JwtExpiracaoSegundos <= 0 then
      begin
        AdicionarErro('[JWT] EXPIRACAO_SEGUNDOS invalida no ' + NOME_ARQUIVO_CONFIG + '; usando padrao 3600.');
        ConfigApi.JwtExpiracaoSegundos := 3600;
      end;
      ConfigApi.JwtRefreshExpiracaoSegundos := Ini.ReadInteger('JWT', 'REFRESH_EXPIRACAO_SEGUNDOS', 604800);
      if ConfigApi.JwtRefreshExpiracaoSegundos <= 0 then
      begin
        AdicionarErro('[JWT] REFRESH_EXPIRACAO_SEGUNDOS invalida no ' + NOME_ARQUIVO_CONFIG + '; usando padrao 604800.');
        ConfigApi.JwtRefreshExpiracaoSegundos := 604800;
      end;
    finally
      Ini.Free;
    end;
  except
    on E: Exception do
      AdicionarErro('Erro ao ler ' + NOME_ARQUIVO_CONFIG + ' ("' + Arquivo + '"): ' + E.Message);
  end;
end;

end.
