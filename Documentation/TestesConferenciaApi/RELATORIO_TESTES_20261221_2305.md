# Relatório de Testes QA — NortesysConferenciaApi

- **Data/Hora:** 2026-12-21 23:05 (-03:00)
- **Banco de Dados:** `ESTUDOS` (`localhost:1433`, SQL Server)
- **Alvo:** `http://localhost:9000/api/v1` (`bin\NortesysConferenciaApi.exe`, 32 bits)
- **Sessões SQL Server (`sys.dm_exec_sessions`, `is_user_process = 1`):** 3 antes / 2 ao final (sem vazamento de conexão)
- **Total de Testes Executados/Mapeados:** 38
  - **APROVADOS:** 26
  - **REPROVADOS:** 6
  - **BLOQUEADOS:** 4 (`D2`–`D5`, `D6`, `D9`–`D14` agrupados em blocos dependentes de `gerarToken`, e `F4` por ausência de loja 2 em `EMPRESA`)
  - **NÃO IMPLEMENTADOS:** 2 (`B5`, `I1`)

---

## Lista de Achados REPROVADOS (por Severidade)

1. **[CRÍTICO] `D1` / `D7` (`POST /api/v1/conferencias/gerarToken`):** Qualquer chamada que execute `BuscarItensNotaErp` falha com **HTTP 500 (`ERRO_INTERNO`)** devido a erro de sintaxe SQL em `Repositories\uConferenciaRepository.pas`: `...AND PL.CODLOJA = NI.CODLOJAINNER JOIN PRODUTOS P...` (`Nome de coluna 'CODLOJAINNER' inválido`).
2. **[ALTO] `C3` (Isolamento de loja em `gerarToken`):** `POST /api/v1/conferencias/gerarToken` não possui `PermissaoMiddleware` e não valida se o `codLoja` enviado no corpo pertence ao usuário autenticado (diferente de `/iniciar` e `/produtos/consultar`, que retornam `403`).
3. **[MÉDIO] `C2` (`POST /api/v1/conferencias/gerarToken` sem permissão específica):** Registrada apenas com `[AuthMiddleware]` em `Infrastructure\uRotas.pas`; `ESTOQUISTA` consegue acessar o endpoint sem receber `403`.
4. **[MÉDIO] `D8` (Validação de `numeroNota > 30` e `codLoja <= 0` em `gerarToken`):** Quando `numeroNota` tem 31 caracteres ou `codLoja = -1`, a requisição não é barrada com `400` antes de chegar ao banco (retornou `500` pelo bug SQL).
5. **[MÉDIO] `E7` (`POST /api/v1/conferencias/iniciar` em status `DIVERGENTE`):** Com `STATUS = 'DIVERGENTE'`, `iniciar` retornou **HTTP 200** em vez de `409 SESSAO_ENCERRADA` (além disso, o status `'FINALIZADA'` não existe na constraint `CK_CONF_NF_STATUS` da tabela `CONFERENCIA_NF`).
6. **[BAIXO] `A1` (`GET /api/v1/health`):** Retorna `"status": "ONLINE"` em vez de `"status": "ok"` (como descrito no `README.md`).

---

## Bateria Detalhada

