# Relatório de Testes QA (Atualizado pós-correção de `gerarToken`) — NortesysConferenciaApi

- **Data/Hora:** 2026-12-21 23:29 (-03:00)
- **Banco de Dados:** `ESTUDOS` (`localhost:1433`, SQL Server)
- **Alvo:** `http://localhost:9000/api/v1` (`bin\NortesysConferenciaApi.exe`, 32 bits)
- **Sessões SQL Server (`sys.dm_exec_sessions`, `is_user_process = 1`):** 3 antes / 2 ao final (sem vazamento de conexão)
- **Total de Testes Mapeados:** 46
  - **APROVADOS:** 36
  - **REPROVADOS:** 7
  - **BLOQUEADOS:** 1 (`F4` — ausência da loja 2 na tabela `EMPRESA`)
  - **NÃO IMPLEMENTADOS:** 2 (`B5`, `I1`)

---

## Lista de Achados REPROVADOS (por Severidade)

1. **[CRÍTICO] `D11` (Concorrência em `POST /api/v1/conferencias/gerarToken`):** 10 requisições simultâneas para a mesma nota (`TESTE0011`) retornaram **10× HTTP `200`** e inseriram **10 linhas duplicadas** em `CONFERENCIA_NF`. Causa: `TokenNfeExisteNaLoja` executa fora da transação e não há constraint `UNIQUE` ativa para `(NUMERONF, CODLOJA)`.
2. **[ALTO] `D13` (`TESTE201` com 200 produtos reais do ERP):** Retornou **HTTP 500 (`ERRO_INTERNO`)** com `EConvertError - "" is an invalid integer` em `Repositories\uConferenciaRepository.pas` (`Query.FieldByName('CBARRA').AsLargeInt`), porque existem produtos no ERP com `CBARRA = ''` (string vazia). *(Nota: o rollback transacional desfez tudo e não deixou órfãos.)*
3. **[ALTO] `C3` (Isolamento de loja em `gerarToken`):** `POST /api/v1/conferencias/gerarToken` não possui `PermissaoMiddleware` e não valida se o `codLoja` enviado no corpo pertence ao usuário autenticado.
4. **[MÉDIO] `C2` (`POST /api/v1/conferencias/gerarToken` sem permissão específica):** Registrada apenas com `[AuthMiddleware]` em `Infrastructure\uRotas.pas`; `ESTOQUISTA` consegue acessar o endpoint sem receber `403`.
5. **[MÉDIO] `D7` / `D8` (`numeroNota` entre 11 e 30 chars, ex.: `NAOEXISTE999` / SQLi):** Retorna **HTTP 500 (`EOleException`)** via ADO porque `NFITENS.NNF` no banco é `VARCHAR(10)`, enquanto `CONFERENCIA_NF.NUMERONF` é `VARCHAR(30)` (já notas de até 10 chars inexistentes, como `NAO999`, retornam `404 NOTA_SEM_ITENS`).
6. **[MÉDIO] `D14` (Gerar token para nota `CANCELADA`):** Após marcar `TESTE0001` como `CANCELADA`, `gerarToken` retornou `409 TOKEN_DUPLICADO` porque `TokenNfeExisteNaLoja` não filtra `STATUS <> 'CANCELADA'`.
7. **[MÉDIO] `E7` (`POST /api/v1/conferencias/iniciar` em status `DIVERGENTE`):** Com `STATUS = 'DIVERGENTE'`, `iniciar` retornou **HTTP 200** em vez de `409 SESSAO_ENCERRADA` (`FINALIZADA` também não existe na constraint `CK_CONF_NF_STATUS`).
8. **[BAIXO] `A1` (`GET /api/v1/health`) e `D8` (`codLoja = -1`):** `/health` retorna `"status": "ONLINE"` em vez de `"ok"`; em `gerarToken`, `codLoja = -1` faz fallback silencioso para a loja do token (`409`) em vez de `400`.

---

## Bateria Detalhada

