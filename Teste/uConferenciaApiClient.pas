unit uConferenciaApiClient;

interface

uses
  System.Classes,
  System.SysUtils,
  System.IniFiles,
  Data.DB,
  FireDAC.Comp.Client, // Se usar ADO ou Zeos, troque para Data.Win.ADODB ou ZConnection/ZDataset
  FireDAC.Stan.Param,
  IdHTTP;

{
  Le a URL/Host da API a partir de um arquivo INI.
  Exemplo de estrutura do INI:
    [API]
    HOST=http://192.168.0.100:9000
}
function LerHostApiDoIni(
  const CaminhoIni: string;
  const HostPadrao: string = 'http://localhost:9000'
): string;

{
  Busca a chave de integracao (CHAVE_INTEGRACAO) na tabela CONFERENCIA_NF_CONFIGURACOES
  para a loja informada.
}
function BuscarChaveIntegracaoBanco(
  Conexao: TFDConnection;
  const CodLoja: Integer
): string;

{
  Chama o endpoint POST /api/v1/conferencias/gerarToken da NortesysConferenciaApi
  recebendo o Host e a Chave ja resolvidos.
}
function GerarTokenConferencia(
  const BaseUrl: string;
  const NumeroNota: string;
  const CodLoja: Integer;
  const ChaveIntegracao: string
): string;

{
  Funcao completa:
    1) Le o Host do arquivo INI
    2) Busca a chave de integracao no banco (CONFERENCIA_NF_CONFIGURACOES)
    3) Chama o endpoint POST /api/v1/conferencias/gerarToken

  Exemplo de uso no ERP:
    Resposta := GerarTokenConferenciaAuto(
      DM.FDConnection1,
      ExtractFilePath(ParamStr(0)) + 'Config.ini',
      '123456',
      1
    );
}
function GerarTokenConferenciaAuto(
  Conexao: TFDConnection;
  const CaminhoIni: string;
  const NumeroNota: string;
  const CodLoja: Integer
): string;

implementation

function LerHostApiDoIni(
  const CaminhoIni: string;
  const HostPadrao: string
): string;
var
  Ini: TIniFile;
begin
  Result := HostPadrao;

  if not FileExists(CaminhoIni) then
    Exit;

  Ini := TIniFile.Create(CaminhoIni);
  try
    // Le [API] -> HOST (se estiver vazio, mantem o HostPadrao)
    Result := Trim(Ini.ReadString('API', 'HOST', HostPadrao));
    if Result = '' then
      Result := HostPadrao;
  finally
    Ini.Free;
  end;
end;

function BuscarChaveIntegracaoBanco(
  Conexao: TFDConnection;
  const CodLoja: Integer
): string;
var
  Qry: TFDQuery;
begin
  Result := '';

  if Conexao = nil then
    raise Exception.Create('Conexao com o banco de dados nao informada.');

  Qry := TFDQuery.Create(nil);
  try
    Qry.Connection := Conexao;
    Qry.SQL.Text :=
      'SELECT TOP 1 CHAVE_INTEGRACAO ' +
      'FROM CONFERENCIA_NF_CONFIGURACOES ' +
      'WHERE CODLOJA = :CODLOJA';
    Qry.ParamByName('CODLOJA').AsInteger := CodLoja;
    Qry.Open;

    if not Qry.IsEmpty then
      Result := Trim(Qry.FieldByName('CHAVE_INTEGRACAO').AsString);
  finally
    Qry.Free;
  end;
end;

function GerarTokenConferencia(
  const BaseUrl: string;
  const NumeroNota: string;
  const CodLoja: Integer;
  const ChaveIntegracao: string
): string;
var
  Http: TIdHTTP;
  Dados: TStringStream;
  JsonEnvio: string;
  UrlCompleta: string;
begin
  Result := '';
  Http := TIdHTTP.Create(nil);
  Dados := nil;

  try
    // Timeouts para evitar que a aplicacao trave se o servidor nao responder
    Http.ConnectTimeout := 5000;
    Http.ReadTimeout := 10000;

    // Cabecalhos esperados pela API
    Http.Request.ContentType := 'application/json; charset=utf-8';
    Http.Request.Accept := 'application/json';
    Http.Request.CustomHeaders.Values['X-Integracao-Key'] := ChaveIntegracao;

    // Corpo JSON esperado por PostGerarTokenConferencia
    JsonEnvio :=
      '{' +
        '"numeroNota":"' + NumeroNota + '",' +
        '"codLoja":' + IntToStr(CodLoja) +
      '}';

    // Envia em UTF-8
    Dados := TStringStream.Create(JsonEnvio, TEncoding.UTF8);

    // Garante que nao haja barra duplicada antes da rota
    UrlCompleta := Trim(BaseUrl);
    while (UrlCompleta <> '') and (UrlCompleta[Length(UrlCompleta)] = '/') do
      Delete(UrlCompleta, Length(UrlCompleta), 1);

    // Rota exata definida em Infrastructure/uRotas.pas
    UrlCompleta := UrlCompleta + '/api/v1/conferencias/gerarToken';

    try
      // Executa o POST e retorna o JSON da API
      Result := Http.Post(UrlCompleta, Dados);
    except
      // Erros HTTP retornados pela API (400, 401, 409, 500, etc.)
      on E: EIdHTTPProtocolException do
        Result := Format('ERRO HTTP %d: %s', [E.ErrorCode, E.ErrorMessage]);

      // Erros de conexao/rede (servidor offline, timeout, etc.)
      on E: Exception do
        Result := 'ERRO: ' + E.Message;
    end;
  finally
    Dados.Free;
    Http.Free;
  end;
end;

function GerarTokenConferenciaAuto(
  Conexao: TFDConnection;
  const CaminhoIni: string;
  const NumeroNota: string;
  const CodLoja: Integer
): string;
var
  HostApi: string;
  ChaveIntegracao: string;
begin
  // 1) Le o Host do INI
  HostApi := LerHostApiDoIni(CaminhoIni);

  // 2) Busca a chave no banco (tabela CONFERENCIA_NF_CONFIGURACOES)
  ChaveIntegracao := BuscarChaveIntegracaoBanco(Conexao, CodLoja);
  if ChaveIntegracao = '' then
  begin
    Result := 'ERRO: Chave de integracao nao encontrada para a loja ' + IntToStr(CodLoja) + '.';
    Exit;
  end;

  // 3) Faz a chamada HTTP na API
  Result := GerarTokenConferencia(HostApi, NumeroNota, CodLoja, ChaveIntegracao);
end;

end.