| ID e Grupo | O que foi testado | Requisição | Resposta esperada | Resposta obtida | Resultado | Se reprovado (severidade; causa) |
|---|---|---|---|---|---|---|
| **A1** Infra | Healthcheck | `GET /api/v1/health` | 200 e `{"status":"ok"}` | 200, `{"sucesso":true,"status":"ONLINE","versaoApi":"1.0.0",...}` | **REPROVADO** | BAIXO; divergência de contrato (`ONLINE` vs `ok`) |
| **A2** Infra | Swagger UI e OpenAPI | `GET /swagger`, CSS, JS, `/api-docs/openapi.json` | Todos 200 e JSON válido | Todos 200; JSON válido com as 9 rotas | **APROVADO** | — |
| **A3** Infra | Rota inexistente | `GET /api/v1/nao-existe-teste` | 404 JSON padronizado + `correlationId` | 404, `ROTA_NAO_ENCONTRADA`, `cid=4b6883b1...` | **APROVADO** | — |
| **A4** Infra | JSON malformado | `POST /auth/login` (`{json_invalido`) | 400 (nunca 500) | 400, `JSON_INVALIDO`, `cid=fac6e4eb...` | **APROVADO** | — |
| **A5** Infra | Método errado | `GET /api/v1/auth/login` | 404 ou 405 | 405 (`Method Not Allowed`) | **APROVADO** | — |
| **A6** Infra | CORS preflight | `OPTIONS /auth/login` (`Origin: http://localhost:3000`) | 200/204 + `Access-Control-Allow-Origin` | 204, `Allow-Origin=http://localhost:3000` | **APROVADO** | — |
| **A7** Infra | `correlationId` no log | Busca de `cid` do erro A8 em `bin\Logs\api_20261221.log` | Presente no log | Encontrado em `api_20261221.log` | **APROVADO** | — |
| **A8** Infra | `/teste-erro` em DEV | `GET /api/v1/teste-erro` | 500 `ERRO_INTERNO` sem vazar detalhe | 500 `ERRO_INTERNO`, detalhe não vazou | **APROVADO** | — |
| **A9** Infra | Corpo 5 MB e `text/plain` | `POST /auth/login` (5 MB; `Content-Type: text/plain`) | Sem 500/crash; `/health=200` | 5MB=400, `text/plain`=400, `/health`=200 | **APROVADO** | — |
| **B1** Auth | Login válido | `POST /auth/login` (`TESTE_SUPERV`, loja 1) | 200 com tokens, `usuario`, `loja` | 200, `perfil=SUPERVISOR`, `loja.codigo=1` | **APROVADO** | — |
| **B2** Auth | Senha errada vs usuário inexistente | `POST /auth/login` (2 cenários) | 401 com mensagem idêntica | Ambos 401: `"Usuario ou senha invalidos."` | **APROVADO** | — |
| **B3** Auth | Campos vazios | `POST /auth/login` (`{usuario:'',senha:''}`) | 400 | 400 `DADOS_INVALIDOS` | **APROVADO** | — |
| **B4** Auth | SQL Injection no login | `POST /auth/login` (`' OR 1=1 --`, `'; DROP TABLE...`) | 401/400, nunca 500/200 | Ambos 401 | **APROVADO** | — |
| **B5** Auth | Usuário inativo/bloqueado | Inspeção de `USUARIONEW` e `uUsuarioRepository.pas` | Bloquear se existir conceito | Conceito não existe na query/tabela | **NÃO IMPLEMENTADO** | — |
| **B6** Auth | JWT ausente/malformado/adulterado/`alg:none`/expirado | `GET /produtos/consultar` (5 tokens inválidos) | Todos 401 | Todos 401 (`noHdr`, `badHdr`, `tamp`, `algNone`, `exp`) | **APROVADO** | — |
| **B7** Auth | Refresh token ciclo completo | `POST /auth/refresh` (válido, com accessToken, pós-logout) | 200, 401, 401 | `ok=200`, `accessToken=401`, `posLogout=401` | **APROVADO** | — |
| **B8** Auth | Access token após logout | `GET /produtos/consultar` após `/auth/logout` | Reportar comportamento | Logout=200; accessToken segue válido (200) até expirar (stateless JWT) | **APROVADO** | — |
| **B9** Auth | 10 logins errados seguidos | 10x `POST /auth/login` senha errada | Reportar se há bloqueio/limite | Todas 10 retornaram 401 (sem rate limit) | **APROVADO** | — |
| **C1** Authz | Matriz perfil × rota | 6 rotas × (`SUPERVISOR`, `ESTOQUISTA`, sem token) | Sem token=401; perfis conforme `uPermissaoMiddleware` | Matriz completa abaixo | **APROVADO** | — |
| **C2** Authz | `gerarToken` sem permissão específica | `POST /conferencias/gerarToken` com `ESTOQUISTA` | Reportar quem acessa | `ESTOQUISTA` não recebeu 403 (chegou ao SQL/500) | **REPROVADO** | MÉDIO; rota só usa `AuthMiddleware` em `uRotas.pas` |
| **C3** Authz | Isolamento de loja (loja 1 -> loja 2) | `iniciar`, `consultar`, `gerarToken` informando loja 2 | 403 ou 404 | `iniciar=403`, `consultar=403`, `gerarToken=500` | **REPROVADO** | ALTO; `gerarToken` não valida loja contra usuário |
| **D1** Token | Gerar token nota `TESTE0001` | `POST /conferencias/gerarToken` | 200 `NFE-<loja><8hex>` | 500 `ERRO_INTERNO` (`CODLOJAINNER`) | **REPROVADO** | CRÍTICO; falta espaço em `uConferenciaRepository.pas` |
| **D2–D6, D9–D14** Token | Demais cenários de `gerarToken` (banco, etiqueta, duplicado, multiloja, concorrência, 50 tokens, 200 itens, cancelada) | `POST /conferencias/gerarToken` | Conforme regras de negócio | Não executáveis enquanto `BuscarItensNotaErp` falha com `CODLOJAINNER` | **BLOQUEADO** | — |
| **D7** Token | Nota inexistente | `POST /conferencias/gerarToken` (`NAOEXISTE999`) | 404 `NOTA_SEM_ITENS` | 500 `ERRO_INTERNO` (`CODLOJAINNER`) | **REPROVADO** | CRÍTICO; mesmo erro SQL de `D1` |
| **D8** Token | Validação de entrada (`numeroNota` espaços, 31 chars, `codLoja=-1`) | `POST /conferencias/gerarToken` | 400 sem 500 | `espacos=400`, `31chars=500`, `lojaNeg=500` | **REPROVADO** | MÉDIO; não valida `>30` chars nem `codLoja<=0` antes do SQL |
| **E1** Iniciar | Primeiro início (fixture `NFE-1TESTE001`) | `POST /conferencias/iniciar` (`OP-TESTE-01`) | 200 `retomada=false`; DB `EM_CONFERENCIA` | 200 `retomada=false`; DB `EM_CONFERENCIA`, `OP-TESTE-01`, `USUARIO_INICIO=900002` | **APROVADO** | — |
| **E2** Iniciar | Campos dos itens retornados | Resposta de `E1` | Todos os itens com campos completos | 2 itens com `codigoProduto`, `nome`, `codigoBarra`, `codigoEnderecamento`, `codigoEndereco`, `etiqueta`, `unidade`, `fatorConversao` | **APROVADO** | — |
| **E3** Iniciar | Conferência cega | Busca no JSON bruto por `esperada`/`12.5` | Zero vazamento | `vazou=False` | **APROVADO** | — |
| **E4** Iniciar | Retomada mesmo `idOperacao` | `POST /conferencias/iniciar` (`OP-TESTE-01`) | 200 `retomada=true` | 200 `retomada=true` | **APROVADO** | — |
| **E5** Iniciar | `idOperacao` diferente | `POST /conferencias/iniciar` (`OP-OUTRA-99`) | 409 `CONFERENCIA_EM_USO` | 409 `CONFERENCIA_EM_USO` | **APROVADO** | — |
| **E6** Iniciar | Token inexistente, outra loja, minúsculas, espaços | `POST /conferencias/iniciar` (4 variações) | `inex=404`, `outraLoja=404` | `inex=404`, `outraLoja=404`, `minusc=200`, `espacos=200` | **APROVADO** | — |
| **E7** Iniciar | Status encerrados / `DIVERGENTE` | `UPDATE STATUS` + `POST /iniciar` | 409 `SESSAO_ENCERRADA` | `CANCELADA=409`, `CONFERIDA=409`, `PROCESSADA=409`, `DIVERGENTE=200` (`FINALIZADA` rejeitado por `CK_CONF_NF_STATUS`) | **REPROVADO** | MÉDIO; `DIVERGENTE` permitiu re-início (200) |
| **E8** Iniciar | Campos vazios | `POST /iniciar` (`idOperacao:'',token:''`) | 400 | 400 `DADOS_INVALIDOS` | **APROVADO** | — |
| **E9** Iniciar | Concorrência 20x (2 `iniciar` simultâneos) | 20x par paralelo `OP-RACE-A` vs `OP-RACE-B` | 1x 200 e 1x 409 em todas | 0 anomalias em 20 execuções | **APROVADO** | — |
| **F1** End | Sincronizar + idempotência | 2x `POST /enderecos/sincronizar` (`900001`, loja 1) | 200 `reutilizado=false` depois `true` | 1ª: 200 `reut=false` (`END-3AC95C59445C`), 2ª: 200 `reut=true` | **APROVADO** | — |
| **F2** End | Inexistente e sem endereço | `POST /enderecos/sincronizar` (`9999999`, `900002`) | 404 e 422 | `9999999=404`, `900002=422 PRODUTO_SEM_ENDERECO` | **APROVADO** | — |
| **F3** End | 2 produtos mesmo local | `POST /enderecos/sincronizar` (`900003`, `T1/R1/P1/A1`) | 200 `reutilizado=true`, mesmo `idEndereco` | 200 `reut=true`, mesmo `idEndereco` | **APROVADO** | — |
| **F4** End | Multiloja em `sincronizar` | Login `TESTE_LOJA2` (`codLoja=2`) + `sincronizar` | Endereço próprio da loja 2 | Login loja 2 retornou 401 (não existe loja 2 na tabela `EMPRESA`) | **BLOQUEADO** | — |
| **F5** End | Mudar andar no ERP e re-sincronizar | `UPDATE PRODLOJAS SET ANDAR='A9'` + `sincronizar` | Novo endereço/etiqueta | `andar=A9`, etiqueta mudou para `END-DE5F3E539820` | **APROVADO** | — |
| **G1–G3** Prod | `GET /produtos/consultar` (barras, endereçamento, 2 lojas, vazio, inex, SQLi, `loja=0`) | `GET /produtos/consultar` | 200/400/404 sem 500 | `barras=200`, `end=200`, `loja=1` isolada (`END-TESTE-3`), `vazio=400`, `inex=404`, `sqli=404`, `loja0=400` | **APROVADO** | — |
| **H1–H3** Prod | `GET /produtos/por-endereco` (`idEndereco`, `codigoEtiqueta`, vazio, inex, `abc`, outra loja) | `GET /produtos/por-endereco` | 200/400/404 | `id=200` (2 produtos), `etiq=200`, `vazio=400`, `inex=404`, `abc=400`, `outraLoja=404` | **APROVADO** | — |
| **I1** Pacote | Endpoints futuros | `POST /conferencias/1/pacote`, `GET /conferencias/1/resultado` | 404 hoje | Ambos 404 | **NÃO IMPLEMENTADO** | — |
| **J2** Seg | Higiene dos logs | Busca em `bin\Logs\api_20261221.log` | Sem senha, segredo JWT ou token completo | `senha=False`, `jwtSecret=False`, `token=False` | **APROVADO** | — |
| **J3** Perf | Carga leve (50 `/health` + 20 `/produtos/consultar`) | 70 requisições paralelas | Zero 5xx; `/health=200` pós-carga | 70x `200`, 0x `5xx`, `/health=200` | **APROVADO** | — |
| **J4** Rob | Restart da API durante `EM_CONFERENCIA` | Kill + restart + `POST /iniciar` (`OP-J4`) | 200 `retomada=true` | 200 `retomada=true`, 2 itens | **APROVADO** | — |

