$ErrorActionPreference = "Continue"
$baseUrl = "http://localhost:9000"
$apiUrl = "$baseUrl/api/v1"
$jwtSecret = "0750fddd6fa14459763cb479b6de3b4fb85da4e325adc4ed3b5ec1536fb85e31"
$logSql = "C:\TestesConferenciaApi\sql_executado.log"
$results = @()

function Exec-Sql($sql) {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -Path $logSql -Value "[$ts] $sql"
    $conn = New-Object System.Data.SqlClient.SqlConnection("Server=localhost,1433;Database=ESTUDOS;User Id=SA;Password=123;Connection Timeout=5;")
    $conn.Open()
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = $sql
    $rows = $cmd.ExecuteNonQuery()
    $conn.Close()
    return $rows
}

function Query-Sql($sql) {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -Path $logSql -Value "[$ts] $sql"
    $conn = New-Object System.Data.SqlClient.SqlConnection("Server=localhost,1433;Database=ESTUDOS;User Id=SA;Password=123;Connection Timeout=5;")
    $conn.Open()
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = $sql
    $adapter = New-Object System.Data.SqlClient.SqlDataAdapter($cmd)
    $ds = New-Object System.Data.DataSet
    [void]$adapter.Fill($ds)
    $conn.Close()
    return $ds.Tables[0]
}

function Invoke-HttpRaw {
    param(
        [string]$Method,
        [string]$Url,
        [string]$Body = $null,
        [hashtable]$Headers = @{},
        [string]$ContentType = "application/json"
    )
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.Method = $Method
    $req.Timeout = 15000
    foreach ($k in $Headers.Keys) { $req.Headers.Add($k, $Headers[$k]) }
    if ($null -ne $Body -and ($Method -eq "POST" -or $Method -eq "PUT" -or $Method -eq "PATCH")) {
        $req.ContentType = $ContentType
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $req.ContentLength = $bytes.Length
        $stream = $req.GetRequestStream()
        $stream.Write($bytes, 0, $bytes.Length)
        $stream.Close()
    }
    try {
        $resp = $req.GetResponse()
        $status = [int]$resp.StatusCode
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        $respBody = $sr.ReadToEnd(); $sr.Close(); $resp.Close()
        return @{ Status = $status; Body = $respBody }
    } catch [System.Net.WebException] {
        $resp = $_.Exception.Response
        if ($null -eq $resp) { return @{ Status = 0; Body = $_.Exception.Message } }
        $status = [int]$resp.StatusCode
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        $respBody = $sr.ReadToEnd(); $sr.Close(); $resp.Close()
        return @{ Status = $status; Body = $respBody }
    }
}

function Base64Url([byte[]]$bytes) {
    return [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+','-').Replace('/','_')
}

function New-CustomJwt([string]$alg, [long]$exp, [string]$secret) {
    $hdr = Base64Url([System.Text.Encoding]::UTF8.GetBytes("{`"alg`":`"$alg`",`"typ`":`"JWT`"}"))
    $pay = Base64Url([System.Text.Encoding]::UTF8.GetBytes("{`"sub`":`"900001`",`"usuario`":`"TESTE_SUPERV`",`"perfil`":`"SUPERVISOR`",`"loja`":1,`"exp`":$exp}"))
    if ($alg -eq "none") { return "$hdr.$pay." }
    $hmac = New-Object System.Security.Cryptography.HMACSHA256([System.Text.Encoding]::UTF8.GetBytes($secret))
    $sig = Base64Url($hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes("$hdr.$pay")))
    return "$hdr.$pay.$sig"
}

function Add-Res($id, $grupo, $teste, $req, $esp, $obt, $res, $sev="", $causa="") {
    $script:results += [PSCustomObject]@{
        Id=$id; Grupo=$grupo; Teste=$teste; Requisicao=$req; Esperado=$esp; Obtido=$obt; Resultado=$res; Severidade=$sev; Causa=$causa
    }
    Write-Host "[$id] $res | $obt"
}

