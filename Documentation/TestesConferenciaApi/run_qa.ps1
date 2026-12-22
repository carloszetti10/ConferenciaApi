$ErrorActionPreference = "Continue"
$baseUrl = "http://localhost:9000"
$apiUrl = "$baseUrl/api/v1"
$results = @()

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
    $req.Timeout = 10000
    foreach ($k in $Headers.Keys) {
        $req.Headers.Add($k, $Headers[$k])
    }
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
        $respBody = $sr.ReadToEnd()
        $sr.Close()
        $respHeaders = @{}
        foreach ($hk in $resp.Headers.AllKeys) { $respHeaders[$hk] = $resp.Headers[$hk] }
        $resp.Close()
        return @{ Status = $status; Body = $respBody; Headers = $respHeaders }
    } catch [System.Net.WebException] {
        $resp = $_.Exception.Response
        if ($null -eq $resp) {
            return @{ Status = 0; Body = $_.Exception.Message; Headers = @{} }
        }
        $status = [int]$resp.StatusCode
        $sr = New-Object System.IO.StreamReader($resp.GetResponseStream(), [System.Text.Encoding]::UTF8)
        $respBody = $sr.ReadToEnd()
        $sr.Close()
        $respHeaders = @{}
        foreach ($hk in $resp.Headers.AllKeys) { $respHeaders[$hk] = $resp.Headers[$hk] }
        $resp.Close()
        return @{ Status = $status; Body = $respBody; Headers = $respHeaders }
    }
}

function Add-Result($id, $grupo, $feito, $esperado, $obtido, $status, $rec = "") {
    $script:results += [PSCustomObject]@{
        Id = $id
        Grupo = $grupo
        Feito = $feito
        Esperado = $esperado
        Obtido = $obtido
        Status = $status
        Recomendacao = $rec
    }
    Write-Host "[$id] $status - $obtido"
}

# === GRUPO A: INFRAESTRUTURA ===
# A1: /health
$r = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/health"
$j = $null; try { $j = $r.Body | ConvertFrom-Json } catch {}
if ($r.Status -eq 200 -and $j.status -eq "ok") {
    Add-Result "A1" "Infraestrutura" "GET /api/v1/health" "HTTP 200 e status='ok'" "HTTP $($r.Status), body=$($r.Body)" "APROVOU"
} else {
    Add-Result "A1" "Infraestrutura" "GET /api/v1/health" "HTTP 200 e status='ok'" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Garantir retorno 200 com status='ok'"
}

# A2: Swagger & openapi.json
$rSwag = Invoke-HttpRaw -Method "GET" -Url "$baseUrl/swagger"
$rCss = Invoke-HttpRaw -Method "GET" -Url "$baseUrl/swagger/swagger-ui.css"
$rJs = Invoke-HttpRaw -Method "GET" -Url "$baseUrl/swagger/swagger-ui-bundle.js"
$rOas = Invoke-HttpRaw -Method "GET" -Url "$baseUrl/api-docs/openapi.json"
$oasJson = $null; try { $oasJson = $rOas.Body | ConvertFrom-Json } catch {}
if ($rSwag.Status -eq 200 -and $rCss.Status -eq 200 -and $rJs.Status -eq 200 -and $rOas.Status -eq 200 -and $null -ne $oasJson) {
    $oasPaths = ($oasJson.paths.PSObject.Properties | ForEach-Object { $_.Name }) -join ", "
    Add-Result "A2" "Infraestrutura" "GET /swagger, CSS, JS e /api-docs/openapi.json" "Todos 200 e openapi.json valido" "Todos 200; paths: $oasPaths" "APROVOU"
} else {
    Add-Result "A2" "Infraestrutura" "GET /swagger e /api-docs/openapi.json" "Todos 200 e JSON valido" "Statuses: swag=$($rSwag.Status) css=$($rCss.Status) js=$($rJs.Status) oas=$($rOas.Status)" "REPROVOU" "Verificar arquivos em Documentation/"
}