---

## 1. Divergências entre `openapi.json` e a API real
- **`/api/v1/health`:** `README.md` documenta `status: "ok"`, mas a API retorna `"status": "ONLINE"`.
- **`idEndereco`:** retorna como inteiro (`1`) em `POST /api/v1/enderecos/sincronizar` e como string (`"1"`) em `GET /api/v1/produtos/por-endereco`.
- **Rotas extras:** `/swagger`, `/swagger/swagger-ui.css`, `/swagger/swagger-ui-bundle.js`, `/api-docs/openapi.json` e `/api/v1/teste-erro` (somente `DESENVOLVIMENTO`) estão em `uRotas.pas` e não em `openapi.json` (esperado).

## 2. Matriz Perfil × Rota (Grupo C)

| Rota | `SUPERVISOR` | `ESTOQUISTA` | Sem Token | `uPermissaoMiddleware.pas` |
|---|---|---|---|---|
| `POST /api/v1/auth/logout` | 200 | 200 | 401 | Apenas `AuthMiddleware` |
| `POST /api/v1/conferencias/gerarToken` | 500 (SQL) | 500 (SQL) | 401 | Apenas `AuthMiddleware` (sem permissão específica) |
| `POST /api/v1/conferencias/iniciar` | 404 (token inv.) | 404 (token inv.) | 401 | `PermissaoConferenciaIniciar` (SUP + EST) |
| `POST /api/v1/enderecos/sincronizar` | 404 (prod. inex.) | 404 (prod. inex.) | 401 | `PermissaoConferenciaGuardar` (SUP + EST) |
| `GET /api/v1/produtos/consultar` | 404 (barras inex.) | 404 (barras inex.) | 401 | `PermissaoConferenciaVisualizar` (SUP + EST) |
| `GET /api/v1/produtos/por-endereco` | 404 (end. inex.) | 404 (end. inex.) | 401 | `PermissaoConferenciaVisualizar` (SUP + EST) |

