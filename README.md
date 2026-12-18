# NortesysConferenciaApi

Estrutura inicial (infraestrutura) da API REST para o projeto **Nortesys Gestao de Estoque Mobile**, desenvolvida em **Lazarus / Free Pascal + Horse + ZeosLib 8.0.0 + SQL Server**.

> **Escopo desta etapa:** somente a base tecnica (inicializacao do Horse, middlewares, logs, conexao ZeosLib, OpenAPI/Swagger, rota `/api/v1/health`, rota didatica `/api/v1/teste-fluxo` e servico Windows). Nenhuma regra de negocio foi implementada.

## Dependencias

- **Lazarus / Free Pascal 3.2.2** (`C:\lazarus\fpc\3.2.2\bin\i386-win32\fpc.exe`)
- **Horse** (`libs/horse`) — https://github.com/HashLoad/horse
- **horse-cors** (`libs/horse-cors`) — https://github.com/HashLoad/horse-cors
- **ZeosLib 8.0.0-stable** (`libs/zeoslib`) — https://github.com/marsupilami79/zeoslib
- **Swagger UI 5.18.2** (`Documentation/swagger-ui/`) — arquivos locais do `swagger-ui-dist@5.18.2`, servidos pela propria API (sem CDN; funciona offline). Versao, origem e SHA-256 em [Documentation/swagger-ui/README.md](Documentation/swagger-ui/README.md)
- **DaemonApp (`fcl-extra`)** — nativo do Free Pascal para servico Windows

## Configuracao no Lazarus

1. Abra [NortesysConferenciaApi.lpi](NortesysConferenciaApi.lpi) (console/desenvolvimento) ou [NortesysConferenciaService.lpi](NortesysConferenciaService.lpi) (servico Windows).
2. Os caminhos de busca (`Controllers`, `Services`, `Repositories`, `Models`, `DTOs`, `Middleware`, `Infrastructure`, `Utils`, `libs\horse\src`, `libs\horse-cors\src` e `libs\zeoslib\src\*`) ja estao configurados nos arquivos `.lpi`.

## Como compilar

Execute o script na raiz do projeto:

```bat
compilar.bat
```

Ele gera dois executaveis em `bin\`:
- `bin\NortesysConferenciaApi.exe` (modo console para desenvolvimento)
- `bin\NortesysConferenciaService.exe` (servico Windows via `DaemonApp`)

## Como configurar o SQL Server

1. Copie `Config\Config.ini.example` para `bin\Config.ini`.
2. Preencha `[BANCO]` com `HOST`, `PORTA`, `DATABASE`, `USUARIO`, `SENHA` e `PROTOCOLO`.
   - No ZeosLib 8.0.0 no Windows, `PROTOCOLO=mssql` nao e mais suportado (`ntwdblib.dll` descontinuada). Utilize `ado`, `odbc_w` ou `FreeTDS_MsSQL>=2005` (com a DLL do FreeTDS em `bin\`).

### Localizacao do Config.ini

O arquivo e procurado **sempre a partir da pasta do executavel** (`ParamStr(0)`), nunca do diretorio de trabalho atual (o servico Windows roda com diretorio de trabalho `C:\Windows\System32`):

1. `<pasta do executavel>\Config.ini` (padrao: `bin\Config.ini`);
2. `<pasta do executavel>\..\Config\Config.ini` (apoio ao desenvolvimento).

Secoes lidas: `[API]`, `[BANCO]`, `[LOG]`, `[JWT]`. Arquivo ausente, secao ausente, porta invalida ou erro de leitura sao registrados como `ERRO` no log ao iniciar, e a API usa valores padrao. Na inicializacao o log registra o arquivo carregado e um resumo da configuracao (senha e segredo JWT aparecem apenas como `(preenchido)`/`(vazio)`). `[LOG] DIRETORIO` relativo e resolvido a partir da pasta do executavel. Nunca versione um `Config.ini` com credenciais reais.

## Como executar e testar

1. Rode `bin\NortesysConferenciaApi.exe`.
2. **Healthcheck:** `GET http://localhost:9000/api/v1/health`
   ```json
   {
     "status": "ok",
     "mensagem": "API funcionando"
   }
   ```
3. **Rota didatica de fluxo completo:** `GET http://localhost:9000/api/v1/teste-fluxo`
   - Executa `ErrorMiddleware` -> `AuthMiddleware` -> `PermissaoMiddleware` -> `uTesteFluxoController` -> `uTesteFluxoService` -> `uTesteFluxoRepository` (`TConexaoBanco` + `SELECT 1`) -> `uLogger` (`bin\Logs\api_YYYYMMDD.log`).
4. **Swagger UI:** abra `http://localhost:9000/swagger` no navegador.
5. **OpenAPI JSON:** `http://localhost:9000/api-docs/openapi.json`.
6. **Encerramento:** pressione `Ctrl+C` no console. O servidor para de aceitar conexoes, aguarda as requisicoes em andamento (ate 5 s) e registra `Encerrando...`/`encerrada.` no log.
7. **Teste do tratamento global de erros (somente desenvolvimento):** `GET http://localhost:9000/api/v1/teste-erro` provoca uma excecao controlada e deve retornar HTTP 500 com JSON padronizado (`sucesso`, `codigo=ERRO_INTERNO`, `mensagem`, `correlationId`) sem detalhes internos; o detalhe fica apenas no log. A rota so e registrada quando existe `Config.ini` com `AMBIENTE=DESENVOLVIMENTO`; em qualquer outro ambiente (ou sem `Config.ini`) responde 404.

## Servico Windows (`NortesysConferenciaService.exe`)

Execute o Prompt de Comando como **Administrador**:

```bat
REM Instalar o servico
bin\NortesysConferenciaService.exe --install

REM Iniciar e parar
sc start NortesysConferenciaService
sc stop NortesysConferenciaService

REM Remover o servico
bin\NortesysConferenciaService.exe --uninstall
```

> Certifique-se de que `bin\Config.ini` e a pasta `Documentation\` estejam acessiveis ao executavel em `bin\`.

## Gerenciador da API (futuro)

Um aplicativo desktop Lazarus separado podera ser criado futuramente para editar o `Config.ini` (banco e porta), consultar os logs em `Logs\`, e iniciar/parar o servico `NortesysConferenciaService`, sem acoplar interface grafica ao backend.
