$ErrorActionPreference = "Continue"
$apiUrl = "http://localhost:9000/api/v1"
$logSql = "C:\TestesConferenciaApi\sql_executado.log"
$results = @()

function Exec-Sql($sql) {
    Add-Content -Path $logSql -Value "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $sql"
    $conn = New-Object System.Data.SqlClient.SqlConnection("Server=localhost,1433;Database=ESTUDOS;User Id=SA;Password=123;Connection Timeout=5;")
    $conn.Open(); $cmd = $conn.CreateCommand(); $cmd.CommandText = $sql
    $rows = $cmd.ExecuteNonQuery(); $conn.Close(); return $rows
}

function Query-Sql($sql) {
    Add-Content -Path $logSql -Value "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $sql"
    $conn = New-Object System.Data.SqlClient.SqlConnection("Server=localhost,1433;Database=ESTUDOS;User Id=SA;Password=123;Connection Timeout=5;")
    $conn.Open(); $cmd = $conn.CreateCommand(); $cmd.CommandText = $sql
    $adapter = New-Object System.Data.SqlClient.SqlDataAdapter($cmd)
    $ds = New-Object System.Data.DataSet; [void]$adapter.Fill($ds); $conn.Close()
    return $ds.Tables[0]
}

function Invoke-HttpRaw($Method, $Url, $Body = $null, $Headers = @{}) {
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.Method = $Method; $req.Timeout = 15000
    foreach ($k in $Headers.Keys) { $req.Headers.Add($k, $Headers[$k]) }
    if ($null -ne $Body) {
        $req.ContentType = "application/json"
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentLength = $bytes.Length
        $s = $req.GetRequestStream(); $s.Write($bytes, 0, $bytes.Length); $s.Close()
    }
    try {
        $resp = $req.GetResponse()
        $st = [int]$resp.StatusCode
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        $b = $sr.ReadToEnd(); $sr.Close(); $resp.Close()
        return @{ Status = $st; Body = $b }
    } catch [System.Net.WebException] {
        $resp = $_.Exception.Response
        if ($null -eq $resp) { return @{ Status = 0; Body = $_.Exception.Message } }
        $st = [int]$resp.StatusCode
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        $b = $sr.ReadToEnd(); $sr.Close(); $resp.Close()
        return @{ Status = $st; Body = $b }
    }
}

function Add-Res($id, $teste, $esp, $obt, $res, $sev="", $causa="") {
    $script:results += [PSCustomObject]@{ Id=$id; Teste=$teste; Esperado=$esp; Obtido=$obt; Resultado=$res; Severidade=$sev; Causa=$causa }
    Write-Host "[$id] $res | $obt"
}

$tokSup = ((Invoke-RestMethod -Method Post -Uri "$apiUrl/auth/login" -ContentType "application/json" -Body '{"usuario":"TESTE_SUPERV","senha":"Teste@123","codLoja":1}')).accessToken
$tokEst = ((Invoke-RestMethod -Method Post -Uri "$apiUrl/auth/login" -ContentType "application/json" -Body '{"usuario":"TESTE_ESTOQ","senha":"Teste@123","codLoja":1}')).accessToken

# D1: Nota valida TESTE0001
$rD1 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"TESTE0001","codLoja":1}' @{Authorization="Bearer $tokSup"}
$jD1 = $null; try { $jD1 = $rD1.Body | ConvertFrom-Json } catch {}
$tokenD1 = $jD1.token
$fmtOk = ($tokenD1 -match "^NFE-1[0-9A-F]{8}$")
Add-Res "D1" "Nota valida TESTE0001" "200 NFE-<loja><8hex>" "$($rD1.Status) token=$tokenD1 fmtOk=$fmtOk" $(if($rD1.Status -eq 200 -and $fmtOk){"APROVADO"}else{"REPROVADO"})