### Infraestrutura (A), Autenticação (B), Autorização (C)
| ID | O que foi testado | Resultado | Observação |
|---|---|---|---|
| **A1** | `GET /api/v1/health` | **REPROVADO** | BAIXO: retorna `"ONLINE"` em vez de `"ok"` |
| **A2–A9** | Swagger/OpenAPI, 404 JSON, JSON malformado (400), método errado (405), CORS OPTIONS (204), `correlationId` no log, `/teste-erro` (500 sem vazar detalhe), corpo 5 MB + `text/plain` (400) | **APROVADO** | Todos conforme esperado |
| **B1–B4** | Login válido, senha errada vs usuário inexistente (401 idêntica), campos vazios (400), SQLi (401) | **APROVADO** | Todos conforme esperado |
| **B5** | Usuário inativo/bloqueado | **NÃO IMPLEMENTADO** | Conceito não existe em `USUARIONEW` / `uUsuarioRepository.pas` |
| **B6–B9** | JWT ausente/malformado/adulterado/`alg:none`/expirado (401), refresh ciclo completo, access token pós-logout (stateless), 10 logins errados (sem rate limit) | **APROVADO** | Todos conforme esperado |
| **C1** | Matriz perfil × rota (6 rotas × SUP/EST/SemToken) | **APROVADO** | — |
| **C2** | `gerarToken` sem permissão específica (`ESTOQUISTA` passa) | **REPROVADO** | MÉDIO: rota só usa `AuthMiddleware` |
| **C3** | Isolamento de loja (`iniciar=403`, `consultar=403`, `gerarToken` sem bloqueio) | **REPROVADO** | ALTO: `gerarToken` não valida loja do body contra usuário |

### `POST /api/v1/conferencias/gerarToken` (Grupo D — Re-testado pós-correção)
| ID | O que foi testado | Requisição / Cenário | Resposta esperada | Resposta obtida | Resultado |
|---|---|---|---|---|---|
| **D1** | Nota válida `TESTE0001` | `POST /conferencias/gerarToken` | 200 `NFE-<loja><8hex>` | 200, `token=NFE-1DA7A779E` | **APROVADO** |
| **D2** | Banco após D1 | `SELECT` em `CONFERENCIA_NF` e `CONFERENCIA_NF_ITENS` | 1 cab `AGUARDANDO` (`CODOPERACAOAPP=NULL`), 3 itens `PENDENTE`, `QTD_CONF=0` | 1 cab (`AGUARDANDO`, `OP=NULL`), 3 itens (`12.50`, `5.00`, `8.00`; `QTD_CONF=0`; `PENDENTE`) | **APROVADO** |
| **D3** | Item com endereço (`900001`) | `CONFERENCIA_NF_ITENS` + `CONF_ENDERECOS` | `CODENDERECO` e `CODIGO_ETIQUETA` preenchidos | `CODENDERECO=6`, `CODIGO_ETIQUETA=END-3AC95C59445C` | **APROVADO** |
| **D4** | Etiqueta determinística | `A1` -> `A9` -> `A1` | Mesmo local = mesma etiqueta; outro andar = diferente | `A1=END-3AC95C59445C`, `A9=END-DE5F3E539820` | **APROVADO** |
| **D5** | Item sem endereço (`900002`) | `CONFERENCIA_NF_ITENS` | Nota gerada; item vai sem endereço | Nota gerada; item 2 com `CODENDERECO=NULL`, `CODIGO_ETIQUETA=NULL` | **APROVADO** |
| **D6** | Nota duplicada (`TESTE0001`) | 2ª chamada `POST /gerarToken` | 409 `TOKEN_DUPLICADO` | 409 `TOKEN_DUPLICADO` | **APROVADO** |
| **D7** | Nota inexistente | `NAO999` (6 chars) e `NAOEXISTE999` (12 chars) | 404 `NOTA_SEM_ITENS` | `NAO999=404`; `NAOEXISTE999=500` (`EOleException`, `NFITENS.NNF` é `VARCHAR(10)`) | **REPROVADO** |
| **D8** | Validações de entrada | `""`, `"   "`, 31 chars, SQLi, `codLoja=-1` | 400 sem 500 | `vazio=400`, `espacos=400`, `31chars=400`, `sqli=500` (13 chars > `VARCHAR(10)`), `codLoja=-1=409` | **REPROVADO** |
| **D9** | Multiloja (`900003` em lojas 1 e 2) | `TESTE0001` (loja 1) | Sem duplicar item e endereço da loja 1 | 3 itens (sem duplicar), `CODENDERECO=6` (loja 1) | **APROVADO** |
| **D10** | Atomicidade (rollback em falha) | `TESTE201` falhou no meio por `CBARRA=''` | 0 cabeçalhos/itens órfãos | `0` linhas em `CONFERENCIA_NF` e `CONFERENCIA_NF_ITENS` | **APROVADO** |
| **D11** | Concorrência 10× mesma nota (`TESTE0011`) | 10 chamadas paralelas | 1× 200, 9× 409, 1 linha | 10× 200, 0× 409, 10 linhas duplicadas no banco | **REPROVADO** |
| **D12** | 50 tokens diferentes (`TESTE0050`–`TESTE0099`) | 50 chamadas sequenciais | 50 tokens únicos | 50 gerados, 50 únicos | **APROVADO** |
| **D13** | Nota com 200 itens reais (`TESTE201`) | `POST /gerarToken` | 200 com 200 itens | 500 (`EConvertError: "" is an invalid integer` em `CBARRA.AsLargeInt`) | **REPROVADO** |
| **D14** | Nota com conferência `CANCELADA` | `UPDATE STATUS='CANCELADA'` + `POST /gerarToken` | Permitir novo token (ou regra explícita) | 409 `TOKEN_DUPLICADO` (`TokenNfeExisteNaLoja` não filtra `CANCELADA`) | **REPROVADO** |

