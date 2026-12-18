# Contrato de Integração — API REST (`/api/v1`) para o App Mobile

> **Objetivo:** Especificar de forma objetiva e testável todas as rotas, payloads (Request/Response), códigos de erro e critérios de aceite que o aplicativo de **Endereçamento** precisa consumir da API REST (Lazarus + Horse + SQL Server).
> **Público-alvo:** Equipe de Desenvolvimento Backend (API/Lazarus), Equipe ERP (Delphi) e QA.

---

## 1. Convenções Gerais

- **Base URL:** `https://<servidor>:<porta>/api/v1` (rede local LAN via HTTPS).
- **Formato:** `Content-Type: application/json` (UTF-8).
- **Autenticação:** `Authorization: Bearer <accessToken>` em todas as rotas, exceto `/health`, `/auth/login` e `/auth/refresh`.
- **Nomenclatura JSON:** `camelCase` em português (sem acentos ou cedilhas), preservando zeros à esquerda em códigos (`string`).
- **Identificação de Produto (Etiqueta ERP):** Na conferência, o estoquista escaneia o **`codigoEnderecamento`** — código de barras gerado pelo ERP e colado no produto via etiqueta (1 código por Produto/SKU no ERP), evitando inconsistências com códigos de barras de fabricantes.
- **Identificação de Endereço (ID Único):** A etiqueta física da posição traz um **identificador único do endereço (`idEndereco`)**, e não a coordenada legível (`R2-04-D-02`). A API recebe `idEndereco` nas requisições e retorna também a descrição/hierarquia legível para exibição na tela.
- **Alocação N:N:** Um endereço físico pode armazenar **múltiplos SKUs distintos simultaneamente** (não aplicar bloqueio por ocupação de outro SKU).
- **Operação Conectada na LAN:** O app opera conectado à rede local, sem baixar lista de itens esperados da NF e gravando/validando em tempo real na API.
- **Idempotência:** Toda operação de escrita (`POST`) deve aceitar `idOperacao` (UUID v4 gerado pelo app). Em caso de reenvio por timeout/falha de rede com o mesmo `idOperacao`, a API deve retornar o mesmo resultado da primeira execução sem duplicar registros ou saldos.
- **Cegueira Estrita:** Nenhuma rota acessada pelo perfil `ESTOQUISTA` deve retornar a lista de itens esperados da Nota Fiscal, quantidades originais da NF, faltas ou sobras.

### 1.1. Envelope Padrão de Erro

Todas as respostas `4xx` / `5xx` devem seguir o formato:

```json
{
  "sucesso": false,
  "codigoErro": "PRODUTO_FORA_DA_NOTA",
  "mensagem": "O produto lido não pertence à nota fiscal desta conferência.",
  "detalhes": {}
}
```

### 1.2. Códigos HTTP e `codigoErro` Esperados

| HTTP          | Significado                          | `codigoErro` sugeridos                                                                                |
| :------------ | :----------------------------------- | :---------------------------------------------------------------------------------------------------- |
| `200` / `201` | Sucesso                              | —                                                                                                     |
| `400`         | Dados inválidos / regra de entrada   | `DADOS_INVALIDOS`, `QUANTIDADE_INVALIDA`, `ENDERECO_INATIVO`, `TOKEN_INVALIDO`                        |
| `401`         | Não autenticado ou token expirado    | `NAO_AUTENTICADO`, `TOKEN_EXPIRADO`, `CREDENCIAIS_INVALIDAS`                                          |
| `403`         | Sem permissão (papel ou loja)        | `SEM_PERMISSAO`, `LOJA_NAO_AUTORIZADA`                                                                |
| `404`         | Recurso não encontrado               | `CONFERENCIA_NAO_ENCONTRADA`, `PRODUTO_NAO_ENCONTRADO`, `ENDERECO_INEXISTENTE`, `NOTA_NAO_ENCONTRADA` |
| `409`         | Conflito de estado, versão ou nota   | `SESSAO_ENCERRADA`, `SESSAO_JA_ATIVA`, `NOTA_ALTERADA`, `NOTA_JA_PROCESSADA`, `CODIGO_AMBIGUO`        |
| `422`         | Regra de negócio da conferência      | `PRODUTO_FORA_DA_NOTA`                                                                                |
| `503`         | Indisponibilidade de banco / serviço | `SERVICO_INDISPONIVEL`                                                                                |