# A3: Rota inexistente -> 404 JSON padronizado
$r = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/nao-existe-teste"
$j = $null; try { $j = $r.Body | ConvertFrom-Json } catch {}
if ($r.Status -eq 404 -and $j.codigo -eq "ROTA_NAO_ENCONTRADA" -and $j.correlationId) {
    Add-Result "A3" "Infraestrutura" "GET /api/v1/nao-existe-teste" "HTTP 404 JSON padronizado com correlationId" "HTTP $($r.Status), codigo=$($j.codigo), correlationId=$($j.correlationId)" "APROVOU"
} else {
    Add-Result "A3" "Infraestrutura" "GET /api/v1/nao-existe-teste" "HTTP 404 JSON padronizado" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Padronizar fallback 404"
}

# A4: Corpo JSON malformado em POST -> 400
$r = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body "{json_invalido"
$j = $null; try { $j = $r.Body | ConvertFrom-Json } catch {}
if ($r.Status -eq 400 -and $j.codigo -eq "JSON_INVALIDO" -and $j.correlationId) {
    Add-Result "A4" "Infraestrutura" "POST /api/v1/auth/login com JSON malformado" "HTTP 400 JSON_INVALIDO (nunca 500)" "HTTP $($r.Status), codigo=$($j.codigo), correlationId=$($j.correlationId)" "APROVOU"
} else {
    Add-Result "A4" "Infraestrutura" "POST /api/v1/auth/login com JSON malformado" "HTTP 400 JSON_INVALIDO" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Tratar erro de parse JSON retornando 400"
}

# A5: Metodo errado (GET em rota POST) -> 404/405
$r = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/auth/login"
if ($r.Status -eq 404 -or $r.Status -eq 405) {
    Add-Result "A5" "Infraestrutura" "GET em rota POST (/api/v1/auth/login)" "HTTP 404 ou 405" "HTTP $($r.Status), body=$($r.Body)" "APROVOU"
} else {
    Add-Result "A5" "Infraestrutura" "GET em rota POST (/api/v1/auth/login)" "HTTP 404 ou 405" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Retornar 404 ou 405 para metodo nao suportado"
}

# A6: OPTIONS (CORS preflight)
$r = Invoke-HttpRaw -Method "OPTIONS" -Url "$apiUrl/auth/login" -Headers @{ "Origin" = "http://localhost:3000"; "Access-Control-Request-Method" = "POST" }
$acao = $r.Headers["Access-Control-Allow-Origin"]
if (($r.Status -eq 200 -or $r.Status -eq 204) -and $acao) {
    Add-Result "A6" "Infraestrutura" "OPTIONS /api/v1/auth/login (CORS preflight)" "HTTP 200/204 com Access-Control-Allow-Origin" "HTTP $($r.Status), Allow-Origin=$acao" "APROVOU"
} else {
    Add-Result "A6" "Infraestrutura" "OPTIONS /api/v1/auth/login (CORS preflight)" "HTTP 200/204 com headers CORS" "HTTP $($r.Status), Allow-Origin=$acao, body=$($r.Body)" "REPROVOU" "Verificar middleware horse-cors para OPTIONS"
}

