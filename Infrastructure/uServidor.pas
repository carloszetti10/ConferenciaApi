unit uServidor;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, SyncObjs, Horse, Horse.CORS,
  uConfig, uLogger, uErrorMiddleware, uRotas;

procedure ConfigurarServidor;
procedure IniciarServidor;
procedure PararServidor;
function EncerramentoSolicitado: Boolean;

implementation

const
  // Tempo maximo que uma segunda chamada de PararServidor aguarda a primeira terminar
  TIMEOUT_AGUARDAR_ENCERRAMENTO_MS = 15000;

var
  // 0 = em execucao; 1 = encerramento ja solicitado (garante execucao unica)
  FEncerrando: LongInt = 0;
  // Sinalizado quando a primeira chamada de PararServidor terminou todo o encerramento
  FEncerramentoConcluido: TEvent = nil;

procedure ConfigurarServidor;
begin
  THorse.Use(CORS);
  THorse.Use(ErrorMiddleware);
  RegistrarRotas;
end;

function EncerramentoSolicitado: Boolean;
begin
  Result := InterlockedCompareExchange(FEncerrando, 0, 0) <> 0;
end;

procedure RegistrarResumoConfiguracao;
begin
  // Nunca registrar senha do banco nem segredo JWT; apenas se estao preenchidos.
  TLogger.Info(Format('Config [API] PORTA=%d AMBIENTE=%s', [ConfigApi.Porta, ConfigApi.Ambiente]));
  TLogger.Info(Format('Config [BANCO] HOST=%s PORTA=%d DATABASE=%s PROTOCOLO=%s USUARIO=%s SENHA=%s',
    [ConfigApi.Banco.Host, ConfigApi.Banco.Porta, ConfigApi.Banco.Database, ConfigApi.Banco.Protocolo,
     BoolToStr(ConfigApi.Banco.Usuario <> '', '(preenchido)', '(vazio)'),
     BoolToStr(ConfigApi.Banco.Senha <> '', '(preenchida)', '(vazia)')]));
  TLogger.Info(Format('Config [LOG] ATIVO=%s DIRETORIO=%s NIVEL=%s',
    [BoolToStr(ConfigApi.LogAtivo, '1', '0'), ConfigApi.LogDiretorio, ConfigApi.LogNivel]));
  TLogger.Info('Config [JWT] SEGREDO=' + BoolToStr(ConfigApi.JwtSegredo <> '', '(preenchido)', '(vazio)'));
end;

procedure IniciarServidor;
begin
  TLogger.Info('Diretorio de configuracao: ' + ConfigApi.DiretorioConfig);
  if ConfigApi.ConfigEncontrado then
    TLogger.Info('Configuracao carregada de: ' + ConfigApi.ArquivoConfig);
  if ConfigApi.ErroConfig <> '' then
    TLogger.Erro('Configuracao: ' + ConfigApi.ErroConfig);
  RegistrarResumoConfiguracao;

  if EncerramentoSolicitado then
  begin
    TLogger.Aviso('Encerramento solicitado antes do inicio do servidor Horse; Listen nao sera executado.');
    Exit;
  end;

  TLogger.Info('Nortesys Conferencia API inicializada na porta ' + IntToStr(ConfigApi.Porta) +
               ' (Ambiente: ' + ConfigApi.Ambiente + ')');
  // Bloqueia ate THorse.StopListen ser chamado (PararServidor) e o dreno terminar.
  THorse.Listen(ConfigApi.Porta);
end;

procedure PararServidor;
begin
  // Somente a primeira chamada executa o encerramento; as demais aguardam sua conclusao.
  if InterlockedExchange(FEncerrando, 1) <> 0 then
  begin
    if Assigned(FEncerramentoConcluido) then
      FEncerramentoConcluido.WaitFor(TIMEOUT_AGUARDAR_ENCERRAMENTO_MS);
    Exit;
  end;

  try
    try
      TLogger.Info('Encerrando Nortesys Conferencia API...');
      // StopListen e seguro mesmo que Listen ainda nao tenha iniciado o loop de accept:
      // o Horse marca a parada e o Listen retorna sem atender requisicoes.
      // Aguarda o termino das requisicoes em andamento (ate 5 s, padrao do Horse).
      THorse.StopListen;
      TLogger.Info('Nortesys Conferencia API encerrada.');
    except
      on E: Exception do
        TLogger.Erro('Falha ao encerrar o servidor Horse: ' + E.Message);
    end;
  finally
    if Assigned(FEncerramentoConcluido) then
      FEncerramentoConcluido.SetEvent;
  end;
end;

initialization
  FEncerramentoConcluido := TEvent.Create(nil, True, False, '');

finalization
  FreeAndNil(FEncerramentoConcluido);

end.