---

## 2. Rotas de Infraestrutura e Autenticação

### 2.1. Health Check

`GET /api/v1/health`

Verifica disponibilidade da API na tela de configuração do servidor (sem expor credenciais).

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "status": "ONLINE",
  "versaoApi": "1.0.0",
  "timestamp": "2026-12-17T15:00:00-03:00"
}
```

---

### 2.2. Login

`POST /api/v1/auth/login`

Autentica o operador e retorna tokens, perfil de acesso e dados da loja ativa (incluindo parâmetro de obrigatoriedade de conferência).

**Request:**

```json
{
  "usuario": "PAULO",
  "senha": "********",
  "codLoja": 1
}
```

_(Nota: `codLoja` pode ser opcional caso o usuário tenha apenas uma loja vinculada.)_

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "accessToken": "eyJhbGciOi...",
  "refreshToken": "eyJhbGciOi...",
  "expiraEm": 3600,
  "usuario": {
    "id": "42",
    "usuario": "PAULO",
    "nome": "Paulo Cesar",
    "perfil": "ESTOQUISTA"
  },
  "loja": {
    "codigo": 1,
    "nome": "01 — Matriz",
    "exigirConferenciaNfEntrada": true
  }
}
```

---

### 2.3. Renovação de Token

`POST /api/v1/auth/refresh`

**Request:**

```json
{
  "refreshToken": "eyJhbGciOi..."
}
```

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "accessToken": "eyJhbGciOi...",
  "refreshToken": "eyJhbGciOi...",
  "expiraEm": 3600
}
```

---

## 3. Rotas de Entrada / Conferência Cega

### 3.1. Iniciar ou Retomar Conferência via QR Code / Token

`POST /api/v1/conferencias/iniciar`

Valida formato do token, loja, permissão, validade, versão da nota e se a NF ainda não foi processada (`STATUS` 0, 1 ou 2). Se já existir conferência `EM_ANDAMENTO` para o mesmo token/nota, retoma a sessão.

**Request:**

```json
{
  "tokenDesbloqueio": "NFE-TOKEN-9F8A7B6C",
  "idOperacao": "550e8400-e29b-41d4-a716-446655440000"
}
```

**Response `200 OK` / `201 Created`:**

```json
{
  "sucesso": true,
  "retomada": false,
  "conferencia": {
    "id": "1528",
    "notaFiscalId": "90012",
    "numeroNota": "00015428",
    "versaoNota": 1,
    "status": "EM_ANDAMENTO",
    "iniciadaEm": "2026-12-17T14:30:00-03:00",
    "finalizadaEm": null
  },
  "apontamentos": []
}
```

> **Importante:** Não retornar `itens` esperados nem `quantidadeEsperada`.

---

### 3.2. Consultar Sessão Ativa do Operador

`GET /api/v1/conferencias/ativa`

Permite ao app recuperar a sessão `EM_ANDAMENTO` ao ser reaberto, sem obrigar o estoquista a escanear o QR Code novamente.

**Response `200 OK`:** Mesmo formato de `/conferencias/iniciar` (ou `204 No Content` se não houver sessão ativa).

---

### 3.3. Obter Conferência por ID

`GET /api/v1/conferencias/{id}`

Retorna estado atual e apontamentos já registrados na sessão (sem dados esperados da NF).

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "conferencia": {
    "id": "1528",
    "notaFiscalId": "90012",
    "numeroNota": "00015428",
    "versaoNota": 1,
    "status": "EM_ANDAMENTO",
    "iniciadaEm": "2026-12-17T14:30:00-03:00",
    "finalizadaEm": null
  },
  "apontamentos": [
    {
      "id": "apt-001",
      "conferenciaId": "1528",
      "codigoProduto": "001528",
      "codigoEnderecamento": "END-001528",
      "descricaoProduto": "Filtro de óleo",
      "idEndereco": "142",
      "descricaoEndereco": "Rua 01 / Bloco A / P02 / A01",
      "quantidadeConferida": 5,
      "criadoEm": "2026-12-17T14:32:10-03:00"
    }
  ]
}
```