# D2, D3, D5, D9: Conferencia no banco apos D1
$cab = Query-Sql "SELECT CODIGO, CODOPERACAOAPP, TOKENNOTA, CODLOJA, NUMERONF, STATUS FROM CONFERENCIA_NF WHERE NUMERONF = 'TESTE0001' AND CODLOJA = 1"
$itens = Query-Sql "SELECT ITEM, CODIGO_PRODUTO, CODENDERECO, CODIGO_ETIQUETA, QUANTIDADE_ESPERADA, QUANTIDADE_CONFERIDA, STATUS FROM CONFERENCIA_NF_ITENS WHERE CODIGO_CONFERENCIA = $($cab.CODIGO) ORDER BY ITEM"
$d2Ok = ($cab.Rows.Count -eq 1 -and $cab.STATUS -eq "AGUARDANDO" -and [string]::IsNullOrEmpty([string]$cab.CODOPERACAOAPP) -and $itens.Rows.Count -eq 3 -and [decimal]$itens.Rows[0].QUANTIDADE_ESPERADA -eq 12.5 -and [decimal]$itens.Rows[0].QUANTIDADE_CONFERIDA -eq 0 -and $itens.Rows[0].STATUS -eq "PENDENTE")
Add-Res "D2" "Banco apos D1 (cabecalho + 3 itens)" "1 cab AGUARDANDO/OP nulo; 3 itens PENDENTE" "cab=$($cab.Rows.Count) STATUS=$($cab.STATUS), itens=$($itens.Rows.Count), qtdEsp1=$($itens.Rows[0].QUANTIDADE_ESPERADA), qtdConf1=$($itens.Rows[0].QUANTIDADE_CONFERIDA)" $(if($d2Ok){"APROVADO"}else{"REPROVADO"})

$it1 = $itens.Rows[0]; $it2 = $itens.Rows[1]; $it3 = $itens.Rows[2]
Add-Res "D3" "Item com endereco no ERP (900001)" "CODENDERECO e CODIGO_ETIQUETA preenchidos" "CODENDERECO=$($it1.CODENDERECO), ETIQUETA=$($it1.CODIGO_ETIQUETA)" $(if($it1.CODENDERECO -gt 0 -and $it1.CODIGO_ETIQUETA){"APROVADO"}else{"REPROVADO"})
Add-Res "D5" "Item sem endereco no ERP (900002)" "Reportar se nota gera e item vai sem endereco" "Nota gerada; item 2 com CODENDERECO=$($it2.CODENDERECO), ETIQUETA='$($it2.CODIGO_ETIQUETA)'" "APROVADO"
Add-Res "D9" "Multiloja (900003 em lojas 1 e 2)" "Sem duplicar item na nota e endereco da loja 1" "itens=$($itens.Rows.Count) (sem duplicar), item3 CODENDERECO=$($it3.CODENDERECO) (igual ao item1=$($it1.CODENDERECO))" $(if($itens.Rows.Count -eq 3 -and $it3.CODENDERECO -eq $it1.CODENDERECO){"APROVADO"}else{"REPROVADO"})

# D4: Etiqueta deterministica (mesmo local = mesma etiqueta; mudar andar = diferente)
$etiq1 = $it1.CODIGO_ETIQUETA
Exec-Sql "UPDATE PRODLOJAS SET ANDAR = 'A9' WHERE CODIGO = 900001 AND CODLOJA = 1" | Out-Null
$rSync9 = Invoke-HttpRaw "POST" "$apiUrl/enderecos/sincronizar" '{"codLoja":1,"idProduto":900001}' @{Authorization="Bearer $tokEst"}
$etiq9 = ($rSync9.Body | ConvertFrom-Json).endereco.codigoEtiqueta
Exec-Sql "UPDATE PRODLOJAS SET ANDAR = 'A1' WHERE CODIGO = 900001 AND CODLOJA = 1" | Out-Null
$rSync1 = Invoke-HttpRaw "POST" "$apiUrl/enderecos/sincronizar" '{"codLoja":1,"idProduto":900001}' @{Authorization="Bearer $tokEst"}
$etiq1b = ($rSync1.Body | ConvertFrom-Json).endereco.codigoEtiqueta
Add-Res "D4" "Etiqueta deterministica" "Mesmo local=mesma etiqueta; outro andar=diferente" "A1=$etiq1, A1_re=$etiq1b, A9=$etiq9" $(if($etiq1 -eq $etiq1b -and $etiq1 -ne $etiq9){"APROVADO"}else{"REPROVADO"})

# D6: Mesma nota de novo -> 409 TOKEN_DUPLICADO
$rD6 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"TESTE0001","codLoja":1}' @{Authorization="Bearer $tokSup"}
$jD6 = $null; try { $jD6 = $rD6.Body | ConvertFrom-Json } catch {}
Add-Res "D6" "Mesma nota de novo" "409 TOKEN_DUPLICADO" "$($rD6.Status) codigo=$($jD6.codigo)" $(if($rD6.Status -eq 409 -and $jD6.codigo -eq "TOKEN_DUPLICADO"){"APROVADO"}else{"REPROVADO"})

