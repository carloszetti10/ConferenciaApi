# Guia Rápido de Logs (`TLogger`) — Copiar e Colar

Referência da unit [`Infrastructure/uLogger.pas`](../Infrastructure/uLogger.pas).

## Importar na unit

```pascal
uses
  SysUtils, uLogger;
```

## Níveis disponíveis

```pascal
TLogger.Debug('Detalhe tecnico para desenvolvimento', CorrelationId);
TLogger.Info('Evento normal de negocio', CorrelationId);
TLogger.Aviso('Situacao inesperada mas tratada (nao e falha critica)', CorrelationId);
TLogger.Erro('Falha ou excecao capturada', CorrelationId);
```

> **Dica:** o segundo parâmetro (`ACorrelationId`) é opcional, mas passá-lo ajuda a rastrear toda a requisição de ponta a ponta pelo `[cid=...]`.

---

## 1. Controller

```pascal
// Inicio de endpoint
TLogger.Info('Controller (uConferenciaController): iniciando endpoint.', CorrelationId);

// Parametro recebido
TLogger.Debug(Format('Controller: parametro recebido id=%d', [Id]), CorrelationId);

// Validacao de entrada (400 Bad Request)
TLogger.Aviso('Controller: payload invalido ou campo obrigatorio ausente.', CorrelationId);

// Retorno com sucesso
TLogger.Info('Controller (uConferenciaController): resposta enviada com sucesso.', CorrelationId);
```

---

## 2. Service (Regras de Negócio)

```pascal
// Inicio da operacao
TLogger.Info(Format('Service: iniciando conferencia da NF %s.', [NumeroNF]), CorrelationId);

// Registro nao encontrado
TLogger.Aviso(Format('Service: produto codigo "%s" nao encontrado.', [CodigoProduto]), CorrelationId);

// Regra de negocio bloqueada (ex.: divergencia / saldo / status)
TLogger.Aviso(Format('Service: conferencia %d ja finalizada; alteracao bloqueada.', [IdConferencia]), CorrelationId);

// Divergencia detectada
TLogger.Aviso(Format('Service: divergencia no item %s (esperado=%.2f, conferido=%.2f).',
  [CodigoProduto, QtdEsperada, QtdConferida]), CorrelationId);

// Conclusao da operacao
TLogger.Info(Format('Service: conferencia %d concluida pelo usuario %s.', [IdConferencia, Usuario]), CorrelationId);
```

---

## 3. Repository (Banco de Dados / ZeosLib)

```pascal
// Antes de executar query importante (Debug)
TLogger.Debug(Format('Repository: buscando produto codigo="%s".', [Codigo]), CorrelationId);

// Registro encontrado / quantidade retornada
TLogger.Debug(Format('Repository: %d registro(s) retornado(s).', [Query.RecordCount]), CorrelationId);

// Registro nao encontrado no banco
TLogger.Aviso(Format('Repository: registro id=%d nao encontrado.', [Id]), CorrelationId);

// Transacao iniciada / confirmada / desfeita
TLogger.Debug('Repository: iniciando transacao no SQL Server.', CorrelationId);
TLogger.Info('Repository: transacao confirmada (Commit).', CorrelationId);
TLogger.Aviso('Repository: transacao desfeita (Rollback).', CorrelationId);

// Tratamento de erro em SQL
try
  // ... Query.Open ou Query.ExecSQL ...
except
  on E: Exception do
  begin
    TLogger.Erro('Repository: falha ao executar consulta SQL: ' + E.Message, CorrelationId);
    raise;
  end;
end;
```

---

## 4. Autenticação / Permissões

```pascal
// Tentativa de login (NUNCA logar a senha!)
TLogger.Info(Format('Auth: tentativa de login para usuario "%s".', [Usuario]), CorrelationId);

// Login aprovado
TLogger.Info(Format('Auth: login realizado com sucesso para "%s".', [Usuario]), CorrelationId);

// Credenciais invalidas
TLogger.Aviso(Format('Auth: senha invalida ou usuario inativo ("%s").', [Usuario]), CorrelationId);

// Acesso negado por permissao
TLogger.Aviso(Format('Permissao: usuario "%s" sem acesso ao recurso.', [Usuario]), CorrelationId);
```

---

## 5. Medição de tempo (Performance)

```pascal
var
  InicioTick: QWord;
begin
  InicioTick := GetTickCount64;
  // ... processamento ou consulta pesada ...
  TLogger.Debug(Format('Operacao concluida em %d ms.', [GetTickCount64 - InicioTick]), CorrelationId);
end;
```

---

## Boas práticas
- **Nunca logar** senhas, tokens JWT ou dados sensíveis de conexão.
- Use `TLogger.Debug` para detalhes técnicos (só aparece quando `[LOG] NIVEL=DEBUG`).
- Use `TLogger.Info` para marcos importantes do fluxo.
- Use `TLogger.Aviso` para validações de negócio (item não encontrado, regra negada, etc.).
- Use `TLogger.Erro` para exceções reais (`try..except`).
