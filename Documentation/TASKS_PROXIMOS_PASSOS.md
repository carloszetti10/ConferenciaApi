# Plano de Tasks — Meta 80% do Sistema (Nortesys Conferência API)

> **Baseado na leitura completa do projeto, do banco SQL Server e de [`documentacao-integracao-erp.md`](documentacao-integracao-erp.md).**
> **Objetivo:** sair da base atual (~35% concluído) para **80% funcional** amanhã, entregando o fluxo principal de conferência ponta a ponta para o app mobile.

---

## 1. O que já está pronto (Base ~35%)

- [x] Infraestrutura Horse + CORS + `ErrorMiddleware` + `X-Correlation-Id` + Logs diários (`bin\Logs\`)
- [x] Conexão exclusiva por requisição (`TConexaoBanco` / ZeosLib) + `TTransacao` (`Utils/uTrasacao.pas`)
- [x] Swagger UI offline (`/swagger`) e OpenAPI (`/api-docs/openapi.json`)
- [x] `GET /api/v1/health` e `GET /api/v1/teste-fluxo`
- [x] `POST /api/v1/auth/login` e `POST /api/v1/auth/refresh` (com `USUARIONEW`, `EMPRESA` e 30/30 testes em `Tests/TestAuthJwt.lpr`)
- [x] `POST /api/v1/auth/logout` (blacklist de `jti` em memória em `Security/uJwtService.pas`)
- [x] `POST /api/v1/conferencias/gerarToken`
- [x] Base de `POST /api/v1/conferencias/iniciar` (busca por token+loja, transação inicial, retomada e conflito `409 CONFERENCIA_EM_USO`)

---

## 2. Bloco 1 — Fechar Pendências do que Já Existe (Manhã — 1h30)

> **Prioridade máxima** antes de abrir novos endpoints.

- [ ] **1.1. Validar status encerrado em `IniciarConferencia`** (`Services/uConferenciaService.pas`)
  - Bloquear início/retomada quando `STATUS` for `CONFERIDA`, `PROCESSADA` ou `CANCELADA` (retornando `409 SESSAO_ENCERRADA`).
- [ ] **1.2. Gravar `DATA_INICIO` no primeiro início** (`Repositories/uConferenciaRepository.pas` + `Services/uConferenciaService.pas`)
  - Atualizar `DATA_INICIO = GETDATE()` junto com `CODOPERACAOAPP`, `STATUS` e `USUARIO_INICIO` dentro da `TTransacao`.
- [ ] **1.3. Proteger `POST /api/v1/conferencias/gerarToken` por loja/permissão** (`Infrastructure/uRotas.pas` + `Controllers/uConferenciaController.pas`)
  - Adicionar `PermissaoMiddleware` na rota e validar se `codLoja` enviada no JSON pertence ao usuário autenticado.
- [ ] **1.4. Ajustar `TokenNfeExisteNaLoja` para ignorar conferência `CANCELADA`** (`Repositories/uConferenciaRepository.pas`)
  - Permitir gerar novo token para uma NF caso o token anterior tenha sido cancelado (`WHERE NUMERONF = :NF AND CODLOJA = :CODLOJA AND STATUS <> 'CANCELADA'`).
- [ ] **1.5. Mapear campo `ENDERECO` em `TConferenciaItemModel` e no JSON** (`Models/uconferenciaitemmodel.pas`, `Repositories/uConferenciaRepository.pas`, `DTOs/uConferenciaDTO.pas`)
  - A coluna `ENDERECO` já existe na tabela `CONFERENCIA_NF_ITENS`.
- [ ] **1.6. Conferir fuso UTC em `TJwtService.AgoraUnixUtc`** (`Security/uJwtService.pas`)
  - Garantir que `AgoraUnixUtc` esteja em UTC real para evitar expiração prematura por diferença de `-03:00`.
- [ ] **1.7. Ocultar `quantidadeEsperada` para perfil `ESTOQUISTA` (Conferência Cega)** (`Controllers/uConferenciaController.pas` / `DTOs/uConferenciaDTO.pas`)
  - Regra da documentação: `ESTOQUISTA` não pode ver `quantidadeEsperada` no retorno de `/iniciar` e `GET /conferencias/{id}`.

---

## 3. Bloco 2 — Core da Conferência (Manhã/Tarde — 4h) ★ Essencial para os 80%

> Sem este bloco o aplicativo mobile não consegue conferir nem finalizar notas.

- [ ] **2.1. `GET /api/v1/conferencias/ativa`**
  - Retornar a conferência atualmente `EM_CONFERENCIA` do usuário/loja (para recuperação após queda do app).
- [ ] **2.2. `GET /api/v1/conferencias/{id}`**
  - Buscar conferência por `CODIGO` + `CODLOJA`, com itens (respeitando conferência cega para `ESTOQUISTA`).
- [ ] **2.3. `POST /api/v1/conferencias/{id}/validar-produto`**
  - Validar `codigoEnderecamento` / `codigoBarra` na nota (`CONFERENCIA_NF_ITENS` / `PRODUTOS`); retornar `422 PRODUTO_FORA_DA_NOTA` se não pertencer à NF ou `409 CODIGO_AMBIGUO` se houver ambiguidade.
- [ ] **2.4. `POST /api/v1/conferencias/{id}/validar-endereco`**
  - Validar se o endereço existe e está ativo para a loja.
- [ ] **2.5. `POST /api/v1/conferencias/{id}/guardar`**
  - Registrar apontamento usando `TTransacao`, somar `QUANTIDADE_CONFERIDA` (considerando `FATOR_CONVERSAO`), atualizar `STATUS` do item (`EM_CONFERENCIA` / `CONFERIDA` / `DIVERGENTE`) e garantir idempotência por `idOperacao` (UUID).
- [ ] **2.6. `POST /api/v1/conferencias/{id}/estornar`** *(somente `SUPERVISOR` via `PermissaoConferenciaEstornar`)*
  - Estornar quantidade conferida dentro de `TTransacao`, validando que a quantidade não fique negativa e que a conferência não esteja encerrada.
- [ ] **2.7. `POST /api/v1/conferencias/{id}/finalizar`**
  - Verificar itens conferidos, definir status final (`CONFERIDA` ou `DIVERGENTE`), gravar `USUARIO_TERMINO` e `DATA_TERMINO` em transação.
- [ ] **2.8. `POST /api/v1/conferencias/{id}/cancelar`** *(somente `SUPERVISOR` via `PermissaoConferenciaCancelar`)*
  - Cancelar conferência aberta (`STATUS = 'CANCELADA'`).

---

## 4. Bloco 3 — Consultas de Apoio (Tarde — 2h)

> Substituir os endpoints que hoje retornam `501 NAO_IMPLEMENTADO`.

- [ ] **3.1. `GET /api/v1/produtos/:codigoBarras` (e/ou `GET /api/v1/produtos/localizacao?termo=...`)**
  - Implementar `uProdutoRepository.pas` -> `uProdutoService.pas` -> `uProdutoController.pas` consultando `PRODUTOS`.
- [ ] **3.2. `GET /api/v1/enderecos/:id`**
  - Implementar `uEnderecoRepository.pas` -> `uEnderecoService.pas` -> `uEnderecoController.pas`.
- [ ] **3.3. `GET /api/v1/notas-fiscais/pendentes`**
  - Implementar `uNotaFiscalRepository.pas` -> `Service` -> `uNotaFiscalController.pas` filtrando por `CODLOJA` do token/permissão.
- [ ] **3.4. `GET /api/v1/conferencias/historico?pagina=1&limite=20`**
  - Listar conferências encerradas/em andamento da loja com paginação.

---

## 5. Bloco 4 — Banco, Swagger e Validação Final do Dia (Fim do dia — 1h)

- [ ] **4.1. Atualizar `Documentation/openapi.json`** com todos os novos endpoints implementados no dia.
- [ ] **4.2. Recompilar os executáveis** (`NortesysConferenciaApi.exe` e `NortesysConferenciaService.exe`) e reiniciar o serviço Windows.
- [ ] **4.3. Testar fluxo completo no Swagger / Postman** (Login → Gerar Token → Iniciar → Validar Produto/Endereço → Guardar → Estornar → Finalizar → Logout).
- [ ] **4.4. Conferir logs em `bin\Logs\`** validando que não há `ERRO` inesperado nem vazamento de dados sensíveis.

---

## 6. O que fica para os 20% finais (Pós-meta de amanhã)

- [ ] `POST /api/v1/conferencias/{id}/trocar-endereco`
- [ ] `POST /api/v1/conferencias/{id}/ocorrencias` (registro de avaria)
- [ ] `GET /api/v1/conferencias/{id}/operacoes/{idOperacao}` (tabela de idempotência dedicada, caso necessário)
- [ ] Criação/integração da tabela `CONFERENCIA_NF_CONFIGURACOES` no banco (se aplicável ao ERP)
- [ ] Índices únicos no SQL Server (`TOKENNOTA` e conferência ativa por `NUMERONF, CODLOJA`)
- [ ] Suíte de testes automatizados específica para `ConferenciaService` / `ConferenciaController` (nos moldes de `Tests/TestAuthJwt.lpr`)
