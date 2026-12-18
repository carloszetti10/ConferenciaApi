# Guia de Desenvolvimento — Fluxo da API e Por Onde Começar

Este documento explica como uma requisição percorre a API e qual a ordem recomendada para implementar a lógica de negócio do projeto **Nortesys Conferência API**.

---

## 1. Qual projeto abrir e como trabalhar no dia a dia

- **Para programar e debugar:** abra [`NortesysConferenciaApi.lpi`](../NortesysConferenciaApi.lpi) no Lazarus.
  - Ele roda em **modo console**, permitindo usar `F9`, colocar *breakpoints* e encerrar com `Ctrl+C`.
- **Para gerar todos os executáveis (Console + Serviço Windows + Gerenciador):** execute [`compilar.bat`](../compilar.bat) na raiz do projeto.
  - Tudo o que você programar nas pastas da API vale automaticamente tanto para o modo console quanto para o serviço Windows (`NortesysConferenciaService.exe`).

---

## 2. Fluxo de uma Requisição na API

Toda requisição HTTP que chega passa pela cadeia abaixo antes de devolver a resposta ao aplicativo mobile:

```mermaid
flowchart LR
    A["App / Swagger"] --> B["CORS + ErrorMiddleware"]
    B --> C["uRotas.pas"]
    C --> D["AuthMiddleware"]
    D --> E["PermissaoMiddleware"]
    E --> F["Controller"]
    F --> G["Service"]
    G --> H["Repository (TConexaoBanco)"]
    H --> I[("SQL Server")]
```

### O que cada camada faz

| Camada / Pasta | Responsabilidade | O que **NÃO** deve fazer |
| :--- | :--- | :--- |
| **`Middleware/`** | Valida token JWT (`uAuthMiddleware.pas`), verifica permissão (`uPermissaoMiddleware.pas`) e captura qualquer erro não tratado (`uErrorMiddleware.pas`). | Não contém regra de negócio nem SQL. |
| **`Infrastructure/uRotas.pas`** | Mapeia URL + método HTTP (`GET`, `POST`, etc.) para o procedimento do Controller, aplicando os middlewares. | Não processa dados nem acessa banco. |
| **`Controllers/`** | Lê parâmetros da URL (`Req.Params`), query string (`Req.Query`) e JSON do body (`Req.Body`), chama o **Service** e devolve HTTP status + JSON (`EnviarJson`). | Não escreve SQL nem regra de negócio pesada. |
| **`Services/`** | Contém a **regra de negócio** (validações, cálculos, status, orquestração entre vários repositories). | Não manipula `THorseRequest`/`THorseResponse` diretamente. |
| **`Repositories/`** | Executa `SELECT`, `INSERT`, `UPDATE`, `DELETE` no SQL Server usando `TConexaoBanco` (`uDatabase.pas`) e retorna **Models** / listas. | Não decide regras de negócio nem formata resposta HTTP. |
| **`Models/`** | Classes/records que representam as tabelas/entidades do banco (ex.: `uProdutoModel.pas`). | — |
| **`DTOs/`** | Estruturas de entrada e saída da API (o JSON que o app envia ou recebe, ex.: `uAuthDTO.pas`). | — |
| **`Utils/`** | Funções auxiliares compartilhadas (JSON em `uJsonUtils.pas`, etc.). | — |

---

## 3. Exemplo Completo Já Pronto (`TesteFluxo`)

Antes de escrever seu primeiro endpoint, leia estes 4 arquivos na ordem para ver o padrão do projeto:

1. [`Infrastructure/uRotas.pas`](../Infrastructure/uRotas.pas) — linha onde `/api/v1/teste-fluxo` é registrado.
2. [`Controllers/uTesteFluxoController.pas`](../Controllers/uTesteFluxoController.pas) — recebe `Req`/`Res`, obtém `CorrelationId` e chama o Service.
3. [`Services/uTesteFluxoService.pas`](../Services/uTesteFluxoService.pas) — chama o Repository e monta o retorno.
4. [`Repositories/uTesteFluxoRepository.pas`](../Repositories/uTesteFluxoRepository.pas) — cria `TConexaoBanco.Create(CorrelationId)` (conexão exclusiva da requisição), abre `TZQuery` e fecha no `try..finally`.

