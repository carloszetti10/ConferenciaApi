# Relatório de QA — NortesysConferenciaApi

- **Data/Hora:** 2026-12-21
- **Alvo:** `http://localhost:9000/api/v1` (`bin\NortesysConferenciaApi.exe`, 32 bits)
- **Banco de Dados:** `ESTUDOS` (`localhost:1433`, confirmado via `bin\Config.ini` antes do início)
- **Log de SQLs executados:** `C:\TestesConferenciaApi\sql_executado.log`
- **Sessões SQL Server (`sys.dm_exec_sessions`, `is_user_process = 1`):** 2 antes dos testes / 3 ao encerrar (sem vazamento progressivo de conexões)
- **Alterações no repositório:** Nenhuma (somente leitura do código-fonte e execução do binário).

---

## Resumo Executivo

- **Aprovados:** 17
- **Reprovados:** 3 (`A1`, `D1`, `D2`)
- **Bloqueados:** 1 (`D3` — bloqueado pela falha em `D1`)

### Achado Crítico
- **`POST /api/v1/conferencias/gerarToken` (`D1`, `D2`)** retorna **HTTP 500 (`ERRO_INTERNO`)** em qualquer chamada porque há um erro de sintaxe SQL na query de `TConferenciaRepository.BuscarItensNotaErp` (`Repositories\uConferenciaRepository.pas`), registrado no log `bin\Logs\api_20261221.log`:
  ```sql
  INNER JOIN PRODLOJAS PL ON PL.CODIGO = NI.PRODUTO AND PL.CODLOJA = NI.CODLOJAINNER JOIN PRODUTOS P ON P.CODIGO = PL.CODIGO
  ```
  Falta espaço entre `NI.CODLOJA` e `INNER JOIN PRODUTOS`, gerando `EZSQLException: Nome de coluna 'CODLOJAINNER' inválido.`

### Divergências Menores / Documentação
1. **`GET /api/v1/health` (`A1`):** retorna `"status": "ONLINE"` em vez de `"status": "ok"` (como indicado no `README.md` / catálogo).
2. **`POST /api/v1/enderecos/sincronizar` vs `GET /api/v1/produtos/por-endereco`:** no primeiro, `idEndereco` vem como número (`1`); no segundo, `idEndereco` vem como string (`"1"`).
3. **`uRotas.pas` vs `openapi.json`:** todas as 9 rotas de negócio/health estão documentadas em `Documentation\openapi.json`; as rotas `/swagger*`, `/api-docs/openapi.json` e `/api/v1/teste-erro` (apenas em `DESENVOLVIMENTO`) existem em `uRotas.pas` e não constam no `openapi.json` (comportamento esperado para docs/diagnóstico).

---

## Detalhamento dos Testes

### Grupo A — Infraestrutura

