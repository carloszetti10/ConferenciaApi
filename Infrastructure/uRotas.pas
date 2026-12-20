unit uRotas;

{$MODE DELPHI}{$H+}

interface

uses
  SysUtils, Classes, SyncObjs, Horse,
  uConfig, uLogger, uErrorMiddleware, uAuthMiddleware, uPermissaoMiddleware,
  uHealthController, uTesteFluxoController,
  uAuthController, uConferenciaController,
  uJsonUtils;

procedure RegistrarRotas;

implementation

type
  TItemCacheDoc = record
    Chave: string;
    Conteudo: string;
    Carregado: Boolean;
  end;

var
  FCacheLock: TCriticalSection;
  FCacheDocs: array of TItemCacheDoc;

function ObterArquivoDocumentacao(const ACaminhoRelativo: string): string;
var
  I: Integer;
  CaminhoBase, CaminhoCompleto: string;
  FS: TFileStream;
  Tamanho: Int64;
begin
  Result := '';
  if FCacheLock = nil then
    Exit;
  FCacheLock.Enter;
  try
    for I := 0 to High(FCacheDocs) do
    begin
      if FCacheDocs[I].Chave = ACaminhoRelativo then
      begin
        Result := FCacheDocs[I].Conteudo;
        Exit;
      end;
    end;

    CaminhoBase := ExtractFilePath(ParamStr(0));
    CaminhoCompleto := CaminhoBase + 'Documentation' + PathDelim + ACaminhoRelativo;
    if not FileExists(CaminhoCompleto) then
      CaminhoCompleto := ExpandFileName(CaminhoBase + '..' + PathDelim + 'Documentation' + PathDelim + ACaminhoRelativo);

    if not FileExists(CaminhoCompleto) then
      Exit;

    FS := TFileStream.Create(CaminhoCompleto, fmOpenRead or fmShareDenyNone);
    try
      Tamanho := FS.Size;
      if Tamanho > 0 then
      begin
        SetLength(Result, Tamanho);
        FS.ReadBuffer(Result[1], Tamanho);
      end;
    finally
      FS.Free;
    end;

    I := Length(FCacheDocs);
    SetLength(FCacheDocs, I + 1);
    FCacheDocs[I].Chave := ACaminhoRelativo;
    FCacheDocs[I].Conteudo := Result;
    FCacheDocs[I].Carregado := True;
  finally
    FCacheLock.Leave;
  end;
end;

procedure EnviarArquivoDocumentacao(Req: THorseRequest; Res: THorseResponse;
  const ACaminhoRelativo, AContentType: string);
var
  Conteudo: string;
begin
  Conteudo := ObterArquivoDocumentacao(ACaminhoRelativo);
  if Conteudo = '' then
  begin
    EnviarJson(Res, 404, CriarRespostaErro('DOCUMENTACAO_NAO_ENCONTRADA',
      'Arquivo de documentacao nao encontrado: ' + ACaminhoRelativo, ObterCorrelationId(Req)));
    Exit;
  end;
  Res.ContentType(AContentType);
  Res.Status(200).Send(Conteudo);
end;

procedure GetSwaggerUI(Req: THorseRequest; Res: THorseResponse);
begin
  EnviarArquivoDocumentacao(Req, Res, 'swagger-ui.html', 'text/html; charset=utf-8');
end;

procedure GetSwaggerCss(Req: THorseRequest; Res: THorseResponse);
begin
  EnviarArquivoDocumentacao(Req, Res, 'swagger-ui' + PathDelim + 'swagger-ui.css', 'text/css; charset=utf-8');
end;

procedure GetSwaggerBundleJs(Req: THorseRequest; Res: THorseResponse);
begin
  EnviarArquivoDocumentacao(Req, Res, 'swagger-ui' + PathDelim + 'swagger-ui-bundle.js', 'application/javascript; charset=utf-8');
end;

procedure GetOpenApiJson(Req: THorseRequest; Res: THorseResponse);
begin
  EnviarArquivoDocumentacao(Req, Res, 'openapi.json', 'application/json; charset=utf-8');
