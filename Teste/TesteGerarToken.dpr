program TesteGerarToken;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  uConferenciaApiClient in 'uConferenciaApiClient.pas';

var
  CaminhoIni: string;
  HostApi: string;
  NumeroNota: string;
  CodLojaStr: string;
  CodLoja: Integer;
  ChaveIntegracao: string;
  Resposta: string;

begin
  try
    Writeln('=== Teste Gerar Token de Conferencia ===');
    Writeln;

    // 1) Le o host da API do arquivo Config.ini na mesma pasta do executavel
    CaminhoIni := ExtractFilePath(ParamStr(0)) + 'Config.ini';
    HostApi := LerHostApiDoIni(CaminhoIni, 'http://localhost:9000');
    Writeln('Host carregado do INI: ', HostApi);
    Writeln;

    Write('Numero da Nota: ');
    Readln(NumeroNota);

    Write('Codigo da Loja [1]: ');
    Readln(CodLojaStr);
    if not TryStrToInt(Trim(CodLojaStr), CodLoja) then
      CodLoja := 1;

    // No ERP, esta chave vira da tabela CONFERENCIA_NF_CONFIGURACOES (CHAVE_INTEGRACAO)
    Write('Chave de Integracao (CHAVE_INTEGRACAO): ');
    Readln(ChaveIntegracao);

    Writeln;
    Writeln('Enviando requisicao para ', HostApi, '/api/v1/conferencias/gerarToken ...');
    Writeln;

    // Chama a funcao da unit uConferenciaApiClient
    Resposta := GerarTokenConferencia(
      HostApi,
      Trim(NumeroNota),
      CodLoja,
      Trim(ChaveIntegracao)
    );

    Writeln('Resposta da API:');
    Writeln(Resposta);
  except
    on E: Exception do
      Writeln('Erro inesperado: ', E.ClassName, ' - ', E.Message);
  end;

  Writeln;
  Write('Pressione ENTER para sair...');
  Readln;
end.