| ID | O que foi feito | O que era esperado | O que aconteceu | Status | Recomendação |
|---|---|---|---|---|---|
| **A1** | `GET /api/v1/health` | HTTP 200 e `{"status":"ok"}` | HTTP 200, corpo `{"sucesso":true,"status":"ONLINE","versaoApi":"1.0.0","timestamp":"2026-12-21T22:43:56-03:00"}` | **REPROVOU** | Alinhar `README.md`/contrato com `"ONLINE"` ou alterar o controller para `"ok"`. |
| **A2** | `GET /swagger`, `/swagger/swagger-ui.css`, `/swagger/swagger-ui-bundle.js`, `/api-docs/openapi.json` | Todos HTTP 200, JSON válido e rotas batendo com `uRotas.pas` | Todos HTTP 200; JSON válido com as 9 rotas da API (`/health`, `/auth/*`, `/enderecos/sincronizar`, `/conferencias/*`, `/produtos/*`). | **APROVOU** | — |
| **A3** | `GET /api/v1/nao-existe-teste` | HTTP 404 em JSON padronizado com `correlationId` | HTTP 404, `codigo="ROTA_NAO_ENCONTRADA"`, `correlationId` presente. | **APROVOU** | — |
| **A4** | `POST /api/v1/auth/login` com corpo `{json_invalido` | HTTP 400 (nunca 500) | HTTP 400, `codigo="JSON_INVALIDO"`, `correlationId` presente. | **APROVOU** | — |
| **A5** | `GET /api/v1/auth/login` (método errado) | HTTP 404 ou 405 | HTTP 405 (`Method Not Allowed`). | **APROVOU** | — |
| **A6** | `OPTIONS /api/v1/auth/login` com `Origin: http://localhost:3000` | HTTP 200/204 com headers CORS | HTTP 204, `Access-Control-Allow-Origin: http://localhost:3000`. | **APROVOU** | — |
| **A7** | Conferência do `correlationId` do erro A8 em `bin\Logs\api_20261221.log` | `correlationId` registrado no log | Encontrado no log (`cid=069533ae-70a8-4dc5-a096-8fadd0b9fcc3`). | **APROVOU** | — |
| **A8** | `GET /api/v1/teste-erro` em `AMBIENTE=DESENVOLVIMENTO` | HTTP 500 padronizado sem vazar detalhe interno | HTTP 500, `codigo="ERRO_INTERNO"`, `correlationId` presente, string `DETALHE_INTERNO_NAO_DEVE_VAZAR` não vazou na resposta. | **APROVOU** | — |

### Grupo B — Autenticação e Permissões

| ID | O que foi feito | O que era esperado | O que aconteceu | Status | Recomendação |
|---|---|---|---|---|---|
| **B1** | `POST /api/v1/auth/login` com `TESTE_SUPERV` (loja 1) | HTTP 200 com `accessToken` e `refreshToken` | HTTP 200, token `eyAidH..._TZ0`, `perfil="SUPERVISOR"`. | **APROVOU** | — |
| **B2** | `POST /api/v1/auth/login` com `TESTE_ESTOQ` (loja 1) | HTTP 200 com `accessToken` | HTTP 200, `perfil="ESTOQUISTA"`. | **APROVOU** | — |
| **B3** | `POST /api/v1/auth/login` com senha errada | HTTP 401 | HTTP 401, `codigo="CREDENCIAIS_INVALIDAS"`. | **APROVOU** | — |
| **B4** | `POST /api/v1/auth/login` de `TESTE_ESTOQ` (loja 1) tentando `codLoja: 2` | HTTP 403 ou 401 | HTTP 403, `codigo="LOJA_NAO_AUTORIZADA"`. | **APROVOU** | — |
| **B5** | `POST /api/v1/auth/refresh` com token inválido e com `refreshToken` válido | 401 para inválido e 200 para válido | Inválido=401, válido=200 com novo par de tokens. | **APROVOU** | — |
| **B6** | `GET /api/v1/produtos/consultar` sem header `Authorization` | HTTP 401 | HTTP 401, `codigo="TOKEN_AUSENTE"`. | **APROVOU** | — |
| **B7** | `GET /api/v1/produtos/consultar` com `X-Loja-Id: 2` (sem acesso) e `X-Loja-Id: abc` | HTTP 403 e HTTP 400 | `X-Loja-Id: 2` -> 403; `X-Loja-Id: abc` -> 400. | **APROVOU** | — |
| **B8** | `POST /api/v1/auth/logout` e tentativa de reuso do mesmo `refreshToken` em `/auth/refresh` | Logout 200 e reuso 401 | Logout=200, reuso=401. | **APROVOU** | — |

### Grupo C — Endereços

| ID | O que foi feito | O que era esperado | O que aconteceu | Status | Recomendação |
|---|---|---|---|---|---|
| **C1** | `POST /api/v1/enderecos/sincronizar` (2 chamadas seguidas para produto `900001`, loja 1) | HTTP 200 e idempotência (`idEndereco` igual nas 2 chamadas) | Ambas HTTP 200; criou `CODENDERECO=1` (`T1/R1/P1/A1`, `END-3AC95C59445C`) na 1ª e retornou `reutilizado:true`, `idEndereco:1` na 2ª. | **APROVOU** | — |
| **C2** | `POST /api/v1/enderecos/sincronizar` para produto sem endereço (`900002`) e produto inexistente (`9999999`) | 4xx e 404 | `900002` -> HTTP 422 (`PRODUTO_SEM_ENDERECO`); `9999999` -> HTTP 404. | **APROVOU** | — |