---

### 3.4. Validar Produto na Nota

`POST /api/v1/conferencias/{id}/validar-produto`

Aceita **exclusivamente** o **`codigoEnderecamento`** gerado pelo ERP (etiqueta colada no produto) e valida pertinência à NF. Item intruso é bloqueado e registrado em `CONFERENCIA_NF_LEITURAS`.

**Request:**

```json
{
  "codigoEnderecamento": "END-001528"
}
```

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "produto": {
    "codigoProduto": "001528",
    "codigoEnderecamento": "END-001528",
    "descricao": "Filtro de óleo",
    "unidade": "UN",
    "fatorEmbalagem": 1
  }
}
```

**Erros esperados:** `422 PRODUTO_FORA_DA_NOTA`, `409 CODIGO_AMBIGUO`, `404 PRODUTO_NAO_ENCONTRADO`, `409 NOTA_ALTERADA`, `409 SESSAO_ENCERRADA`.

---

### 3.5. Validar Endereço para Guarda

`POST /api/v1/conferencias/{id}/validar-endereco`

Consulta existência e status ativo do endereço a partir do seu **`idEndereco`** único (etiqueta física da posição). Por definição **N:N**, endereços já ocupados por outros SKUs permanecem válidos.

**Request:**

```json
{
  "idEndereco": "142",
  "codigoProduto": "001528"
}
```

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "valido": true,
  "endereco": {
    "idEndereco": "142",
    "descricaoEndereco": "Rua 01 / Bloco A / P02 / A01",
    "ativo": true
  }
}
```

**Erros esperados:** `404 ENDERECO_INEXISTENTE`, `400 ENDERECO_INATIVO`.

---

### 3.6. Registrar Guarda (Apontamento)

`POST /api/v1/conferencias/{id}/guardar`

Registra produto (`codigoProduto` / `codigoEnderecamento`), endereço (`idEndereco`) e quantidade (ou `+1` nos modos de bipagem unitária do app), revalidando sessão, versão da nota, pertinência à NF e existência/status do endereço na mesma transação.

**Request:**

```json
{
  "idOperacao": "a1b2c3d4-e5f6-4789-abcd-1234567890ab",
  "codigoProduto": "001528",
  "codigoEnderecamento": "END-001528",
  "idEndereco": "142",
  "quantidadeConferida": 5
}
```

**Response `201 Created`:**

```json
{
  "sucesso": true,
  "apontamento": {
    "id": "apt-001",
    "conferenciaId": "1528",
    "codigoProduto": "001528",
    "codigoEnderecamento": "END-001528",
    "descricaoProduto": "Filtro de óleo",
    "idEndereco": "142",
    "descricaoEndereco": "Rua 01 / Bloco A / P02 / A01",
    "quantidadeConferida": 5,
    "criadoEm": "2026-12-17T14:32:10-03:00"
  }
}
```

---

### 3.7. Trocar Endereço Durante a Sessão

`POST /api/v1/conferencias/{id}/trocar-endereco`

Move total ou parcialmente um apontamento aberto para outro endereço válido (`novoIdEndereco`) em transação única (mantendo origem se falhar).

**Request:**