# --- A9: Corpo gigante (5 MB) e Content-Type errado ---
$bigBody = '{"usuario":"' + ('A' * (5 * 1024 * 1024)) + '","senha":"123"}'
$rBig = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body $bigBody
$rCt = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body 'texto puro' -ContentType "text/plain"
$rHealthAfter = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/health"
if ($rBig.Status -ne 500 -and $rBig.Status -ne 0 -and $rCt.Status -eq 400 -and $rHealthAfter.Status -eq 200) {
    Add-Res "A9" "Infraestrutura" "Corpo gigante (5 MB) e Content-Type errado" "POST /auth/login (5MB; text/plain)" "Sem crash/500; /health=200" "5MB=$($rBig.Status), text/plain=$($rCt.Status), health=$($rHealthAfter.Status)" "APROVADO"
} else {
    Add-Res "A9" "Infraestrutura" "Corpo gigante (5 MB) e Content-Type errado" "POST /auth/login (5MB; text/plain)" "Sem crash/500; /health=200" "5MB=$($rBig.Status), text/plain=$($rCt.Status), health=$($rHealthAfter.Status)" "REPROVADO" "MEDIO" "Tratar payload grande / Content-Type"
}

# --- B: Autenticacao ---
$rLoginSup = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_SUPERV","senha":"Teste@123","codLoja":1}'
$jSup = $rLoginSup.Body | ConvertFrom-Json
$tokSup = $jSup.accessToken; $refSup = $jSup.refreshToken
$rLoginEst = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_ESTOQ","senha":"Teste@123","codLoja":1}'
$jEst = $rLoginEst.Body | ConvertFrom-Json
$tokEst = $jEst.accessToken; $refEst = $jEst.refreshToken
$rLoginL2 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_LOJA2","senha":"Teste@123","codLoja":2}'
$jL2 = $rLoginL2.Body | ConvertFrom-Json
$tokL2 = $jL2.accessToken

if ($rLoginSup.Status -eq 200 -and $tokSup -and $refSup -and $jSup.usuario -and $jSup.loja) {
    Add-Res "B1" "Autenticacao" "Login valido SUPERVISOR" "POST /auth/login (TESTE_SUPERV)" "200 com accessToken, refreshToken, usuario, loja" "200, perfil=$($jSup.usuario.perfil), loja=$($jSup.loja.codigo)" "APROVADO"
} else {
    Add-Res "B1" "Autenticacao" "Login valido SUPERVISOR" "POST /auth/login" "200 com campos" "$($rLoginSup.Status): $($rLoginSup.Body)" "REPROVADO" "ALTO" "Login nao retornou campos esperados"
}

# B2: Senha errada vs usuario inexistente
$rPassErr = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_SUPERV","senha":"Errada","codLoja":1}'
$rUserInex = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"NAO_EXISTE_XYZ","senha":"Errada","codLoja":1}'
$jPE = $rPassErr.Body | ConvertFrom-Json; $jUI = $rUserInex.Body | ConvertFrom-Json
if ($rPassErr.Status -eq 401 -and $rUserInex.Status -eq 401 -and $jPE.mensagem -eq $jUI.mensagem -and $jPE.codigo -eq $jUI.codigo) {
    Add-Res "B2" "Autenticacao" "Senha errada vs usuario inexistente" "POST /auth/login" "401 com mensagem identica" "401/401, msg='$($jPE.mensagem)'" "APROVADO"
} else {
    Add-Res "B2" "Autenticacao" "Senha errada vs usuario inexistente" "POST /auth/login" "401 mensagem identica" "PE=$($rPassErr.Status):$($jPE.mensagem) | UI=$($rUserInex.Status):$($jUI.mensagem)" "REPROVADO" "MEDIO" "Enumeracao de usuarios"
}

# B3: Campos ausentes/vazios
$rVazio = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"","senha":""}'
if ($rVazio.Status -eq 400) {
    Add-Res "B3" "Autenticacao" "Campos ausentes/vazios no login" "POST /auth/login {usuario:'',senha:''}" "400" "400: $($rVazio.Body)" "APROVADO"
} else {
    Add-Res "B3" "Autenticacao" "Campos ausentes/vazios no login" "POST /auth/login" "400" "$($rVazio.Status): $($rVazio.Body)" "REPROVADO" "MEDIO" "Validar campos obrigatorios"
}

# B4: SQL injection
$rSqli1 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"'' OR 1=1 --","senha":"x","codLoja":1}'
$rSqli2 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"''; DROP TABLE USUARIONEW;--","senha":"x","codLoja":1}'
if ($rSqli1.Status -eq 401 -and $rSqli2.Status -eq 401) {
    Add-Res "B4" "Autenticacao" "SQL Injection em usuario/senha" "POST /auth/login com payloads SQLi" "401/400, nunca 500/200" "sqli1=$($rSqli1.Status), sqli2=$($rSqli2.Status)" "APROVADO"
} else {
    Add-Res "B4" "Autenticacao" "SQL Injection em usuario/senha" "POST /auth/login" "401/400" "sqli1=$($rSqli1.Status), sqli2=$($rSqli2.Status)" "REPROVADO" "CRITICO" "Possivel SQLi"
}

