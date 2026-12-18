# Swagger UI Offline

| Item | Valor |
|------|-------|
| Versao | `5.18.2` (confirmada no proprio bundle: `PACKAGE_VERSION:"5.18.2"`, `BUILD_TIME:"Thu, 07 Nov 2024 14:01:17 GMT"`) |
| Pacote de origem | `swagger-ui-dist@5.18.2` (npm) - https://www.npmjs.com/package/swagger-ui-dist/v/5.18.2 |
| URL de download usada | `https://unpkg.com/swagger-ui-dist@5.18.2/swagger-ui.css` e `https://unpkg.com/swagger-ui-dist@5.18.2/swagger-ui-bundle.js` (somente para obter os arquivos; a API nao acessa essa URL em tempo de execucao) |
| Licenca | Apache License 2.0 - https://github.com/swagger-api/swagger-ui/blob/master/LICENSE |

## Arquivos locais

| Arquivo | Tamanho (bytes) | SHA-256 |
|---------|-----------------|---------|
| `swagger-ui.css` | 152072 | `8F33D996025317049D4A9864F421EAB2B2A247872F388026FA94C654913259E7` |
| `swagger-ui-bundle.js` | 1426050 | `C50B94BBC4F02394326FB7AED1F4FB693B3677F4B3D3344E0D6131808CBF281F` |

## Como sao servidos

| Rota | Arquivo |
|------|---------|
| `GET /swagger` | `Documentation/swagger-ui.html` |
| `GET /swagger/swagger-ui.css` | `Documentation/swagger-ui/swagger-ui.css` |
| `GET /swagger/swagger-ui-bundle.js` | `Documentation/swagger-ui/swagger-ui-bundle.js` |
| `GET /api-docs/openapi.json` | `Documentation/openapi.json` |

- `swagger-ui.html` referencia apenas caminhos locais e define `validatorUrl: null`
  (desativa o badge do validador online `validator.swagger.io`), portanto `/swagger`
  nao faz nenhuma requisicao externa e funciona sem internet.
- Os arquivos sao lidos do disco na primeira requisicao e mantidos em cache em memoria
  (protegido por `TCriticalSection` em `Infrastructure/uRotas.pas`).
- A pasta `Documentation` e procurada em `<pasta do executavel>\Documentation` e,
  como alternativa, em `<pasta do executavel>\..\Documentation`.

## Atualizacao

Para atualizar a versao, substitua os dois arquivos pelos de outra versao do
`swagger-ui-dist`, atualize esta tabela (versao e SHA-256) e reinicie a API.