### `POST /api/v1/conferencias/iniciar` (Grupo E — incluindo token real `NFE-1DA7A779E`)
| ID | O que foi testado | Resultado | Observação |
|---|---|---|---|
| **E1–E5** | Início com token real `NFE-1DA7A779E` (`retomada=false`), campos completos, conferência cega (sem `quantidadeEsperada`), retomada (`retomada=true`), conflito (`409 CONFERENCIA_EM_USO`) | **APROVADO** | Todos conforme esperado |
| **E6, E8, E9** | Token inex/outra loja/case/espaços, campos vazios (400), 20× corrida simultânea (0 anomalias) | **APROVADO** | — |
| **E7** | Status encerrados (`CANCELADA=409`, `CONFERIDA=409`, `PROCESSADA=409`, `DIVERGENTE=200`) | **REPROVADO** | MÉDIO: `DIVERGENTE` permitiu re-início (`200`) |

### Endereços (F), Produtos (G, H), Pacote (I), Robustez/Consistência (J, K)
- **F1–F3, F5:** **APROVADOS** (`F4` **BLOQUEADO** por não existir loja 2 em `EMPRESA`).
- **G1–G3, H1–H3:** **APROVADOS**.
- **I1:** **NÃO IMPLEMENTADO** (`/pacote` e `/resultado` retornam 404).
- **J2–J4:** **APROVADOS** (logs limpos sem senha/segredo/token; carga 70 reqs 0×5xx; retomada após restart OK).
- **K1–K5 (início e fim):** **0** órfãos, **0** inconsistências e **0** registros `TESTE` restantes após a limpeza.

---

## Top 5 Correções Recomendadas (por Prioridade)
1. **[CRÍTICO]** Resolver concorrência em `gerarToken` (`D11`): mover a checagem de duplicidade para dentro da transação (com lock/hint `UPDLOCK, HOLDLOCK` ou índice único filtrado `WHERE STATUS <> 'CANCELADA'`) e tratar violação de chave como `409 TOKEN_DUPLICADO`.
2. **[ALTO]** Tratar `CBARRA` vazio/não numérico em `uConferenciaRepository.BuscarItensNotaErp` (`D13`) usando `StrToInt64Def(Trim(Query.FieldByName('CBARRA').AsString), 0)` em vez de `.AsLargeInt`.
3. **[ALTO]** Aplicar `PermissaoMiddleware` e validação de `codLoja` (contra a loja do usuário) em `POST /api/v1/conferencias/gerarToken` (`C2`, `C3`).
4. **[MÉDIO]** Validar `Length(NumeroNotaLimpo) > 10` (ou alinhar `NFITENS.NNF` com `VARCHAR(30)`) para evitar `500 EOleException` em notas > 10 chars (`D7`, `D8`), e filtrar `STATUS <> 'CANCELADA'` em `TokenNfeExisteNaLoja` (`D14`).
5. **[MÉDIO]** Bloquear `POST /conferencias/iniciar` quando `STATUS = 'DIVERGENTE'` (`E7`) com `409 SESSAO_ENCERRADA` (se essa for a regra de negócio desejada).


---

## Como Resolver os Testes Reprovados