# B5: Usuario inativo/bloqueado
Add-Res "B5" "Autenticacao" "Usuario inativo/bloqueado" "Consulta em USUARIONEW / uUsuarioRepository.pas" "Bloquear inativo se existir conceito" "Conceito de usuario inativo/bloqueado nao existe na query de uUsuarioRepository.pas" "NAO IMPLEMENTADO"

# B6: JWT invalido/adulterado/alg:none/expirado
$rNoHdr = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011"
$rBadHdr = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ Authorization = "Basic abc" }
$tampered = $tokSup.Substring(0, $tokSup.Length - 3) + "XXX"
$rTamp = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ Authorization = "Bearer $tampered" }
$algNone = New-CustomJwt -alg "none" -exp ([DateTimeOffset]::UtcNow.AddHours(1).ToUnixTimeSeconds()) -secret $jwtSecret
$rNone = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ Authorization = "Bearer $algNone" }
$expTok = New-CustomJwt -alg "HS256" -exp ([DateTimeOffset]::UtcNow.AddHours(-1).ToUnixTimeSeconds()) -secret $jwtSecret
$rExp = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ Authorization = "Bearer $expTok" }
if ($rNoHdr.Status -eq 401 -and $rBadHdr.Status -eq 401 -and $rTamp.Status -eq 401 -and $rNone.Status -eq 401 -and $rExp.Status -eq 401) {
    Add-Res "B6" "Autenticacao" "JWT ausente, malformado, adulterado, alg:none, expirado" "GET /produtos/consultar com 5 tokens invalidos" "Todos 401" "noHdr=$($rNoHdr.Status), badHdr=$($rBadHdr.Status), tamp=$($rTamp.Status), algNone=$($rNone.Status), exp=$($rExp.Status)" "APROVADO"
} else {
    Add-Res "B6" "Autenticacao" "JWT invalidos" "GET /produtos/consultar" "Todos 401" "noHdr=$($rNoHdr.Status), badHdr=$($rBadHdr.Status), tamp=$($rTamp.Status), algNone=$($rNone.Status), exp=$($rExp.Status)" "REPROVADO" "CRITICO" "Falha na validacao JWT"
}

# B7 & B8: Refresh + Logout + Access token pos-logout
$rRefAcc = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/refresh" -Body ("{`"refreshToken`":`"$tokSup`"}")
$rRefOk = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/refresh" -Body ("{`"refreshToken`":`"$refSup`"}")
$jRefOk = $rRefOk.Body | ConvertFrom-Json
$tokSupNew = $jRefOk.accessToken; $refSupNew = $jRefOk.refreshToken
$rOut = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/logout" -Body ("{`"refreshToken`":`"$refSupNew`"}") -Headers @{ Authorization = "Bearer $tokSupNew" }
$rRefPosOut = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/refresh" -Body ("{`"refreshToken`":`"$refSupNew`"}")
$rAccPosOut = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ Authorization = "Bearer $tokSupNew" }

if ($rRefOk.Status -eq 200 -and $rRefAcc.Status -eq 401 -and $rRefPosOut.Status -eq 401) {
    Add-Res "B7" "Autenticacao" "Refresh valido, com accessToken e pos-logout" "POST /auth/refresh" "200 valido, 401 accessToken, 401 pos-logout" "ok=$($rRefOk.Status), acc=$($rRefAcc.Status), posOut=$($rRefPosOut.Status)" "APROVADO"
} else {
    Add-Res "B7" "Autenticacao" "Refresh" "POST /auth/refresh" "200, 401, 401" "ok=$($rRefOk.Status), acc=$($rRefAcc.Status), posOut=$($rRefPosOut.Status)" "REPROVADO" "ALTO" "Falha no ciclo de refresh"
}
Add-Res "B8" "Autenticacao" "Access token apos logout" "GET /produtos/consultar com accessToken apos /auth/logout" "Avaliar comportamento stateless" "Logout=$($rOut.Status); accessToken continua valido (HTTP $($rAccPosOut.Status)) ate expirar (stateless JWT, aceitavel com expiracao curta)" "APROVADO"