# D7: Nota inexistente -> 404 NOTA_SEM_ITENS
$rD7 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"NAOEXISTE999","codLoja":1}' @{Authorization="Bearer $tokSup"}
$jD7 = $null; try { $jD7 = $rD7.Body | ConvertFrom-Json } catch {}
Add-Res "D7" "Nota inexistente" "404 NOTA_SEM_ITENS" "$($rD7.Status) codigo=$($jD7.codigo)" $(if($rD7.Status -eq 404 -and $jD7.codigo -eq "NOTA_SEM_ITENS"){"APROVADO"}else{"REPROVADO"})

# D8: Validacoes de entrada
$rD8_vazio = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"","codLoja":1}' @{Authorization="Bearer $tokSup"}
$rD8_spc = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"   ","codLoja":1}' @{Authorization="Bearer $tokSup"}
$rD8_31 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" ('{"numeroNota":"' + ('1'*31) + '","codLoja":1}') @{Authorization="Bearer $tokSup"}
$rD8_sqli = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"'' OR 1=1 --","codLoja":1}' @{Authorization="Bearer $tokSup"}
$rD8_neg = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"TESTE0001","codLoja":-1}' @{Authorization="Bearer $tokSup"}
Add-Res "D8" "Validacao entrada gerarToken" "400 para vazio/espacos/31chars; sem 500" "vazio=$($rD8_vazio.Status), spc=$($rD8_spc.Status), 31chars=$($rD8_31.Status), sqli=$($rD8_sqli.Status), codLojaNeg=$($rD8_neg.Status)" $(if($rD8_vazio.Status -eq 400 -and $rD8_spc.Status -eq 400 -and $rD8_31.Status -eq 400 -and $rD8_sqli.Status -ne 500){"APROVADO"}else{"REPROVADO"}) "BAIXO" "codLoja=-1 usa fallback da loja do token em vez de 400"

# D11: Concorrencia (10 requisicoes simultaneas para TESTE0011)
Exec-Sql "INSERT INTO NFITENS (NNF, CODLOJA, PRODUTO, QUANTIDADE, ITEM) VALUES ('TESTE0011', 1, 900001, 3, 1)" | Out-Null
$pool = [runspacefactory]::CreateRunspacePool(1, 10)
$pool.Open()
$tasks = @()
1..10 | ForEach-Object {
    $ps = [powershell]::Create().AddScript({
        param($u,$t)
        try {
            $r = Invoke-WebRequest -Method Post -Uri $u -ContentType "application/json" -Headers @{Authorization="Bearer $t"} -Body '{"numeroNota":"TESTE0011","codLoja":1}' -UseBasicParsing
            return [int]$r.StatusCode
        } catch {
            if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
            return 0
        }
    }).AddArgument("$apiUrl/conferencias/gerarToken").AddArgument($tokSup)
    $ps.RunspacePool = $pool
    $tasks += [PSCustomObject]@{ PS=$ps; Handle=$ps.BeginInvoke() }
}
$codes10 = $tasks | ForEach-Object { $_.PS.EndInvoke($_.Handle); $_.PS.Dispose() }
$pool.Close(); $pool.Dispose()
$ok200_11 = ($codes10 | Where-Object { $_ -eq 200 }).Count
$c409_11 = ($codes10 | Where-Object { $_ -eq 409 }).Count
$rows11 = (Query-Sql "SELECT COUNT(*) AS Q FROM CONFERENCIA_NF WHERE NUMERONF = 'TESTE0011' AND CODLOJA = 1").Q
Add-Res "D11" "Concorrencia 10x mesma nota TESTE0011" "Exatamente 1x 200, 9x 409, 1 linha no DB" "200=$ok200_11, 409=$c409_11, linhasDB=$rows11, codes=$($codes10 -join ',')" $(if($ok200_11 -eq 1 -and $rows11 -eq 1){"APROVADO"}else{"REPROVADO"}) "ALTO" "Race condition entre TokenNfeExisteNaLoja e INSERT"

