# Base de Autenticação JWT e Permissões — NortesysConferenciaApi

## 1. Visão Geral

A autenticação da API usa **JWT (JSON Web Token)** assinado com **HS256 (HMAC-SHA256)**, utilizando:
- **`fpjwt`** (`fcl-web` nativo do Free Pascal 3.2.2) para estruturação e codificação Base64URL do cabeçalho e claims.
- **`bcrypt.dll`** (Windows CNG nativo) em [`Utils/uCriptografia.pas`](../Utils/uCriptografia.pas) para cálculo HMAC-SHA256 e comparação de assinatura em tempo constante (sem depender de DLLs OpenSSL externas).

---

## 2. Fluxo do Login (`POST /api/v1/auth/login`)

1. O aplicativo envia JSON com `usuario` (ou `login`), `senha` e opcionalmente `loja`.
2. [`uAuthController.pas`](../Controllers/uAuthController.pas) valida a presença dos campos obrigatórios e chama [`uAuthService.pas`](../Services/uAuthService.pas).
3. `TAuthService` consulta [`uUsuarioRepository.pas`](../Repositories/uUsuarioRepository.pas) no SQL Server.
4. Valida se o usuário existe, se está **ativo** (`Ativo = True`) e verifica o hash da senha.
5. Valida o vínculo do usuário com a **loja** (nunca confia cegamente na loja enviada pelo aplicativo).
6. Busca as permissões do usuário no servidor (`BuscarPermissoesUsuario`).
7. Emite o JWT via [`Security/uJwtService.pas`](../Security/uJwtService.pas) e retorna:

```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "token_type": "Bearer",
  "expires_in": 3600,
  "usuario": {
    "codigo": 15,
    "nome": "Operador"
  },
  "permissoes": [
    "CONFERENCIA.VISUALIZAR",
    "CONFERENCIA.INICIAR"
  ]
}
```

---

## 3. Formato do Token e Claims

O token segue o padrão `header.payload.signature` com `alg = HS256` e `typ = JWT`.

| Claim | Tipo | Descrição |
| :--- | :--- | :--- |
| `sub` | `string` | Código do usuário autenticado |
| `nome` | `string` | Nome do usuário |
| `loja` | `integer` | Código da loja associada à sessão |
| `iat` | `int64` | Timestamp Unix UTC de emissão |
| `exp` | `int64` | Timestamp Unix UTC de expiração (padrão: `iat + 3600`) |
| `jti` | `string` | Identificador único do token (UUID) |

> **Segurança:** nunca armazene senha, hash de senha ou dados sigilosos no payload do JWT.

---

## 4. Funcionamento dos Middlewares

As rotas protegidas em [`Infrastructure/uRotas.pas`](../Infrastructure/uRotas.pas) executam exatamente nesta ordem:

1. **`AuthMiddleware`** ([`Middleware/uAuthMiddleware.pas`](../Middleware/uAuthMiddleware.pas))
   - Lê `Authorization: Bearer <token>`.
   - Rejeita token ausente, esquema inválido, algoritmo diferente de `HS256`, assinatura adulterada ou token expirado (**HTTP 401**).
   - Popula `TContextoUsuario` na sessão da requisição (`Req.Session`).
2. **`PermissaoMiddleware`** ([`Middleware/uPermissaoMiddleware.pas`](../Middleware/uPermissaoMiddleware.pas))
   - Verifica se há contexto autenticado.
   - Valida **isolamento por loja** (`X-Loja-Id` ou query `loja` contra a loja do token / vínculo no servidor) → **HTTP 403 (`LOJA_NAO_AUTORIZADA`)**.
   - Consulta as permissões do usuário **no servidor** e valida a permissão exigida pela rota → **HTTP 403 (`ACESSO_NEGADO`)**.
3. **Controller**
   - Só é executado se os dois middlewares aprovarem.

---

## 5. Catálogo Inicial de Permissões

Definido em [`Security/uPermissoes.pas`](../Security/uPermissoes.pas):

- `CONFERENCIA.VISUALIZAR` (ex.: `GET /api/v1/notas-fiscais/pendentes`, produtos, endereços)
- `CONFERENCIA.INICIAR` (ex.: `POST /api/v1/conferencias/iniciar`)
- `CONFERENCIA.GUARDAR`
- `CONFERENCIA.ESTORNAR`
- `CONFERENCIA.FINALIZAR`
- `CONFERENCIA.CANCELAR`
- `CONFERENCIA.LIBERAR`

---

## 6. Como Configurar o Segredo JWT

No arquivo `bin\Config.ini` (seção `[JWT]`):

```ini
[JWT]
SEGREDO=coloque_aqui_uma_chave_aleatoria_com_pelo_menos_32_caracteres
EXPIRACAO_SEGUNDOS=3600
```

- `SEGREDO` deve ter **no mínimo 32 caracteres**. Se estiver vazio ou curto, a API recusa emitir/validar tokens (HTTP 500 `CONFIGURACAO_JWT_INVALIDA`).
- `EXPIRACAO_SEGUNDOS` é opcional e tem padrão `3600` (1 hora).
- Nunca versione `Config.ini` no Git.

---

## 7. Como Testar no Swagger ou Postman

1. Faça `POST http://localhost:9000/api/v1/auth/login` com JSON:
   ```json
   {
     "usuario": "operador",
     "senha": "sua_senha",
     "loja": 1
   }
   ```
2. Copie o valor de `access_token` da resposta.
3. Nas rotas protegidas (`GET /api/v1/notas-fiscais/pendentes`, `POST /api/v1/conferencias/iniciar`), envie o cabeçalho:
   ```
   Authorization: Bearer <access_token>
   ```
4. No **Swagger UI** (`http://localhost:9000/swagger`), clique em **Authorize** e informe o token JWT.

---

## 8. Dependências para Compilação

- **Free Pascal 3.2.2** (`fpjwt` já incluso em `fcl-web`).
- **Windows CNG (`bcrypt.dll`)** já nativo no Windows (não exige OpenSSL externo).
- Pasta `Security\` incluída no `-Fu` do [`compilar.bat`](../compilar.bat) e nos `.lpi`.

---

## 9. Pendências de Mapeamento do Banco Real do ERP

A base de autenticação está pronta e testada com repositório mockado em [`Tests/TestAuthJwt.lpr`](../Tests/TestAuthJwt.lpr). Para funcionar contra o SQL Server real do ERP, falta mapear:

1. [`Repositories/uUsuarioRepository.pas`](../Repositories/uUsuarioRepository.pas):
   - `BuscarPorLogin`: tabela e colunas reais de usuário (código, login, nome, hash da senha, ativo, loja padrão).
   - `BuscarPermissoesUsuario`: tabela/visão real de permissões do usuário.
   - `UsuarioPossuiAcessoLoja`: tabela real de vínculo usuário × loja.
2. [`Utils/uCriptografia.pas`](../Utils/uCriptografia.pas):
   - `VerificarSenhaHash`: ajustar para o algoritmo exato de hash de senha utilizado pelo ERP Nortesys.