### 1. `D11` — Duplicidade em Requisições Simultâneas no `gerarToken` (CRÍTICO)
- **Problema:** `FRepository.TokenNfeExisteNaLoja` é chamada **fora** da transação (`TTransacao`). Quando múltiplas requisições chegam ao mesmo tempo para a mesma nota, todas lêem `False` antes do primeiro `INSERT` e gravam linhas duplicadas em `CONFERENCIA_NF`.
- **Como resolver:**
  1. **Trava no SQL Server (garantia definitiva):** criar um índice único filtrado em `CONFERENCIA_NF` (também resolve `D14`):
     ```sql
     CREATE UNIQUE INDEX UX_CONFERENCIA_NF_ATIVA
     ON dbo.CONFERENCIA_NF (NUMERONF, CODLOJA)
     WHERE STATUS <> 'CANCELADA';
     ```
  2. **Transação + Lock no Pascal (`uConferenciaService.pas` e `uConferenciaRepository.pas`):**
     - Passar `Transacao.Banco` para `TokenNfeExisteNaLoja` e executá-la **dentro** de `Transacao.Iniciar`, usando lock de atualização/faixa:
       ```sql
       SELECT TOP 1 1
       FROM CONFERENCIA_NF WITH (UPDLOCK, HOLDLOCK)
       WHERE NUMERONF = :NF AND CODLOJA = :CODLOJA AND STATUS <> 'CANCELADA'
       ```
     - No `except` do `INSERT`, se ocorrer violação de chave única (`2601` ou `2627` no SQL Server), fazer `Transacao.Rollback` e retornar HTTP `409` (`TOKEN_DUPLICADO`) em vez de `500`.

### 2. `D13` — `CBARRA` vazio em `BuscarItensNotaErp` (ALTO — **Corrigido**)
- **Problema:** Produtos do ERP com `CBARRA = ''` causavam `EConvertError - "" is an invalid integer` ao chamar `.AsLargeInt`.
- **Solução aplicada em `Repositories\uConferenciaRepository.pas`:**
  ```pascal
  Result[Count].CodigoBarra := StrToInt64Def(Trim(Query.FieldByName('CBARRA').AsString), 0);
  ```

### 3. `C2` e `C3` — Permissão e Isolamento de Loja em `gerarToken` (ALTO / MÉDIO)
- **Problema:** A rota `/api/v1/conferencias/gerarToken` usa apenas `[AuthMiddleware]` e não valida se `codLoja` do body pertence ao usuário autenticado.
- **Como resolver:**
  - Registrar a rota com `[AuthMiddleware, PermissaoConferenciaIniciar]` (ou permissão específica de `SUPERVISOR` em `uPermissaoMiddleware.pas`).
  - No `PermissaoMiddleware` ou no `PostGerarTokenConferencia`, validar `codLoja` informado contra a loja autorizada do usuário (`UsuarioPossuiAcessoLoja`), retornando `403 LOJA_NAO_AUTORIZADA` quando divergir.

### 4. `D7` e `D8` — `numeroNota` > 10 caracteres e `codLoja <= 0` (MÉDIO / BAIXO)
- **Problema:** `NFITENS.NNF` é `VARCHAR(10)` no SQL Server, fazendo o driver ADO lançar `EOleException` (HTTP `500`) quando `numeroNota` tem entre 11 e 30 chars. Além disso, `codLoja = -1` no body cai no fallback da loja do token em vez de retornar `400`.
- **Como resolver:**
  - Validar `Length(NumeroNotaLimpo) > 10` em `GerarToken` (retornando `400 DADOS_INVALIDOS`) ou alinhar o tipo/tamanho do parâmetro/coluna com o DBA.
  - Em `PostGerarTokenConferencia`, se `codLoja` foi informado no JSON com valor `<= 0`, retornar `400 DADOS_INVALIDOS` sem fazer fallback para `Contexto.Loja`.

### 5. `D14` — Nota `CANCELADA` impedindo novo token (MÉDIO)
- **Problema:** `TokenNfeExisteNaLoja` não filtra `STATUS <> 'CANCELADA'`.
- **Como resolver:** Adicionar `AND STATUS <> 'CANCELADA'` na query de `TokenNfeExisteNaLoja` (em conjunto com o índice único filtrado `UX_CONFERENCIA_NF_ATIVA`).

### 6. `E7` — `iniciar` permitindo status `DIVERGENTE` (MÉDIO)
- **Problema:** `IniciarConferencia` bloqueia `FINALIZADA`, `CANCELADA`, `CONFERIDA`, `PROCESSADA` e `DIVERGENCIA`, mas a constraint do banco usa `'DIVERGENTE'`.
- **Como resolver:** Trocar `'DIVERGENCIA'` por `'DIVERGENTE'` em `uConferenciaService.pas` (linha 99) caso conferências divergentes não devam ser reabertas pelo app.

### 7. `A1` — Divergência de contrato em `/api/v1/health` (BAIXO)
- **Problema:** O endpoint retorna `"status": "ONLINE"`, enquanto o `README.md` documenta `"status": "ok"`.
- **Como resolver:** Alinhar o texto do `README.md` para `"ONLINE"` ou ajustar `uHealthController.pas` para `"ok"`.