### Grupo D — Conferências

| ID | O que foi feito | O que era esperado | O que aconteceu | Status | Recomendação |
|---|---|---|---|---|---|
| **D1** | `POST /api/v1/conferencias/gerarToken` para nota `TESTE0001` (loja 1) | HTTP 200/201 com token gerado e inserção em `CONFERENCIA_NF` | **HTTP 500** (`ERRO_INTERNO`, `cid=e82f5cc2-82f4-445a-95fa-83564da354f0`). Erro SQL: `Nome de coluna 'CODLOJAINNER' inválido.` | **REPROVOU** | Corrigir em `Repositories\uConferenciaRepository.pas` (`BuscarItensNotaErp`) adicionando espaço entre `NI.CODLOJA` e `INNER JOIN PRODUTOS`. |
| **D2** | `POST /api/v1/conferencias/gerarToken` duplicado (`TESTE0001`) e inexistente (`NAOEXISTE999`) | 4xx para duplicada e 404 para inexistente | Ambos retornaram **HTTP 500** (`ERRO_INTERNO`) pelo mesmo erro SQL de `CODLOJAINNER`. | **REPROVOU** | Mesma correção de `D1`. |
| **D3** | `POST /api/v1/conferencias/iniciar` com token válido | HTTP 200 sem `quantidadeEsperada` | Não executado por ausência de token válido devido à falha de `D1`. | **BLOQUEADO** | Reexecutar após corrigir `D1`. |
| **D4** | `POST /api/v1/conferencias/iniciar` com token inexistente (`TOKEN-INEXISTENTE`) | HTTP 404 | HTTP 404, `codigo="CONFERENCIA_NAO_ENCONTRADA"`. | **APROVOU** | — |

### Grupo E — Produtos

| ID | O que foi feito | O que era esperado | O que aconteceu | Status | Recomendação |
|---|---|---|---|---|---|
| **E1** | `GET /api/v1/produtos/consultar` por `codigoBarras`, `codigoEnderecamento`, sem parâmetros e inexistente | 200, 200, 400, 404 | `barras=200`, `end=200`, `vazio=400`, `inex=404`. | **APROVOU** | — |
| **E2** | `GET /api/v1/produtos/consultar?codigoBarras=7899999000035&loja=1` (produto em 2 lojas) | HTTP 200 com dados da loja 1 | HTTP 200, `codigoEnderecamento="END-TESTE-3"`. | **APROVOU** | — |
| **E3** | `GET /api/v1/produtos/por-endereco` por `idEndereco=1`, `codigoEtiqueta=END-3AC95C59445C`, vazio e inexistente | 200, 200, 400, 404 | `id=200` (retornou 2 produtos com `quantidadeTotalDisponivel` 45 e 90), `etiq=200`, `vazio=400`, `inex=404`. | **APROVOU** | Padronizar tipo de `idEndereco` como número (está como string `"1"`). |

---

## Limpeza do Banco de Dados

Foram removidos ao final todos os registros criados para teste na base `ESTUDOS`:
- `CONF_ENDERECOS` (`CODIGO_ETIQUETA = 'END-3AC95C59445C'`, `CODLOJA = 1`): 1 registro removido
- `NFITENS` (`NNF = 'TESTE0001'`, `CODLOJA = 1`): 3 registros removidos
- `PRODLOJAS` (`CODIGO IN (900001, 900002, 900003)`): 4 registros removidos
- `PRODUTOS` (`CODIGO IN (900001, 900002, 900003)`): 3 registros removidos
- `USUARIONEW` (`CODIGO IN (900001, 900002, 900003)`): 3 registros removidos

Verificação pós-limpeza (`SELECT COUNT(*)` em todas as tabelas): **0 registros restantes**.