# A7 & A8: /teste-erro -> 500 padronizado com correlationId e sem vazar detalhe interno
$r = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/teste-erro"
$j = $null; try { $j = $r.Body | ConvertFrom-Json } catch {}
$vazou = $r.Body -match "DETALHE_INTERNO_NAO_DEVE_VAZAR"
if ($r.Status -eq 500 -and $j.codigo -eq "ERRO_INTERNO" -and $j.correlationId -and (-not $vazou)) {
    Add-Result "A8" "Infraestrutura" "GET /api/v1/teste-erro (AMBIENTE=DESENVOLVIMENTO)" "HTTP 500 ERRO_INTERNO sem vazar detalhe interno e com correlationId" "HTTP $($r.Status), codigo=$($j.codigo), correlationId=$($j.correlationId), vazou=$vazou" "APROVOU"
    # Check A7 in log file
    $today = Get-Date -Format "yyyyMMdd"
    $apiLog = "C:\Users\Carlos Zetti\Desktop\ConferenciaAPI\ConferenciaApi\bin\Logs\api_$today.log"
    $logFound = $false
    if (Test-Path $apiLog) {
        $logFound = [bool](Select-String -Path $apiLog -Pattern $j.correlationId -SimpleMatch)
    }
    if ($logFound) {
        Add-Result "A7" "Infraestrutura" "Verificar correlationId $($j.correlationId) no log" "correlationId presente no arquivo de log" "Encontrado em api_$today.log" "APROVOU"
    } else {
        Add-Result "A7" "Infraestrutura" "Verificar correlationId $($j.correlationId) no log" "correlationId presente no arquivo de log" "Nao encontrado em $apiLog" "REPROVOU" "Registrar correlationId em todas as linhas de erro no TLogger"
    }
} else {
    Add-Result "A8" "Infraestrutura" "GET /api/v1/teste-erro" "HTTP 500 ERRO_INTERNO sem vazar detalhe" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Corrigir ErrorMiddleware"
}

# === GRUPO B: AUTENTICACAO E PERMISSOES ===
# B1: Login SUPERVISOR valido
$r = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_SUPERV","senha":"Teste@123","codLoja":1}'
$jSup = $null; try { $jSup = $r.Body | ConvertFrom-Json } catch {}
$tokSup = $jSup.accessToken
$refSup = $jSup.refreshToken
if ($r.Status -eq 200 -and $tokSup -and $refSup) {
    $mask = $tokSup.Substring(0,6) + "..." + $tokSup.Substring($tokSup.Length-4)
    Add-Result "B1" "Autenticacao" "POST /auth/login SUPERVISOR (TESTE_SUPERV)" "HTTP 200 com accessToken e refreshToken" "HTTP $($r.Status), token=$mask, perfil=$($jSup.usuario.perfil)" "APROVOU"
} else {
    Add-Result "B1" "Autenticacao" "POST /auth/login SUPERVISOR" "HTTP 200 com tokens" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Verificar uAuthService / USUARIONEW"
}

# B2: Login ESTOQUISTA valido
$r = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_ESTOQ","senha":"Teste@123","codLoja":1}'
$jEst = $null; try { $jEst = $r.Body | ConvertFrom-Json } catch {}
$tokEst = $jEst.accessToken
if ($r.Status -eq 200 -and $tokEst) {
    Add-Result "B2" "Autenticacao" "POST /auth/login ESTOQUISTA (TESTE_ESTOQ)" "HTTP 200 com accessToken" "HTTP $($r.Status), perfil=$($jEst.usuario.perfil)" "APROVOU"
} else {
    Add-Result "B2" "Autenticacao" "POST /auth/login ESTOQUISTA" "HTTP 200 com accessToken" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Verificar uAuthService"
}

# B3: Senha incorreta
$r = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_SUPERV","senha":"Errada123","codLoja":1}'
if ($r.Status -eq 401) {
    Add-Result "B3" "Autenticacao" "POST /auth/login senha errada" "HTTP 401" "HTTP $($r.Status), body=$($r.Body)" "APROVOU"
} else {
    Add-Result "B3" "Autenticacao" "POST /auth/login senha errada" "HTTP 401" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Retornar 401 para credenciais invalidas"
}

# B4: Usuario tentando logar em loja sem acesso
$r = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/login" -Body '{"usuario":"TESTE_ESTOQ","senha":"Teste@123","codLoja":2}'
if ($r.Status -eq 403 -or $r.Status -eq 401) {
    Add-Result "B4" "Autenticacao" "POST /auth/login usuario loja 1 tentando loja 2" "HTTP 403 ou 401" "HTTP $($r.Status), body=$($r.Body)" "APROVOU"
} else {
    Add-Result "B4" "Autenticacao" "POST /auth/login loja sem acesso" "HTTP 403 ou 401" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Bloquear login em loja nao vinculada ao usuario"
}

