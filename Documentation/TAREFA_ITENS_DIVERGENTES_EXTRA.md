# Tratamento de Produtos Extras (Não Listados na NF) na Finalização da Conferência

## 1. Problema Atual
Atualmente, em `Services/uConferenciaService.pas`, o método `VerificarDivergenciaItensAppEERP` percorre apenas os itens que já existem na nota fiscal (`AConferenciaItens`):

- **Produto faltando da nota (`not Encontrou`):** funciona corretamente — grava `QUANTIDADE_CONFERIDA = 0`, marca o item como `DIVERGENTE` e finaliza o cabeçalho `CONFERENCIA_NF` como `DIVERGENTE`.
- **Produto extra enviado pelo app (que não estava na nota):** não é verificado. Se o app enviar todos os itens da nota com as quantidades corretas + 1 produto que não pertencia à nota, a conferência acaba sendo finalizada como `CONFERIDA`.

---

## 2. Comportamento Esperado
Quando o app enviar na finalização (`POST /api/v1/conferencias/finalizar`) um item que **não pertence à nota fiscal**:

1. O cabeçalho `CONFERENCIA_NF.STATUS` deve ser finalizado como **`DIVERGENTE`**.
2. O produto extra deve ser gravado em **`CONFERENCIA_NF_ITENS`** com:
   - `QUANTIDADE_ESPERADA = 0` (indica que não constava na NF)
   - `QUANTIDADE_CONFERIDA = <quantidade enviada pelo app>`
   - `STATUS = 'DIVERGENTE'`
   - `ITEM` sequencial (`MAX(ITEM) + 1` dentro da mesma `CODIGO_CONFERENCIA`, respeitando a constraint `UQ_CONF_ITEM`).

Assim, o ERP consegue distinguir facilmente:
- **Item faltante:** `QUANTIDADE_ESPERADA > 0` e `QUANTIDADE_CONFERIDA = 0` (`STATUS = 'DIVERGENTE'`)
- **Item a mais / fora da nota:** `QUANTIDADE_ESPERADA = 0` e `QUANTIDADE_CONFERIDA > 0` (`STATUS = 'DIVERGENTE'`)

---

## 3. Onde Alterar

### Passo 1 — `Repositories/uConferenciaRepository.pas`
Adicionar o método `InserirItemDivergenteExtraConferencia` na classe `TConferenciaRepository` usando a mesma transação (`ABanco`):

```pascal
function InserirItemDivergenteExtraConferencia(
  ACodigoConferencia, ACodigoProduto: Int64;
  AQuantidadeConferida: Double;
  const ACorrelationId: string;
  ABanco: TConexaoBanco): Boolean;
```

**Lógica do método:**
1. Buscar o próximo número de item da conferência:
   ```sql
   SELECT ISNULL(MAX(ITEM), 0) + 1 AS PROX_ITEM
   FROM CONFERENCIA_NF_ITENS
   WHERE CODIGO_CONFERENCIA = :CODCONF
   ```
2. (Opcional) Buscar `NOME` e `CBARRA` na tabela `PRODUTOS` pelo `CODIGO = :CODPROD` para preencher `NOME` e `CODIGO_BARRA` no registro (se não encontrar, usar `'PRODUTO NAO LISTADO NA NF'`).
3. Inserir em `CONFERENCIA_NF_ITENS`:
   ```sql
   INSERT INTO CONFERENCIA_NF_ITENS (
     CODIGO_CONFERENCIA,
     NOME,
     ITEM,
     CODIGO_PRODUTO,
     CODIGO_BARRA,
     QUANTIDADE_ESPERADA,
     QUANTIDADE_CONFERIDA,
     STATUS
   ) VALUES (
     :CODCONF,
     :NOME,
     :ITEM,
     :CODPROD,
     :CODBARRA,
     0,
     :QTDCONF,
     'DIVERGENTE'
   )
   ```

---

### Passo 2 — `Services/uConferenciaService.pas`
Dentro de `VerificarDivergenciaItensAppEERP`, **após** o loop principal sobre `AConferenciaItens`, adicionar um segundo loop sobre `AItensApp` para detectar itens que não deram match com nenhum item da nota:

```pascal
  // Verifica se o app enviou algum produto que nao pertence a nota
  for J := 0 to High(AItensApp) do
  begin
    PertenceANota := False;

    for I := 0 to AConferenciaItens.Count - 1 do
    begin
      ItemBanco := TConferenciaItemModel(AConferenciaItens[I]);
      if ((AItensApp[J].CodigoItem > 0) and (AItensApp[J].CodigoItem = ItemBanco.Codigo)) or
         ((AItensApp[J].Item > 0) and (AItensApp[J].Item = ItemBanco.Item)) or
         ((AItensApp[J].CodigoProduto > 0) and (AItensApp[J].CodigoProduto = ItemBanco.CodigoProduto)) then
      begin
        PertenceANota := True;
        Break;
      end;
    end;

    if not PertenceANota then
    begin
      if not FRepository.InserirItemDivergenteExtraConferencia(
        ACodigoConferencia,
        AItensApp[J].CodigoProduto,
        AItensApp[J].QuantidadeConferida,
        ACorrelationId,
        ABanco) then
        raise Exception.CreateFmt(
          'Nao foi possivel registrar item divergente extra (produto=%d) na conferencia %d.',
          [AItensApp[J].CodigoProduto, ACodigoConferencia]);

      Result := True;
    end;
  end;
```

*(Dica: caso o app possa enviar o mesmo produto extra quebrado em duas leituras no mesmo array, vale agrupar ou somar antes de inserir para não duplicar linha com `QUANTIDADE_ESPERADA = 0`.)*

---

## 4. Checklist de Testes Após Implementar
1. **Todos os itens certos + 1 produto extra:**
   - Resposta da API deve retornar `status: "DIVERGENTE"`.
   - Banco deve ter o produto extra em `CONFERENCIA_NF_ITENS` com `QUANTIDADE_ESPERADA = 0`, `QUANTIDADE_CONFERIDA > 0`, `STATUS = 'DIVERGENTE'`.
2. **Item faltando + 1 produto extra:**
   - Resposta `status: "DIVERGENTE"`.
   - Item faltante com `QUANTIDADE_CONFERIDA = 0` e `STATUS = 'DIVERGENTE'`; item extra com `QUANTIDADE_ESPERADA = 0` e `STATUS = 'DIVERGENTE'`.
3. **Todos os itens exatos, sem extras:**
   - Resposta `status: "CONFERIDA"`.