*(Nota: em `uUsuarioRepository.pas`, `ESUPERV='S'` mapeia para `SUPERVISOR` e qualquer outro valor para `ESTOQUISTA`; não existe perfil "sem permissão" no modelo atual.)*

## 3. Resultado das Varreduras K (Início e Fim)

| Verificação | Início | Fim |
|---|---|---|
| K1 — Itens órfãos / Cabeçalhos sem itens | 0 / 0 | 0 / 0 |
| K2 — `EM_CONFERENCIA` sem `CODOPERACAOAPP` / `AGUARDANDO` com `CODOPERACAOAPP` | 0 / 0 | 0 / 0 |
| K3 — Itens com `CODENDERECO` inexistente em `CONF_ENDERECOS` | 0 | 0 |
| K4 — Etiquetas duplicadas / Endereços duplicados | 0 / 0 | 0 / 0 |
| K5 — Registros `TESTE` restantes | — | 0 |

## 4. Fixtures Criadas e Confirmação de Limpeza
- Criados e **removidos ao final** em `ESTUDOS`:
  - `USUARIONEW`: `900001` (`TESTE_SUPERV`), `900002` (`TESTE_ESTOQ`), `900003` (`TESTE_LOJA2`)
  - `PRODUTOS`: `900001`, `900002`, `900003`
  - `PRODLOJAS`: 4 registros (`900001` loja 1, `900002` loja 1, `900003` lojas 1 e 2)
  - `NFITENS`: `NNF = 'TESTE0001'` (3 itens)
  - `CONFERENCIA_NF` / `CONFERENCIA_NF_ITENS`: `NFE-1TESTE001` (2 itens), `NFE-2TESTE002`
  - `CONF_ENDERECOS`: registros gerados durante os testes (`T1`/`T2`)
- Confirmação pós-limpeza (`SELECT COUNT(*)`): **0 registros restantes**.

## 5. Top 5 Correções Recomendadas (por Prioridade)
1. **[CRÍTICO]** Corrigir o SQL em `Repositories\uConferenciaRepository.pas` (`BuscarItensNotaErp`), adicionando espaço entre `NI.CODLOJA` e `INNER JOIN PRODUTOS`.
2. **[ALTO]** Aplicar `PermissaoMiddleware` e validação de `codLoja` (contra a loja do usuário autenticado) na rota `POST /api/v1/conferencias/gerarToken`.
3. **[MÉDIO]** Validar `numeroNota` (tamanho máximo 30 chars) e `codLoja <= 0` com HTTP `400` antes de executar consultas SQL em `gerarToken`.
4. **[MÉDIO]** Avaliar se `STATUS = 'DIVERGENTE'` deve bloquear `POST /conferencias/iniciar` com `409 SESSAO_ENCERRADA` (atualmente retorna `200`).
5. **[BAIXO]** Padronizar `/api/v1/health` (`ONLINE` vs `ok`) com o `README.md` e o tipo de `idEndereco` (inteiro vs string) entre `/enderecos/sincronizar` e `/produtos/por-endereco`.