# B5: Refresh token valido e invalido
$rRefInv = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/refresh" -Body '{"refreshToken":"token_invalido_xyz"}'
$rRefOk = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/refresh" -Body ("{`"refreshToken`":`"$refSup`"}")
$jRefOk = $null; try { $jRefOk = $rRefOk.Body | ConvertFrom-Json } catch {}
if ($rRefInv.Status -eq 401 -and $rRefOk.Status -eq 200 -and $jRefOk.accessToken) {
    $tokSup2 = $jRefOk.accessToken
    $refSup2 = $jRefOk.refreshToken
    Add-Result "B5" "Autenticacao" "POST /auth/refresh (invalido=401, valido=200)" "401 para invalido e 200 para valido" "invalido=$($rRefInv.Status), valido=$($rRefOk.Status)" "APROVOU"
} else {
    Add-Result "B5" "Autenticacao" "POST /auth/refresh" "401 invalido e 200 valido" "invalido=$($rRefInv.Status), valido=$($rRefOk.Status) body=$($rRefOk.Body)" "REPROVOU" "Verificar renovacao de refresh token"
    $tokSup2 = $tokSup; $refSup2 = $refSup
}

# B6: Acesso sem token em rota protegida -> 401
$r = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011"
if ($r.Status -eq 401) {
    Add-Result "B6" "Permissoes" "GET /produtos/consultar sem Authorization" "HTTP 401" "HTTP $($r.Status), body=$($r.Body)" "APROVOU"
} else {
    Add-Result "B6" "Permissoes" "GET /produtos/consultar sem Authorization" "HTTP 401" "HTTP $($r.Status), body=$($r.Body)" "REPROVOU" "Exigir Bearer token no AuthMiddleware"
}

# B7: Acesso com X-Loja-Id de outra loja (403) e invalido (400)
$rOutra = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ "Authorization" = "Bearer $tokEst"; "X-Loja-Id" = "2" }
$rInvLoja = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ "Authorization" = "Bearer $tokEst"; "X-Loja-Id" = "abc" }
if ($rOutra.Status -eq 403 -and $rInvLoja.Status -eq 400) {
    Add-Result "B7" "Permissoes" "X-Loja-Id sem acesso (2) e invalido (abc)" "HTTP 403 e HTTP 400" "outraLoja=$($rOutra.Status), lojaInvalida=$($rInvLoja.Status)" "APROVOU"
} else {
    Add-Result "B7" "Permissoes" "X-Loja-Id sem acesso e invalido" "HTTP 403 e HTTP 400" "outraLoja=$($rOutra.Status) ($($rOutra.Body)), lojaInvalida=$($rInvLoja.Status) ($($rInvLoja.Body))" "REPROVOU" "Validar X-Loja-Id no PermissaoMiddleware"
}

# === GRUPO C: ENDERECOS ===
# C1: Sincronizar endereco de produto com endereco no ERP
$rEnd1 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":900001}' -Headers @{ "Authorization" = "Bearer $tokEst" }
$jEnd1 = $null; try { $jEnd1 = $rEnd1.Body | ConvertFrom-Json } catch {}
$rEnd2 = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":900001}' -Headers @{ "Authorization" = "Bearer $tokEst" }
$jEnd2 = $null; try { $jEnd2 = $rEnd2.Body | ConvertFrom-Json } catch {}
if ($rEnd1.Status -eq 200 -and $rEnd2.Status -eq 200 -and $jEnd1.endereco.codigo -eq $jEnd2.endereco.codigo) {
    $idEnderecoTeste = $jEnd1.endereco.codigo
    $etiquetaTeste = $jEnd1.endereco.codigoEtiqueta
    Add-Result "C1" "Enderecos" "POST /enderecos/sincronizar (criacao + idempotencia)" "HTTP 200 e mesmo codigo de endereco nas 2 chamadas" "Status1=$($rEnd1.Status) Status2=$($rEnd2.Status) cod1=$($jEnd1.endereco.codigo) cod2=$($jEnd2.endereco.codigo) etiqueta=$etiquetaTeste" "APROVOU"
} else {
    Add-Result "C1" "Enderecos" "POST /enderecos/sincronizar" "HTTP 200 idempotente" "Status1=$($rEnd1.Status) ($($rEnd1.Body)) Status2=$($rEnd2.Status)" "REPROVOU" "Verificar sincronizacao e idempotencia em CONF_ENDERECOS"
}

# C2: Sincronizar produto sem endereco no ERP e produto inexistente
$rEndSem = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":900002}' -Headers @{ "Authorization" = "Bearer $tokEst" }
$rEndInex = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/enderecos/sincronizar" -Body '{"codLoja":1,"idProduto":9999999}' -Headers @{ "Authorization" = "Bearer $tokEst" }
if ($rEndSem.Status -ge 400 -and $rEndSem.Status -lt 500 -and $rEndInex.Status -eq 404) {
    Add-Result "C2" "Enderecos" "POST /enderecos/sincronizar produto sem endereco e inexistente" "4xx para sem endereco e 404 para inexistente" "semEnd=$($rEndSem.Status) ($($rEndSem.Body)), inex=$($rEndInex.Status)" "APROVOU"
} else {
    Add-Result "C2" "Enderecos" "POST /enderecos/sincronizar produto sem endereco e inexistente" "4xx e 404" "semEnd=$($rEndSem.Status) ($($rEndSem.Body)), inex=$($rEndInex.Status) ($($rEndInex.Body))" "REPROVOU" "Retornar 4xx/404 adequados sem 500"
}

# === GRUPO D: CONFERENCIAS ===
# D1: gerarToken para nota valida TESTE0001
$rTok = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"TESTE0001","codLoja":1}' -Headers @{ "Authorization" = "Bearer $tokSup" }
$jTok = $null; try { $jTok = $rTok.Body | ConvertFrom-Json } catch {}
$tokenNota = $jTok.token
if (($rTok.Status -eq 200 -or $rTok.Status -eq 201) -and $tokenNota) {
    Add-Result "D1" "Conferencias" "POST /conferencias/gerarToken nota TESTE0001" "HTTP 200/201 com token gerado" "HTTP $($rTok.Status), body=$($rTok.Body)" "APROVOU"
} else {
    Add-Result "D1" "Conferencias" "POST /conferencias/gerarToken nota TESTE0001" "HTTP 200/201 com token" "HTTP $($rTok.Status), body=$($rTok.Body)" "REPROVOU" "Verificar geracao de token em CONFERENCIA_NF"
}

# D2: gerarToken duplicado para mesma nota TESTE0001 e nota inexistente
$rTokDup = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"TESTE0001","codLoja":1}' -Headers @{ "Authorization" = "Bearer $tokSup" }
$rTokInex = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/gerarToken" -Body '{"numeroNota":"NAOEXISTE999","codLoja":1}' -Headers @{ "Authorization" = "Bearer $tokSup" }
if ($rTokDup.Status -ge 400 -and $rTokDup.Status -lt 500 -and $rTokInex.Status -eq 404) {
    Add-Result "D2" "Conferencias" "POST /conferencias/gerarToken duplicado e nota inexistente" "4xx para duplicada e 404 para inexistente" "dup=$($rTokDup.Status) ($($rTokDup.Body)), inex=$($rTokInex.Status)" "APROVOU"
} else {
    Add-Result "D2" "Conferencias" "POST /conferencias/gerarToken duplicado e inexistente" "4xx e 404" "dup=$($rTokDup.Status) ($($rTokDup.Body)), inex=$($rTokInex.Status) ($($rTokInex.Body))" "REPROVOU" "Validar duplicidade e nota inexistente"
}

# D3: iniciar conferencia com token valido (conferencia cega: nao vazar quantidadeEsperada)
if ($tokenNota) {
    $rIni = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body ("{`"idOperacao`":`"OP-TESTE-01`",`"token`":`"$tokenNota`",`"codLoja`":1}") -Headers @{ "Authorization" = "Bearer $tokEst" }
    $vazouQtd = $rIni.Body -match "quantidadeEsperada"
    if ($rIni.Status -eq 200 -and (-not $vazouQtd)) {
        Add-Result "D3" "Conferencias" "POST /conferencias/iniciar token valido (conferencia cega)" "HTTP 200 sem quantidadeEsperada" "HTTP $($rIni.Status), vazouQtd=$vazouQtd, itens=$(($rIni.Body | ConvertFrom-Json).conferencia.itens.Count)" "APROVOU"
    } else {
        Add-Result "D3" "Conferencias" "POST /conferencias/iniciar token valido" "HTTP 200 sem quantidadeEsperada" "HTTP $($rIni.Status), vazouQtd=$vazouQtd, body=$($rIni.Body)" "REPROVOU" "Garantir conferencia cega sem quantidadeEsperada e status 200"
    }
} else {
    Add-Result "D3" "Conferencias" "POST /conferencias/iniciar" "HTTP 200" "Sem tokenNota do D1" "BLOQUEADO"
}