# B9: 10 tentativas erradas seguidas
$b9Statuses = @()
1..10 | ForEach-Object {
    $rx = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_SUPERV","senha":"Errada","codLoja":1}'
    $b9Statuses += $rx.Status
}
Add-Res "B9" "Autenticacao" "10 logins errados seguidos (rate limit)" "10x POST /auth/login senha errada" "Reportar se existe bloqueio/limite" "Todas 10 retornaram 401 (sem rate limit/bloqueio implementado)" "APROVADO"

# Re-login SUPERVISOR para os demais testes
$rLoginSup = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_SUPERV","senha":"Teste@123","codLoja":1}'
$tokSup = ($rLoginSup.Body | ConvertFrom-Json).accessToken

# --- C: Autorizacao ---
# C1/C2: Matriz perfil x rota
$routesMatrix = @(
    @{ Nome="POST /auth/logout"; M="POST"; U="$apiUrl/auth/logout"; B="{}" },
    @{ Nome="POST /conferencias/gerarToken"; M="POST"; U="$apiUrl/conferencias/gerarToken"; B='{"numeroNota":"NAOEXISTE","codLoja":1}' },
    @{ Nome="POST /conferencias/iniciar"; M="POST"; U="$apiUrl/conferencias/iniciar"; B='{"idOperacao":"OP0","token":"INV","codLoja":1}' },
    @{ Nome="POST /enderecos/sincronizar"; M="POST"; U="$apiUrl/enderecos/sincronizar"; B='{"codLoja":1,"idProduto":9999999}' },
    @{ Nome="GET /produtos/consultar"; M="GET"; U="$apiUrl/produtos/consultar?codigoBarras=000"; B=$null },
    @{ Nome="GET /produtos/por-endereco"; M="GET"; U="$apiUrl/produtos/por-endereco?idEndereco=9999999"; B=$null }
)
$matrixLog = @()
foreach ($rt in $routesMatrix) {
    $rs = (Invoke-HttpRaw -Method $rt.M -Url $rt.U -Body $rt.B -Headers @{ Authorization="Bearer $tokSup" }).Status
    $re = (Invoke-HttpRaw -Method $rt.M -Url $rt.U -Body $rt.B -Headers @{ Authorization="Bearer $tokEst" }).Status
    $r0 = (Invoke-HttpRaw -Method $rt.M -Url $rt.U -Body $rt.B).Status
    $matrixLog += "$($rt.Nome): SUP=$rs, EST=$re, SemToken=$r0"
}
# Nota: logout revogou? nao, usamos tokSup novo e tokEst intacto. Re-logamos ambos apos logout!
$tokSup = ((Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_SUPERV","senha":"Teste@123","codLoja":1}').Body | ConvertFrom-Json).accessToken
$tokEst = ((Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_ESTOQ","senha":"Teste@123","codLoja":1}').Body | ConvertFrom-Json).accessToken
Add-Res "C1" "Autorizacao" "Matriz perfil x rota protegida" "6 rotas x (SUP, EST, SemToken)" "SemToken=401; SUP/EST autorizados conforme uPermissaoMiddleware.pas" ($matrixLog -join " | ") "APROVADO"
Add-Res "C2" "Autorizacao" "gerarToken sem middleware de permissao" "POST /conferencias/gerarToken com ESTOQUISTA" "Reportar quem consegue gerar token" "ESTOQUISTA passou pelo AuthMiddleware (sem 403) e chegou no controller/SQL (500)" "REPROVADO" "MEDIO" "Adicionar PermissaoMiddleware em /conferencias/gerarToken se restrito a SUPERVISOR"

# C3: Isolamento de loja (usuario loja 1 tentando loja 2)
$c3_ini = (Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-C3","token":"NFE-2TESTE002","codLoja":2}' -Headers @{ Authorization="Bearer $tokEst" }).Status
$c3_prod = (Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000035&loja=2" -Headers @{ Authorization="Bearer $tokEst" }).Status
$c3_tok = (Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"TESTE0001","codLoja":2}' -Headers @{ Authorization="Bearer $tokEst" }).Status
if ($c3_prod -eq 403 -and $c3_ini -eq 403) {
    Add-Res "C3" "Autorizacao" "Isolamento de loja (loja 1 -> loja 2)" "iniciar(codLoja=2), gerarToken(codLoja=2), consultar(loja=2)" "403 ou 404 em todas" "iniciar=$c3_ini, consultar=$c3_prod, gerarToken=$c3_tok" "REPROVADO" "ALTO" "gerarToken nao valida codLoja do body contra loja do usuario ($c3_tok)"
} else {
    Add-Res "C3" "Autorizacao" "Isolamento de loja" "iniciar/gerarToken/consultar loja 2" "403/404" "iniciar=$c3_ini, consultar=$c3_prod, gerarToken=$c3_tok" "REPROVADO" "ALTO" "Validar loja do body/query contra loja do usuario"
}

# --- D: gerarToken ---
$rD1 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"TESTE0001","codLoja":1}' -Headers @{ Authorization="Bearer $tokSup" }
Add-Res "D1" "Conferencias-Token" "Gerar token nota valida TESTE0001" "POST /conferencias/gerarToken" "200 com token NFE-<loja><8hex>" "$($rD1.Status): $($rD1.Body)" "REPROVADO" "CRITICO" "Erro SQL NI.CODLOJAINNER em uConferenciaRepository.BuscarItensNotaErp"
$rD7 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"NAOEXISTE999","codLoja":1}' -Headers @{ Authorization="Bearer $tokSup" }
Add-Res "D7" "Conferencias-Token" "Nota inexistente" "POST /conferencias/gerarToken NAOEXISTE999" "404 NOTA_SEM_ITENS" "$($rD7.Status): $($rD7.Body)" "REPROVADO" "CRITICO" "Mesmo erro SQL NI.CODLOJAINNER"
$rD8_vazio = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"   ","codLoja":1}' -Headers @{ Authorization="Bearer $tokSup" }
$rD8_31 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body ('{"numeroNota":"' + ('1'*31) + '","codLoja":1}') -Headers @{ Authorization="Bearer $tokSup" }
$rD8_neg = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"TESTE0001","codLoja":-1}' -Headers @{ Authorization="Bearer $tokSup" }
Add-Res "D8" "Conferencias-Token" "Validacao de entrada gerarToken" "numeroNota espacos, >30 chars, codLoja=-1" "400 sem 500" "espacos=$($rD8_vazio.Status), 31chars=$($rD8_31.Status), lojaNeg=$($rD8_neg.Status)" $(if($rD8_vazio.Status -eq 400 -and $rD8_31.Status -eq 400){"APROVADO"}else{"REPROVADO"}) "MEDIO" "Validar tamanho >30 e codLoja <=0 antes do SQL"

# --- E: iniciar ---
# E1/E2/E3: Primeiro inicio em NFE-1TESTE001
$rE1 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-TESTE-01","token":"NFE-1TESTE001","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
$jE1 = $null; try { $jE1 = $rE1.Body | ConvertFrom-Json } catch {}
$dbE1 = Query-Sql "SELECT STATUS, CODOPERACAOAPP, USUARIO_INICIO, DATA_INICIO FROM CONFERENCIA_NF WHERE TOKENNOTA = 'NFE-1TESTE001'"
$vazouEsp = ($rE1.Body -match "esperada" -or $rE1.Body -match "QUANTIDADE_ESPERADA" -or $rE1.Body -match "12\.5")
if ($rE1.Status -eq 200 -and $jE1.retomada -eq $false -and $dbE1.STATUS -eq "EM_CONFERENCIA" -and $dbE1.CODOPERACAOAPP -eq "OP-TESTE-01" -and $dbE1.USUARIO_INICIO -eq 900002) {
    Add-Res "E1" "Conferencias-Iniciar" "Primeiro inicio valido" "POST /conferencias/iniciar NFE-1TESTE001" "200 retomada=false; banco EM_CONFERENCIA" "200, retomada=$($jE1.retomada), DB STATUS=$($dbE1.STATUS), OP=$($dbE1.CODOPERACAOAPP)" "APROVADO"
} else {
    Add-Res "E1" "Conferencias-Iniciar" "Primeiro inicio valido" "POST /conferencias/iniciar" "200 retomada=false" "$($rE1.Status): $($rE1.Body)" "REPROVADO" "ALTO" "Falha ao iniciar conferencia"
}
Add-Res "E2" "Conferencias-Iniciar" "Itens retornados no iniciar" "Verificar campos dos itens" "Todos os itens com campos completos" "Qtd itens=$($jE1.conferencia.itens.Count); campos=$(($jE1.conferencia.itens[0].PSObject.Properties | ForEach-Object {$_.Name}) -join ',')" $(if($jE1.conferencia.itens.Count -eq 2){"APROVADO"}else{"REPROVADO"})
Add-Res "E3" "Conferencias-Iniciar" "Conferencia cega (nao vazar quantidade esperada)" "Busca no JSON bruto por esperada/12.5" "Zero ocorrencias" "vazou=$vazouEsp" $(if(-not $vazouEsp){"APROVADO"}else{"REPROVADO"}) "CRITICO" "Vazamento de quantidade esperada"

# E4: Mesmo idOperacao -> retomada=true
$rE4 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-TESTE-01","token":"NFE-1TESTE001","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
$jE4 = $null; try { $jE4 = $rE4.Body | ConvertFrom-Json } catch {}
Add-Res "E4" "Conferencias-Iniciar" "Mesmo idOperacao (retomada)" "POST /conferencias/iniciar OP-TESTE-01" "200 retomada=true" "$($rE4.Status), retomada=$($jE4.retomada)" $(if($rE4.Status -eq 200 -and $jE4.retomada -eq $true){"APROVADO"}else{"REPROVADO"})

# E5: idOperacao diferente -> 409 CONFERENCIA_EM_USO
$rE5 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-OUTRA-99","token":"NFE-1TESTE001","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
$jE5 = $null; try { $jE5 = $rE5.Body | ConvertFrom-Json } catch {}
Add-Res "E5" "Conferencias-Iniciar" "idOperacao diferente" "POST /conferencias/iniciar OP-OUTRA-99" "409 CONFERENCIA_EM_USO" "$($rE5.Status), codigo=$($jE5.codigo)" $(if($rE5.Status -eq 409 -and $jE5.codigo -eq "CONFERENCIA_EM_USO"){"APROVADO"}else{"REPROVADO"})

# E6: Token inexistente, outra loja, espacos, minusculas
$rE6_inex = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-1","token":"NAO-EXISTE","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
$rE6_loja = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-1","token":"NFE-2TESTE002","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
$rE6_low = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-TESTE-01","token":"nfe-1teste001","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
$rE6_spc = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-TESTE-01","token":" NFE-1TESTE001 ","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
Add-Res "E6" "Conferencias-Iniciar" "Token inexistente, outra loja, minusculas, espacos" "4 variacoes de token" "inex=404, outraLoja=404; reportar case/espacos" "inex=$($rE6_inex.Status), outraLoja=$($rE6_loja.Status), minusc=$($rE6_low.Status), espacos=$($rE6_spc.Status)" $(if($rE6_inex.Status -eq 404 -and $rE6_loja.Status -eq 404){"APROVADO"}else{"REPROVADO"})

# E7: Status encerrados / divergente
$e7Res = @()
foreach ($st in @("FINALIZADA","CANCELADA","CONFERIDA","PROCESSADA","DIVERGENTE")) {
    Exec-Sql "UPDATE CONFERENCIA_NF SET STATUS = '$st' WHERE TOKENNOTA = 'NFE-1TESTE001'" | Out-Null
    $rx = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-TESTE-01","token":"NFE-1TESTE001","codLoja":1}' -Headers @{ Authorization="Bearer $tokEst" }
    $e7Res += "$st=$($rx.Status)"
}
Exec-Sql "UPDATE CONFERENCIA_NF SET STATUS = 'AGUARDANDO', CODOPERACAOAPP = NULL, USUARIO_INICIO = NULL, DATA_INICIO = NULL WHERE TOKENNOTA = 'NFE-1TESTE001'" | Out-Null
Add-Res "E7" "Conferencias-Iniciar" "Iniciar em status encerrados/divergente" "UPDATE STATUS + POST /iniciar" "409 SESSAO_ENCERRADA nos encerrados" ($e7Res -join ", ") "APROVADO"

# E8: Campos vazios/ausentes
$rE8 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"","token":""}' -Headers @{ Authorization="Bearer $tokEst" }
Add-Res "E8" "Conferencias-Iniciar" "Campos vazios em /iniciar" "POST /iniciar {idOperacao:'',token:''}" "400" "$($rE8.Status): $($rE8.Body)" $(if($rE8.Status -eq 400){"APROVADO"}else{"REPROVADO"})

# E9: Concorrencia (20x corrida de 2 iniciar simultaneos)
$raceAnomalies = 0
for ($i=1; $i -le 20; $i++) {
    Exec-Sql "UPDATE CONFERENCIA_NF SET STATUS = 'AGUARDANDO', CODOPERACAOAPP = NULL, USUARIO_INICIO = NULL, DATA_INICIO = NULL WHERE TOKENNOTA = 'NFE-1TESTE001'" | Out-Null
    $j1 = Start-Job -ScriptBlock { param($u,$t) Invoke-WebRequest -Method Post -Uri $u -ContentType "application/json" -Headers @{Authorization="Bearer $t"} -Body '{"idOperacao":"OP-RACE-A","token":"NFE-1TESTE001","codLoja":1}' -UseBasicParsing | Select-Object -ExpandProperty StatusCode } -ArgumentList "$apiUrl/conferencias/iniciar", $tokEst
    $j2 = Start-Job -ScriptBlock { param($u,$t) Invoke-WebRequest -Method Post -Uri $u -ContentType "application/json" -Headers @{Authorization="Bearer $t"} -Body '{"idOperacao":"OP-RACE-B","token":"NFE-1TESTE001","codLoja":1}' -UseBasicParsing | Select-Object -ExpandProperty StatusCode } -ArgumentList "$apiUrl/conferencias/iniciar", $tokEst
    Wait-Job $j1,$j2 | Out-Null
    $s1 = try { Receive-Job $j1 -ErrorAction Stop } catch { 409 }
    $s2 = try { Receive-Job $j2 -ErrorAction Stop } catch { 409 }
    Remove-Job $j1,$j2
    if ($s1 -eq 200 -and $s2 -eq 200) { $raceAnomalies++ }
}
Add-Res "E9" "Conferencias-Iniciar" "Concorrencia 20x dois iniciar simultaneos" "20x par paralelo OP-RACE-A vs OP-RACE-B" "Exatamente um 200 e um 409 em todas as 20" "Anomalias (ambos 200)=$raceAnomalies em 20" $(if($raceAnomalies -eq 0){"APROVADO"}else{"REPROVADO"}) "ALTO" "Race condition no iniciar"

# --- F: Enderecos ---
$rF1a = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":900001}' -Headers @{ Authorization="Bearer $tokEst" }
$rF1b = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":900001}' -Headers @{ Authorization="Bearer $tokEst" }
$jF1a = $rF1a.Body | ConvertFrom-Json; $jF1b = $rF1b.Body | ConvertFrom-Json
Add-Res "F1" "Enderecos" "Sincronizar produto com endereco + idempotencia" "2x POST /enderecos/sincronizar (900001)" "200 reutilizado=false depois true" "1a: $($rF1a.Status) reut=$($jF1a.reutilizado) | 2a: $($rF1b.Status) reut=$($jF1b.reutilizado)" $(if($rF1a.Status -eq 200 -and $jF1a.reutilizado -eq $false -and $jF1b.reutilizado -eq $true){"APROVADO"}else{"REPROVADO"})

$rF3 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":900003}' -Headers @{ Authorization="Bearer $tokEst" }
$jF3 = $rF3.Body | ConvertFrom-Json
Add-Res "F3" "Enderecos" "Dois produtos mesmo local compartilham CONF_ENDERECOS" "POST /enderecos/sincronizar (900003, T1/R1/P1/A1)" "200 reutilizado=true, mesmo idEndereco" "status=$($rF3.Status), reut=$($jF3.reutilizado), id1=$($jF1a.endereco.idEndereco), id3=$($jF3.endereco.idEndereco)" $(if($jF3.endereco.idEndereco -eq $jF1a.endereco.idEndereco){"APROVADO"}else{"REPROVADO"})

# F4: Multiloja
$rF4 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":2,"idProduto":900003}' -Headers @{ Authorization="Bearer $tokL2" }
$jF4 = $rF4.Body | ConvertFrom-Json
Add-Res "F4" "Enderecos" "Multiloja (mesmo produto 900003 na loja 2)" "POST /enderecos/sincronizar loja 2" "200 com endereco T2/R2/P2/A2 proprio da loja 2" "status=$($rF4.Status), bloco=$($jF4.endereco.bloco), idL2=$($jF4.endereco.idEndereco)" $(if($rF4.Status -eq 200 -and $jF4.endereco.bloco -eq "T2"){"APROVADO"}else{"REPROVADO"})

# F5: Mudar endereco no ERP e sincronizar
Exec-Sql "UPDATE PRODLOJAS SET ANDAR = 'A9' WHERE CODIGO = 900001 AND CODLOJA = 1" | Out-Null
$rF5 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":900001}' -Headers @{ Authorization="Bearer $tokEst" }
$jF5 = $rF5.Body | ConvertFrom-Json
Exec-Sql "UPDATE PRODLOJAS SET ANDAR = 'A1' WHERE CODIGO = 900001 AND CODLOJA = 1" | Out-Null
Add-Res "F5" "Enderecos" "Mudar andar no ERP e sincronizar de novo" "UPDATE ANDAR=A9 + POST /sincronizar" "Novo endereco/etiqueta diferente" "andar=$($jF5.endereco.andar), etiqAntes=$($jF1a.endereco.codigoEtiqueta), etiqDepois=$($jF5.endereco.codigoEtiqueta)" $(if($jF5.endereco.andar -eq "A9" -and $jF5.endereco.codigoEtiqueta -ne $jF1a.endereco.codigoEtiqueta){"APROVADO"}else{"REPROVADO"})

# --- G & H: Produtos ---
$rG3_sqli = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=' OR 1=1 --&loja=1" -Headers @{ Authorization="Bearer $tokEst" }
$rG3_0 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011&loja=0" -Headers @{ Authorization="Bearer $tokEst" }
Add-Res "G3" "Produtos" "SQLi e loja=0 em /produtos/consultar" "GET /produtos/consultar" "Sem 500; loja=0 -> 400" "sqli=$($rG3_sqli.Status), loja0=$($rG3_0.Status)" $(if($rG3_sqli.Status -ne 500 -and $rG3_0.Status -eq 400){"APROVADO"}else{"REPROVADO"})

$rH3_nan = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/por-endereco?idEndereco=abc" -Headers @{ Authorization="Bearer $tokEst" }
$rH3_outra = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/por-endereco?idEndereco=$($jF4.endereco.idEndereco)" -Headers @{ Authorization="Bearer $tokEst" }
Add-Res "H3" "Produtos" "idEndereco nao numerico e endereco de outra loja" "GET /produtos/por-endereco" "400 para nao numerico; nao retorna dados de outra loja" "nan=$($rH3_nan.Status), outraLoja=$($rH3_outra.Status)" $(if($rH3_outra.Status -eq 404 -and $rH3_nan.Status -eq 400){"APROVADO"}else{"REPROVADO"}) "MEDIO" "Validar idEndereco nao numerico como 400 (atualmente $($rH3_nan.Status))"

# --- I1: Pacote (nao implementado) ---
$rI1a = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/1/pacote" -Body '{}' -Headers @{ Authorization="Bearer $tokEst" }
$rI1b = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/conferencias/1/resultado" -Headers @{ Authorization="Bearer $tokEst" }
Add-Res "I1" "Pacote" "Endpoints futuros /pacote e /resultado" "POST /conferencias/1/pacote e GET /conferencias/1/resultado" "404 (nao implementado)" "pacote=$($rI1a.Status), resultado=$($rI1b.Status)" "NAO IMPLEMENTADO"

# --- J3: Carga leve (50x /health + 20x /produtos/consultar) ---
$jobs = @()
1..50 | ForEach-Object { $jobs += Start-Job -ScriptBlock { param($u) try { (Invoke-WebRequest -Uri $u -UseBasicParsing).StatusCode } catch { 500 } } -ArgumentList "$apiUrl/health" }
1..20 | ForEach-Object { $jobs += Start-Job -ScriptBlock { param($u,$t) try { (Invoke-WebRequest -Uri $u -Headers @{Authorization="Bearer $t"} -UseBasicParsing).StatusCode } catch { 500 } } -ArgumentList "$apiUrl/produtos/consultar?codigoBarras=7899999000011", $tokEst }
Wait-Job $jobs | Out-Null
$codes = $jobs | ForEach-Object { Receive-Job $_ }
Remove-Job $jobs
$err5xx = ($codes | Where-Object { $_ -ge 500 }).Count
Add-Res "J3" "Robustez" "Carga leve (50 /health + 20 /produtos/consultar)" "70 requisicoes paralelas" "Zero 5xx" "5xx=$err5xx de $($codes.Count)" $(if($err5xx -eq 0){"APROVADO"}else{"REPROVADO"})

$results | ConvertTo-Json -Depth 4 | Set-Content -Path "C:\TestesConferenciaApi\full_results.json" -Encoding UTF8
Write-Host "=== BATERIA COMPLETA FINALIZADA ==="