```json
{
  "idOperacao": "b2c3d4e5-f6a7-4890-bcde-2345678901bc",
  "apontamentoId": "apt-001",
  "novoIdEndereco": "185",
  "quantidadeMover": 5
}
```

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "apontamentoOrigem": null,
  "apontamentoDestino": {
    "id": "apt-002",
    "conferenciaId": "1528",
    "codigoProduto": "001528",
    "codigoEnderecamento": "END-001528",
    "descricaoProduto": "Filtro de óleo",
    "idEndereco": "185",
    "descricaoEndereco": "Rua 01 / Bloco A / P04 / A02",
    "quantidadeConferida": 5,
    "criadoEm": "2026-12-17T14:35:00-03:00"
  }
}
```

---

### 3.8. Estornar Apontamento

`POST /api/v1/conferencias/{id}/estornar`

Remove ou reduz um apontamento registrado na sessão aberta, liberando a respectiva reserva de endereço.

**Request:**

```json
{
  "idOperacao": "c3d4e5f6-a7b8-4901-cdef-3456789012cd",
  "apontamentoId": "apt-001",
  "quantidadeEstornar": 5,
  "motivo": "Correção de contagem pelo operador"
}
```

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "apontamentoId": "apt-001",
  "quantidadeRestante": 0
}
```

---

### 3.9. Registrar Ocorrência / Avaria

`POST /api/v1/conferencias/{id}/ocorrencias`

**Request:**

```json
{
  "idOperacao": "d4e5f6a7-b8c9-4012-defa-4567890123de",
  "codigoProduto": "001528",
  "tipo": "AVARIA",
  "quantidade": 1,
  "motivo": "Embalagem violada"
}
```

**Response `201 Created`:**

```json
{
  "sucesso": true,
  "ocorrenciaId": "oco-010"
}
```

---

### 3.10. Finalizar Conferência

`POST /api/v1/conferencias/{id}/finalizar`

Executa a comparação no servidor (por produto, unidade e quantidade). Se exata, libera a NF para processamento no ERP (`CONCLUIDA` / status 3). Se houver faltas ou sobras, bloqueia (`DIVERGENTE` / status 2) e notifica o encarregado no ERP.

**Request:**

```json
{
  "idOperacao": "e5f6a7b8-c9d0-4123-efab-5678901234ef"
}
```

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "conferenciaId": "1528",
  "status": "DIVERGENTE",
  "totalApontamentos": 12
}
```

> **Importante:** O app exibe apenas aviso genérico para `DIVERGENTE`. Não retornar lista de divergências nesta resposta.

---

### 3.11. Cancelar Conferência

`POST /api/v1/conferencias/{id}/cancelar`

Descarta sessão `EM_ANDAMENTO` e libera todas as reservas associadas em transação única.

**Request:**

```json
{
  "idOperacao": "f6a7b8c9-d0e1-4234-fabc-6789012345f0",
  "motivo": "Sessão aberta por engano"
}
```

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "conferenciaId": "1528",
  "status": "CANCELADA"
}
```

---

### 3.12. Consultar Resultado de Operação por UUID

`GET /api/v1/conferencias/{id}/operacoes/{idOperacao}`

Previsto nas regras das páginas 13 e 17 (_"Em caso de timeout, consultar resultado antes de repetir"_).

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "idOperacao": "a1b2c3d4-e5f6-4789-abcd-1234567890ab",
  "processada": true,
  "resultado": {}
}
```

---

## 4. Rotas de Consulta de Estoque e Histórico

### 4.1. Consultar Localização por Produto

`GET /api/v1/produtos/localizacao?termo=<codigoEnderecamento_sku_barcode_ou_descricao>`

Na consulta, o app aceita **`codigoEnderecamento`**, SKU interno, código de barras do fabricante ou descrição.

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "produto": {
    "codigoProduto": "001528",
    "codigoEnderecamento": "END-001528",
    "descricao": "Filtro de óleo",
    "codigoBarras": "7891234567895",
    "unidade": "UN"
  },
  "enderecos": [
    {
      "idEndereco": "142",
      "descricaoEndereco": "Rua 01 / Bloco A / P02 / A01",
      "saldoDisponivel": 60,
      "quantidadeReservada": 5
    },
    {
      "idEndereco": "185",
      "descricaoEndereco": "Rua 01 / Bloco A / P04 / A02",
      "saldoDisponivel": 40,
      "quantidadeReservada": 0
    }
  ],
  "quantidadeTotalDisponivel": 100,
  "quantidadeTotalReservada": 5,
  "saldoNaoEnderecado": 0
}
```

---

### 4.2. Consultar Ocupação por Endereço

`GET /api/v1/enderecos/{idEndereco}`