# D4: iniciar conferencia com token invalido
$rIniInv = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/conferencias/iniciar" -Body '{"idOperacao":"OP-TESTE-02","token":"TOKEN-INEXISTENTE","codLoja":1}' -Headers @{ "Authorization" = "Bearer $tokEst" }
if ($rIniInv.Status -eq 404) {
    Add-Result "D4" "Conferencias" "POST /conferencias/iniciar token invalido" "HTTP 404" "HTTP $($rIniInv.Status), body=$($rIniInv.Body)" "APROVOU"
} else {
    Add-Result "D4" "Conferencias" "POST /conferencias/iniciar token invalido" "HTTP 404" "HTTP $($rIniInv.Status), body=$($rIniInv.Body)" "REPROVOU" "Retornar 404 para token inexistente"
}

# === GRUPO E: PRODUTOS ===
# E1: consultar por codigoBarras, por codigoEnderecamento, sem parametros e inexistente
$rP1 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000011" -Headers @{ "Authorization" = "Bearer $tokEst" }
$rP2 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoEnderecamento=END-TESTE-1" -Headers @{ "Authorization" = "Bearer $tokEst" }
$rP0 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar" -Headers @{ "Authorization" = "Bearer $tokEst" }
$rPInex = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=0000000000000" -Headers @{ "Authorization" = "Bearer $tokEst" }
if ($rP1.Status -eq 200 -and $rP2.Status -eq 200 -and $rP0.Status -eq 400 -and $rPInex.Status -eq 404) {
    Add-Result "E1" "Produtos" "GET /produtos/consultar (barras, enderecamento, vazio=400, inex=404)" "200, 200, 400, 404" "barras=$($rP1.Status), end=$($rP2.Status), vazio=$($rP0.Status), inex=$($rPInex.Status)" "APROVOU"
} else {
    Add-Result "E1" "Produtos" "GET /produtos/consultar" "200, 200, 400, 404" "barras=$($rP1.Status), end=$($rP2.Status), vazio=$($rP0.Status) ($($rP0.Body)), inex=$($rPInex.Status)" "REPROVOU" "Ajustar validacao/status de /produtos/consultar"
}