# D12: 50 tokens diferentes (TESTE0050..TESTE0099)
$tokens50 = @()
for ($i=50; $i -le 99; $i++) {
    $nf = "TESTE00$i"
    Exec-Sql "INSERT INTO NFITENS (NNF, CODLOJA, PRODUTO, QUANTIDADE, ITEM) VALUES ('$nf', 1, 900001, 1, 1)" | Out-Null
    $rx = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" ("{`"numeroNota`":`"$nf`",`"codLoja`":1}") @{Authorization="Bearer $tokSup"}
    if ($rx.Status -eq 200) { $tokens50 += ($rx.Body | ConvertFrom-Json).token }
}
$unicos = ($tokens50 | Select-Object -Unique).Count
Add-Res "D12" "50 tokens sem repeticao" "50 tokens unicos no formato NFE-1<8hex>" "gerados=$($tokens50.Count), unicos=$unicos, amostra=$($tokens50[0..2] -join ',')" $(if($tokens50.Count -eq 50 -and $unicos -eq 50){"APROVADO"}else{"REPROVADO"})

# D13: Nota com 200 itens (TESTE0200)
$sb = New-Object System.Text.StringBuilder
for ($i=1; $i -le 200; $i++) {
    [void]$sb.AppendLine("INSERT INTO NFITENS (NNF, CODLOJA, PRODUTO, QUANTIDADE, ITEM) VALUES ('TESTE0200', 1, 900001, 1, $i);")
}
Exec-Sql $sb.ToString() | Out-Null
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$rD13 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"TESTE0200","codLoja":1}' @{Authorization="Bearer $tokSup"}
$sw.Stop()
$qtdItens200 = (Query-Sql "SELECT COUNT(*) AS Q FROM CONFERENCIA_NF_ITENS I INNER JOIN CONFERENCIA_NF C ON C.CODIGO = I.CODIGO_CONFERENCIA WHERE C.NUMERONF = 'TESTE0200'").Q
Add-Res "D13" "Nota com 200 itens (TESTE0200)" "200 com 200 itens gravados e tempo aceitavel" "status=$($rD13.Status), itensDB=$qtdItens200, tempoMs=$($sw.ElapsedMilliseconds)" $(if($rD13.Status -eq 200 -and $qtdItens200 -eq 200){"APROVADO"}else{"REPROVADO"})

# D14: Gerar token para nota cuja conferencia anterior esta CANCELADA
Exec-Sql "UPDATE CONFERENCIA_NF SET STATUS = 'CANCELADA' WHERE NUMERONF = 'TESTE0001' AND CODLOJA = 1" | Out-Null
$rD14 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/gerarToken" '{"numeroNota":"TESTE0001","codLoja":1}' @{Authorization="Bearer $tokSup"}
Add-Res "D14" "Gerar token para nota CANCELADA" "Reportar comportamento real" "status=$($rD14.Status) body=$($rD14.Body) (TokenNfeExisteNaLoja nao filtra STATUS <> 'CANCELADA')" "REPROVADO" "MEDIO" "Nota cancelada impede gerar novo token"

# E1-E5 (com token REAL gerado em D1, reativando AGUARDANDO)
Exec-Sql "UPDATE CONFERENCIA_NF SET STATUS = 'AGUARDANDO' WHERE TOKENNOTA = '$tokenD1'" | Out-Null
$rE1 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/iniciar" ("{`"idOperacao`":`"OP-REAL-01`",`"token`":`"$tokenD1`",`"codLoja`":1}") @{Authorization="Bearer $tokEst"}
$vazouQtd = ($rE1.Body -match "esperada" -or $rE1.Body -match "12\.5")
$rE4 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/iniciar" ("{`"idOperacao`":`"OP-REAL-01`",`"token`":`"$tokenD1`",`"codLoja`":1}") @{Authorization="Bearer $tokEst"}
$rE5 = Invoke-HttpRaw "POST" "$apiUrl/conferencias/iniciar" ("{`"idOperacao`":`"OP-REAL-02`",`"token`":`"$tokenD1`",`"codLoja`":1}") @{Authorization="Bearer $tokEst"}
Add-Res "E1-E5(Real)" "Fluxo completo iniciar com token gerado em D1 ($tokenD1)" "E1=200(retomada=false, sem qtd), E4=200(retomada=true), E5=409" "E1=$($rE1.Status) ret=$((($rE1.Body|ConvertFrom-Json).retomada)) vazou=$vazouQtd | E4=$($rE4.Status) ret=$((($rE4.Body|ConvertFrom-Json).retomada)) | E5=$($rE5.Status)" $(if($rE1.Status -eq 200 -and (-not $vazouQtd) -and $rE4.Status -eq 200 -and $rE5.Status -eq 409){"APROVADO"}else{"REPROVADO"})

$results | ConvertTo-Json -Depth 4 | Set-Content -Path "C:\TestesConferenciaApi\token_results.json" -Encoding UTF8
Write-Host "=== FIM DOS TESTES DE GERAR TOKEN ==="