Recebe o identificador único da etiqueta do endereço (`idEndereco`) e retorna os dados legíveis da posição e todos os produtos armazenados (suportando múltiplos SKUs no mesmo endereço).

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "endereco": {
    "idEndereco": "142",
    "descricaoEndereco": "Rua 01 / Bloco A / P02 / A01",
    "status": "OCUPADO"
  },
  "itens": [
    {
      "codigoProduto": "001528",
      "codigoEnderecamento": "END-001528",
      "descricao": "Filtro de óleo",
      "codigoBarras": "7891234567895",
      "saldoDisponivel": 60,
      "quantidadeReservada": 5
    }
  ]
}
```

---

### 4.3. Histórico de Conferências

`GET /api/v1/conferencias/historico?pagina=1&limite=20`

**Response `200 OK`:**

```json
{
  "sucesso": true,
  "itens": [
    {
      "id": "1528",
      "numeroNota": "00015428",
      "status": "CONCLUIDA",
      "iniciadaEm": "2026-12-17T14:30:00-03:00",
      "finalizadaEm": "2026-12-17T14:55:00-03:00"
    }
  ]
}
```

---

## 5. Decisões Fechadas e Pontos de Atenção para o Backend

1. **Etiqueta do Produto = `codigoEnderecamento` (ERP):**
   - Na conferência (`POST /validar-produto`), o app envia `codigoEnderecamento`.
   - Na consulta (`GET /produtos/localizacao`), a API aceita `codigoEnderecamento`, SKU, código de barras ou descrição.
2. **Etiqueta do Endereço = `idEndereco` Único:**
   - O código lido na prateleira/posição é o `idEndereco` único gerado pelo sistema (e não `R2-04-D-02`). A API retorna `descricaoEndereco` para exibição amigável ao operador.
3. **Alocação N:N (Sem Exclusividade 1:1):**
   - Diferente do rascunho inicial do PDF do ERP, o aplicativo mantém a regra de negócio de um endereço pode armazenar **múltiplos SKUs distintos simultaneamente**. A API não deve bloquear `validar-endereco` ou `guardar` com `ENDERECO_OCUPADO` apenas por haver outro SKU na posição.
4. **Operação 100% Conectada na LAN:**
   - O app opera online na rede local, sem baixar os itens esperados da NF e delegando toda comparação/divergência para o servidor no `POST /finalizar` (pode haver adequações, ex. o app pode puxar os itens da nota para validar localmente).
5. **Bipagem Unitária (Modos 2 e 3 do App):**
   - O app possui modos sem teclado numérico que enviam `+1` a cada bipagem. A API deve permitir múltiplos `POST /guardar` para o mesmo produto/endereço com `idOperacao` distintos.

---

## 6. Checklist de Homologação da API (QA)

- [ ] `POST /conferencias/iniciar`, `GET /conferencias/{id}` e `POST /conferencias/{id}/finalizar` **nunca** expõem itens esperados ou diferenças ao perfil `ESTOQUISTA`.
- [ ] `POST /conferencias/{id}/validar-produto` aceita o `codigoEnderecamento` gerado pelo ERP e bloqueia item intruso com `422 PRODUTO_FORA_DA_NOTA`.
- [ ] `POST /validar-endereco`, `POST /guardar`, `POST /trocar-endereco` e `GET /enderecos/{idEndereco}` operam pelo `idEndereco` único e retornam `descricaoEndereco` legível.
- [ ] Um mesmo `idEndereco` aceita múltiplos SKUs distintos (N:N) sem retornar `ENDERECO_OCUPADO`.
- [ ] Reenvio de `POST /guardar`, `POST /trocar-endereco`, `POST /estornar` ou `POST /finalizar` com mesmo `idOperacao` (UUID) é 100% idempotente.
- [ ] Alteração de item da NF no Delphi durante conferência aberta invalida token/versão e retorna `409 NOTA_ALTERADA`.
- [ ] Saldos reservados durante conferência aparecem exclusivamente em `quantidadeReservada` e nunca em `saldoDisponivel` até o processamento definitivo no ERP.