# E2: produto em 2 lojas (isolamento por loja)
$rPL1 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/consultar?codigoBarras=7899999000035&loja=1" -Headers @{ "Authorization" = "Bearer $tokEst" }
$jPL1 = $null; try { $jPL1 = $rPL1.Body | ConvertFrom-Json } catch {}
if ($rPL1.Status -eq 200 -and $jPL1.produto.codigoEnderecamento -eq "END-TESTE-3") {
    Add-Result "E2" "Produtos" "GET /produtos/consultar produto em 2 lojas filtrando loja=1" "HTTP 200 com dados da loja 1 (END-TESTE-3)" "HTTP $($rPL1.Status), codEnd=$($jPL1.produto.codigoEnderecamento)" "APROVOU"
} else {
    Add-Result "E2" "Produtos" "GET /produtos/consultar produto em 2 lojas" "HTTP 200 loja 1" "HTTP $($rPL1.Status), body=$($rPL1.Body)" "REPROVOU" "Filtrar PRODLOJAS por CODLOJA corretamente"
}

# E3: produtos/por-endereco (por idEndereco, por codigoEtiqueta, vazio=400, inex=404)
if ($idEnderecoTeste) {
    $rPE1 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/por-endereco?idEndereco=$idEnderecoTeste" -Headers @{ "Authorization" = "Bearer $tokEst" }
    $rPE2 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/por-endereco?codigoEtiqueta=$etiquetaTeste" -Headers @{ "Authorization" = "Bearer $tokEst" }
    $rPE0 = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/por-endereco" -Headers @{ "Authorization" = "Bearer $tokEst" }
    $rPEInex = Invoke-HttpRaw -Method "GET" -Url "$apiUrl/produtos/por-endereco?idEndereco=9999999" -Headers @{ "Authorization" = "Bearer $tokEst" }
    if ($rPE1.Status -eq 200 -and $rPE2.Status -eq 200 -and $rPE0.Status -eq 400 -and $rPEInex.Status -eq 404) {
        Add-Result "E3" "Produtos" "GET /produtos/por-endereco (id, etiqueta, vazio=400, inex=404)" "200, 200, 400, 404" "id=$($rPE1.Status), etiq=$($rPE2.Status), vazio=$($rPE0.Status), inex=$($rPEInex.Status)" "APROVOU"
    } else {
        Add-Result "E3" "Produtos" "GET /produtos/por-endereco" "200, 200, 400, 404" "id=$($rPE1.Status), etiq=$($rPE2.Status), vazio=$($rPE0.Status), inex=$($rPEInex.Status)" "REPROVOU" "Ajustar validacao/status de /produtos/por-endereco"
    }
} else {
    Add-Result "E3" "Produtos" "GET /produtos/por-endereco" "200, 200, 400, 404" "Sem idEnderecoTeste de C1" "BLOQUEADO"
}

# B8: Logout e tentativa de reutilizar refreshToken revogado
$rOut = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/logout" -Body ("{`"refreshToken`":`"$refSup2`"}") -Headers @{ "Authorization" = "Bearer $tokSup2" }
$rReuso = Invoke-HttpRaw -Method "POST" -Url "$apiUrl/auth/refresh" -Body ("{`"refreshToken`":`"$refSup2`"}")
if ($rOut.Status -eq 200 -and $rReuso.Status -eq 401) {
    Add-Result "B8" "Autenticacao" "POST /auth/logout e reuso de refreshToken revogado" "Logout 200 e reuso 401" "logout=$($rOut.Status), reuso=$($rReuso.Status)" "APROVOU"
} else {
    Add-Result "B8" "Autenticacao" "POST /auth/logout e reuso de refreshToken" "Logout 200 e reuso 401" "logout=$($rOut.Status) ($($rOut.Body)), reuso=$($rReuso.Status) ($($rReuso.Body))" "REPROVOU" "Revogar refresh token no logout"
}

$results | ConvertTo-Json -Depth 4 | Set-Content -Path "C:\TestesConferenciaApi\resultados.json" -Encoding UTF8
Write-Host "=== FIM DA BATERIA HTTP ==="