end;

procedure GetTesteErro(Req: THorseRequest; Res: THorseResponse);
begin
  // A mensagem abaixo vai apenas para o log; o cliente recebe a resposta generica do ErrorMiddleware.
  raise Exception.Create('Excecao controlada para teste do ErrorMiddleware (detalhe interno: DETALHE_INTERNO_NAO_DEVE_VAZAR).');
end;

procedure RotaNaoEncontrada(Req: THorseRequest; Res: THorseResponse);
begin
  EnviarJson(Res, 404, CriarRespostaErro('ROTA_NAO_ENCONTRADA', 'Rota nao encontrada.', ObterCorrelationId(Req)));
end;

procedure RegistrarRotas;
begin
  // Documentacao OpenAPI e Swagger UI offline
  THorse.Get('/swagger', GetSwaggerUI);
  THorse.Get('/swagger/swagger-ui.css', GetSwaggerCss);
  THorse.Get('/swagger/swagger-ui-bundle.js', GetSwaggerBundleJs);
  THorse.Get('/api-docs/openapi.json', GetOpenApiJson);

  // Healthcheck publico
  THorse.Get('/api/v1/health', GetHealth);

  // Rota didatica de fluxo completo (Middleware -> Controller -> Service -> Repository -> Banco -> Logs)
  // Exige permissao explicita para nenhuma rota protegida ficar sem controle de acesso
  THorse.Get('/api/v1/teste-fluxo', [AuthMiddleware, PermissaoConferenciaVisualizar], GetTesteFluxo);

  // Rota controlada para teste de excecao global (APENAS em desenvolvimento).
  // Exige Config.ini presente com AMBIENTE=DESENVOLVIMENTO: sem Config.ini (valores padrao)
  // ou com qualquer outro ambiente (ex.: PRODUCAO) a rota nao e registrada e responde 404.
  if ConfigApi.ConfigEncontrado and (ConfigApi.Ambiente = 'DESENVOLVIMENTO') then
  begin
    THorse.Get('/api/v1/teste-erro', GetTesteErro);
    TLogger.Aviso('Rota de diagnostico /api/v1/teste-erro HABILITADA (AMBIENTE=DESENVOLVIMENTO).');
  end;

  // Rotas de autenticacao (emissao, renovacao e revogacao de JWT)
  THorse.Post('/api/v1/auth/login', PostLogin);
  THorse.Post('/api/v1/auth/refresh', PostRefresh);
  THorse.Post('/api/v1/auth/logout', [AuthMiddleware], PostLogout);

  // Rotas  conferencias
  THorse.Post('/api/v1/conferencias/gerarToken', [AuthMiddleware], PostGerarTokenConferencia);
  THorse.Post('/api/v1/conferencias/iniciar', [AuthMiddleware, PermissaoConferenciaIniciar], PostIniciarConferencia);
  THorse.Post('/api/v1/conferencias/:id/validar-produto',[AuthMiddleware, PermissaoConferenciaGuardar], PostValidarProdutoConferencia);


  // Rotas protegidas (AuthMiddleware -> PermissaoMiddleware -> Controller)
 // THorse.Get('/api/v1/produtos/:codigoBarras', [AuthMiddleware, PermissaoConferenciaVisualizar], GetProdutoPorCodigoBarras);
 // THorse.Get('/api/v1/enderecos/:id', [AuthMiddleware, PermissaoConferenciaVisualizar], GetEndereco);
  //THorse.Get('/api/v1/notas-fiscais/pendentes', [AuthMiddleware, PermissaoConferenciaVisualizar], GetNotasPendentes);

  // Fallback 404
  THorse.All('/*', RotaNaoEncontrada);
end;

initialization
  FCacheLock := TCriticalSection.Create;
  SetLength(FCacheDocs, 0);

finalization
  SetLength(FCacheDocs, 0);
  FreeAndNil(FCacheLock);

end.