> **Importante sobre banco de dados:** nunca compartilhe uma `TZConnection` global entre requisições. Sempre crie `TConexaoBanco.Create(CorrelationId)` dentro do fluxo da requisição e libere com `Free` no `finally`.

---

## 4. Ordem Recomendada — O Que Fazer Primeiro

As rotas iniciais já estão declaradas em [`Infrastructure/uRotas.pas`](../Infrastructure/uRotas.pas) (atualmente retornando `501 NAO_IMPLEMENTADO`). Siga esta sequência:

### Etapa 1 — Autenticação e Segurança (`Auth`)
1. **`Repositories/uUsuarioRepository.pas`**: consultar usuário no SQL Server (login/senha/ativo/perfil).
2. **`Services/uAuthService.pas`**: validar credenciais, gerar token JWT usando `ConfigApi.JwtSegredo` e montar `uAuthDTO.pas`.
3. **`Controllers/uAuthController.pas`**: implementar `PostLogin` (`POST /api/v1/auth/login`).
4. **`Middleware/uAuthMiddleware.pas`** e **`uPermissaoMiddleware.pas`**: ativar a validação real do token Bearer e perfil do usuário.

### Etapa 2 — Consultas Simples (Leitura)
Comece pelas rotas de consulta para ganhar ritmo com `TConexaoBanco` + JSON:
1. **Produto (`GET /api/v1/produtos/:codigoBarras`)**
   - `uProdutoModel.pas` -> `uProdutoRepository.pas` -> `uProdutoService.pas` -> `uProdutoController.pas` (`GetProdutoPorCodigoBarras`).
2. **Endereço (`GET /api/v1/enderecos/:id`)**
   - `uEnderecoModel.pas` -> `uEnderecoRepository.pas` -> `uEnderecoService.pas` -> `uEnderecoController.pas` (`GetEndereco`).

### Etapa 3 — Listagem de Notas Fiscais Pendentes
1. **Notas Fiscais (`GET /api/v1/notas-fiscais/pendentes`)**
   - `uNotaFiscalModel.pas` -> `uNotaFiscalRepository.pas` -> Service -> `uNotaFiscalController.pas` (`GetNotasPendentes`).

### Etapa 4 — Processo de Conferência (Escrita + Transação)
1. **Iniciar Conferência (`POST /api/v1/conferencias/iniciar`)** e demais endpoints do fluxo (registrar item conferido, finalizar conferência, consultar divergências):
   - Use `Banco.IniciarTransacao` / `ConfirmarTransacao` / `DesfazerTransacao` (ou `ExecutarEmTransacao`) do [`uDatabase.pas`](../Infrastructure/uDatabase.pas) sempre que gravar em mais de uma tabela.

### Etapa 5 — Documentação Swagger
- Conforme cada endpoint ficar pronto, atualize [`Documentation/openapi.json`](openapi.json) para que o app/equipe possa testar tudo em `http://localhost:9000/swagger`.

---

## 5. Checklist Rápido ao Criar um Novo Endpoint

1. Definir **Model** (`Models/`) e **DTO** (`DTOs/`).
2. Criar o método de banco no **Repository** (`Repositories/`), usando `TConexaoBanco` + `try..finally`.
3. Implementar a regra no **Service** (`Services/`).
4. Criar a procedure do endpoint no **Controller** (`Controllers/`), usando `ObterCorrelationId(Req)` e `EnviarJson(Res, Status, Json)`.
5. Registrar a rota em [`Infrastructure/uRotas.pas`](../Infrastructure/uRotas.pas) (com `[AuthMiddleware, PermissaoMiddleware]` nas rotas protegidas).
6. Adicionar logs pontuais de negócio se necessário (veja [`Documentation/SNIPPETS_LOGS.md`](SNIPPETS_LOGS.md)).
7. Testar via Swagger/Postman e conferir o resultado nos logs em `bin\Logs\`.
