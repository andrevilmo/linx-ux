<#
    Cria um administrador no mesmo grupo economico de um usuario, chamando o Service.

    Sem -Confirmar o script so le e mostra o que gravaria.
    Com -Confirmar ele grava o login, os acessos de administrador, os modulos da
    empresa e o acesso total aos modulos que a tela de cada ambiente lista.
    Se a empresa ainda nao tem ambiente de Configuracao, o script cria esse
    ambiente com a conexao ControleSistema do ambiente de Configuracao que ja
    existe no Service, e torna esse ambiente o acesso padrao do admin.
    Se o banco da empresa nao tem o parametro GRUPO_MODULO, o script grava o
    grupo "Grupo Modulo - Aplicativo N" com os modulos da empresa e o valor
    do parametro. Sem isso o login abre a mensagem de parametro nao encontrado.
    Se o login ja existe, o script nao cria outro: completa os modulos da
    empresa que faltam, o ambiente de Configuracao e as regras de modulo.
    A regra sai com o ID_LINX da empresa do ambiente, e o cache de modulos do
    Service e limpo no final. Sem isso a grade abre vazia.

    Exemplo:
      .\criar-admin-mesmo-gpecon.ps1 -LoginAlvo teste.franqueado
      .\criar-admin-mesmo-gpecon.ps1 -LoginAlvo teste.franqueado -Confirmar
#>
[CmdletBinding()]
param(
    [string]$LoginAlvo,
    [string]$LoginAdmin,
    [string]$NomeAdmin,
    [string]$Email,
    [string]$Senha = 'P@ssw0rd1920398',
    [string]$ServiceUrl = 'http://127.0.0.1:1710',
    [int]$TimeoutSec = 120,
    [switch]$Confirmar
)

$ErrorActionPreference = 'Stop'
$ServiceUrl = $ServiceUrl.TrimEnd('/')

if ([string]::IsNullOrWhiteSpace($LoginAlvo)) {
    $LoginAlvo = Read-Host 'Login do usuario alvo'
}
$LoginAlvo = $LoginAlvo.Trim()
if ([string]::IsNullOrWhiteSpace($LoginAlvo)) {
    throw 'Informe o login do usuario alvo.'
}
if ([string]::IsNullOrWhiteSpace($LoginAdmin)) {
    $LoginAdmin = 'admin.' + $LoginAlvo
}
if ($Senha.Length -lt 12 -or $Senha -cnotmatch '[A-Z]' -or $Senha -cnotmatch '[a-z]' -or $Senha -notmatch '[0-9]' -or $Senha -notmatch '[^0-9A-Za-z]') {
    throw 'A senha precisa ter 12 caracteres, com maiuscula, minuscula, numero e caractere especial.'
}

function ConvertTo-EntitySearch {
    param([string]$Expression)
    return [Uri]::EscapeDataString($Expression)
}

function Format-SearchText {
    param([string]$Value)
    return 'S' + $Value
}

function Format-SearchInt {
    param($Value)
    return 'I' + ([int64]$Value)
}

function Get-WebErrorDetail {
    param($ErrorRecord)
    if (-not [string]::IsNullOrWhiteSpace($ErrorRecord.ErrorDetails.Message)) {
        return [string]$ErrorRecord.ErrorDetails.Message
    }
    $response = $ErrorRecord.Exception.Response
    try {
        if ($response -and $response.PSObject.Methods['GetResponseStream']) {
            $reader = New-Object System.IO.StreamReader($response.GetResponseStream())
            $raw = $reader.ReadToEnd()
            $reader.Dispose()
            if ($raw) { return $raw }
        }
        if ($response -and $response.Content) {
            return [string]$response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        }
    }
    catch { }
    return [string]$ErrorRecord.Exception.Message
}

function Invoke-LinxGet {
    param(
        [string]$Controller,
        [string]$Action,
        [string]$EntitySearch,
        [hashtable]$Headers
    )
    $url = "$ServiceUrl/$Controller/$Action"
    if ($EntitySearch) {
        $url += '?jEntitySearch=' + (ConvertTo-EntitySearch $EntitySearch)
    }
    $params = @{ Uri = $url; Method = 'Get'; TimeoutSec = $TimeoutSec; UseBasicParsing = $true }
    if ($Headers) { $params.Headers = $Headers }
    try {
        $response = Invoke-WebRequest @params
    }
    catch {
        throw "Falha em ${Controller}/${Action}: $(Get-WebErrorDetail $_)"
    }
    $text = $response.Content
    if ([string]::IsNullOrWhiteSpace($text)) { return @() }
    $data = $text | ConvertFrom-Json
    if ($null -eq $data) { return @() }
    return @($data)
}

function ConvertTo-JsonLiteral {
    param($Value)
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [bool]) { if ($Value) { return 'true' } else { return 'false' } }
    if ($Value -is [byte] -or $Value -is [int] -or $Value -is [int64] -or $Value -is [double] -or $Value -is [decimal] -or $Value -is [single]) {
        return ([string]$Value).Replace(',', '.')
    }
    if ($Value -is [string]) {
        $escaped = $Value.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
        return '"' + $escaped + '"'
    }
    if ($Value -is [System.Collections.IDictionary]) {
        $parts = New-Object System.Collections.Generic.List[string]
        foreach ($key in @($Value.Keys)) {
            [void]$parts.Add((ConvertTo-JsonLiteral ([string]$key)) + ':' + (ConvertTo-JsonLiteral $Value[$key]))
        }
        return '{' + ($parts -join ',') + '}'
    }
    if ($Value -is [System.Collections.IEnumerable]) {
        $parts = New-Object System.Collections.Generic.List[string]
        foreach ($item in @($Value)) {
            [void]$parts.Add((ConvertTo-JsonLiteral $item))
        }
        return '[' + ($parts -join ',') + ']'
    }
    $parts = New-Object System.Collections.Generic.List[string]
    foreach ($prop in $Value.PSObject.Properties) {
        [void]$parts.Add((ConvertTo-JsonLiteral $prop.Name) + ':' + (ConvertTo-JsonLiteral $prop.Value))
    }
    return '{' + ($parts -join ',') + '}'
}

function Invoke-LinxSave {
    param(
        [string]$Controller,
        [array]$Entities,
        [hashtable]$Headers
    )
    $bundle = @{
        entities = @($Entities)
        saveOptions = @{ allowConcurrentSaves = $false; tag = $null }
    }
    $body = ConvertTo-JsonLiteral $bundle
    $params = @{
        Uri = "$ServiceUrl/$Controller/SaveChanges"
        Method = 'Post'
        TimeoutSec = $TimeoutSec
        UseBasicParsing = $true
        ContentType = 'application/json; charset=utf-8'
        Body = [System.Text.Encoding]::UTF8.GetBytes($body)
    }
    if ($Headers) { $params.Headers = $Headers }
    try {
        $response = Invoke-WebRequest @params
    }
    catch {
        $detail = (Get-WebErrorDetail $_) -replace '(?i)(ConfirmacaoUsuario1?"\s*:\s*")[^"]*', '$1[redigido]'
        throw "Falha em $Controller/SaveChanges: $detail"
    }
    return ($response.Content | ConvertFrom-Json)
}

function New-Aspect {
    param(
        [string]$TypeName,
        [string]$State,
        [string]$KeyProperty
    )
    $aspect = [ordered]@{
        entityTypeName = $TypeName
        entityState = $State
        originalValuesMap = @{}
    }
    if ($State -eq 'Added' -and $KeyProperty) {
        $aspect.autoGeneratedKey = @{
            propertyName = $KeyProperty
            autoGeneratedKeyType = 'Identity'
        }
    }
    return $aspect
}

$script:CacheUidEmpresa = @{}
$script:CacheIdsEmpresaModulo = @{}

$script:CacheAplicativoAmbiente = @{}

function Get-AplicativoAmbiente {
    param([int]$IdTcsAmbiente)
    if (-not $script:CacheAplicativoAmbiente.ContainsKey($IdTcsAmbiente)) {
        $idAplicativo = 0
        $idAplicacao = 0
        $linha = @(Invoke-LinxGet -Controller 'LinxFrameworkAplicacao' -Action 'GetTcsAmbienteByEntitySearchNoAssociations' -EntitySearch ("TcsAmbiente{IdTcsAmbiente#==#" + (Format-SearchInt $IdTcsAmbiente) + "}")) | Select-Object -First 1
        if ($linha) { [void][int]::TryParse("$($linha.IdAplicacao)", [ref]$idAplicacao) }
        if ($idAplicacao -gt 0) {
            $aplicacao = @(Invoke-LinxGet -Controller 'LinxFrameworkAplicacao' -Action 'GetTcsAplicacaoByEntitySearchNoAssociations' -EntitySearch ("TcsAplicacao{IdAplicacao#==#" + (Format-SearchInt $idAplicacao) + "}")) | Where-Object { [int]$_.IdAplicacao -eq $idAplicacao } | Select-Object -First 1
            if ($aplicacao) { [void][int]::TryParse("$($aplicacao.IdTcsAplicativo)", [ref]$idAplicativo) }
        }
        $script:CacheAplicativoAmbiente[$IdTcsAmbiente] = [pscustomobject]@{ IdTcsAplicativo = $idAplicativo; IdAplicacao = $idAplicacao }
    }
    return $script:CacheAplicativoAmbiente[$IdTcsAmbiente]
}

function Get-UidEmpresa {
    param([int]$IdLinx)
    if ($script:CacheUidEmpresa.ContainsKey($IdLinx)) {
        return [string]$script:CacheUidEmpresa[$IdLinx]
    }
    $empresa = @(Invoke-LinxGet -Controller 'LinxFrameworkEmpresa' -Action 'GetTcsEmpresaAutenticacaoByEntitySearchNoAssociations' -EntitySearch ("TcsEmpresaAutenticacao{IdLinx#==#" + (Format-SearchInt $IdLinx) + "}")) | Where-Object { [int]$_.IdLinx -eq $IdLinx } | Select-Object -First 1
    $uid = ''
    if ($empresa) { $uid = [string]$empresa.UidEmpresa }
    $script:CacheUidEmpresa[$IdLinx] = $uid
    return $uid
}

function Get-IdsModuloEmpresa {
    param([int]$IdLinx)
    if ($script:CacheIdsEmpresaModulo.ContainsKey($IdLinx)) {
        return @($script:CacheIdsEmpresaModulo[$IdLinx])
    }
    $linhas = @(Invoke-LinxGet -Controller 'LinxFrameworkEmpresa' -Action 'GetTcsEmpresaModuloByEntitySearchNoAssociations' -EntitySearch ("TcsEmpresaModulo{IdLinx#==#" + (Format-SearchInt $IdLinx) + "}"))
    $ids = @($linhas | ForEach-Object { [int64]$_.IdModulo } | Select-Object -Unique)
    $script:CacheIdsEmpresaModulo[$IdLinx] = $ids
    return $ids
}

function New-EmpresaPai {
    param($Empresa)
    $pai = [ordered]@{
        '$type' = 'Linx.Framework.BV.Empresa.TcsEmpresaAutenticacao, Linx.Framework.BV'
        IdLinx = $idGpecon
        UidEmpresa = $uidEmpresa
        NomeEmpresa = $nomeEmpresa
        CnpjCpf = $null
    }
    if ($Empresa) {
        foreach ($prop in @($Empresa.PSObject.Properties)) {
            if ($prop.Name -in @('$id', '$type', 'entityAspect')) { continue }
            $valor = $prop.Value
            if ($null -eq $valor) { continue }
            if ($valor -is [datetime]) {
                $pai[$prop.Name] = $valor.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
                continue
            }
            $escalar = $valor -is [string] -or $valor -is [bool] -or $valor -is [byte] -or $valor -is [int] -or $valor -is [int64] -or $valor -is [double] -or $valor -is [decimal] -or $valor -is [single] -or $valor -is [guid]
            if ($escalar) { $pai[$prop.Name] = $valor }
        }
        if ($Empresa.PSObject.Properties['CnpjCpf']) { $pai['CnpjCpf'] = $Empresa.CnpjCpf }
    }
    $pai['entityAspect'] = New-Aspect -TypeName 'TcsEmpresaAutenticacao:#Linx.Framework.BV.Empresa' -State 'Modified'
    return $pai
}

function Save-ModulosEmpresa {
    param([array]$Modulos, [hashtable]$Headers, $Empresa)
    if (@($Modulos).Count -eq 0) { return }
    $pai = New-EmpresaPai -Empresa $Empresa
    $lote = New-Object System.Collections.Generic.List[object]
    $tempModulo = -1
    foreach ($modulo in @($Modulos)) {
        if ($lote.Count -eq 0) { [void]$lote.Add($pai) }
        $desc = [string]$modulo.DescModulo
        if ([string]::IsNullOrWhiteSpace($desc)) { $desc = [string]$modulo.IdModulo }
        if ($desc.Length -gt 60) { $desc = $desc.Substring(0, 60) }
        $idAplicativo = 0
        [void][int]::TryParse("$($modulo.IdTcsAplicativo)", [ref]$idAplicativo)
        $linha = [ordered]@{
            '$type' = 'Linx.Framework.BV.Empresa.TcsEmpresaModulo, Linx.Framework.BV'
            IdTcsEmpresaModulo = $tempModulo
            IdLinx = $idGpecon
            IdModulo = [int64]$modulo.IdModulo
            DescModulo = $desc
            IdTcsAplicativo = $idAplicativo
            entityAspect = New-Aspect -TypeName 'TcsEmpresaModulo:#Linx.Framework.BV.Empresa' -State 'Added' -KeyProperty 'IdTcsEmpresaModulo'
        }
        if ($modulo.PSObject.Properties['DescricaoAplicativo'] -and -not [string]::IsNullOrWhiteSpace([string]$modulo.DescricaoAplicativo)) {
            $linha['DescricaoAplicativo'] = [string]$modulo.DescricaoAplicativo
        }
        [void]$lote.Add($linha)
        $tempModulo--
        if ($lote.Count -ge 41) {
            [void](Invoke-LinxSave -Controller 'LinxFrameworkEmpresa' -Entities $lote.ToArray() -Headers $Headers)
            $lote.Clear()
        }
    }
    if ($lote.Count -gt 1) {
        [void](Invoke-LinxSave -Controller 'LinxFrameworkEmpresa' -Entities $lote.ToArray() -Headers $Headers)
    }
}

function Get-ModulosPortalAmbiente {
    param([int]$IdLinx, [int]$IdAplicativo, [array]$Catalogo)
    $permitidos = @{}
    foreach ($id in @(Get-IdsModuloEmpresa -IdLinx $IdLinx)) {
        $permitidos[$id] = $true
    }
    return @($Catalogo | Where-Object {
        $idModulo = [int64]$_.IdModulo
        $aplicativo = 0
        [void][int]::TryParse("$($_.IdTcsAplicativo)", [ref]$aplicativo)
        $permitidos.ContainsKey($idModulo) -and $_.Inativo -ne $true -and ($IdAplicativo -le 0 -or $aplicativo -eq $IdAplicativo)
    })
}

function Save-RegrasModulo {
    param($Ambiente, [int64]$IdUsuario, [string]$UidUsuario, [string]$Nome, [array]$Modulos, [hashtable]$Headers, $Usuario)
    $pai = [ordered]@{
        '$type' = 'Linx.Framework.BV.Usuario.TcsUsuario, Linx.Framework.BV'
        IdUsuario = $IdUsuario
        UidUsuario = $UidUsuario
        NomeUsuario = $Nome
        IdLinx = $idGpecon
    }
    if ($Usuario) {
        foreach ($prop in @($Usuario.PSObject.Properties)) {
            if ($prop.Name -in @('$id', '$type', 'entityAspect')) { continue }
            $valor = $prop.Value
            if ($null -eq $valor) { continue }
            if ($valor -is [datetime]) {
                $pai[$prop.Name] = $valor.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
                continue
            }
            $escalar = $valor -is [string] -or $valor -is [bool] -or $valor -is [byte] -or $valor -is [int] -or $valor -is [int64] -or $valor -is [double] -or $valor -is [decimal] -or $valor -is [single] -or $valor -is [guid]
            if ($escalar) { $pai[$prop.Name] = $valor }
        }
    }
    $pai['entityAspect'] = New-Aspect -TypeName 'TcsUsuario:#Linx.Framework.BV.Usuario' -State 'Modified'
    $tempRegra = -1
    $lote = New-Object System.Collections.Generic.List[object]
    foreach ($modulo in @($Modulos)) {
        if ($lote.Count -eq 0) { [void]$lote.Add($pai) }
        $regra = [ordered]@{
            '$type' = 'Linx.Framework.BV.Usuario.TcsUsuarioRegraModulo, Linx.Framework.BV'
            IdUsuarioRegraModulo = $tempRegra
            IdUsuario = $IdUsuario
            IdModulo = [int64]$modulo.IdModulo
            DescModulo = $(
                $desc = [string]$modulo.DescModulo
                if ([string]::IsNullOrWhiteSpace($desc)) { $desc = [string]$modulo.IdModulo }
                if ($desc.Length -gt 60) { $desc.Substring(0, 60) } else { $desc }
            )
            LxRegraAcessoModulo = 2
            entityAspect = New-Aspect -TypeName 'TcsUsuarioRegraModulo:#Linx.Framework.BV.Usuario' -State 'Added' -KeyProperty 'IdUsuarioRegraModulo'
        }
        [void]$lote.Add($regra)
        $tempRegra--
        if ($lote.Count -ge 41) {
            [void](Invoke-LinxSave -Controller 'LinxFrameworkUsuario' -Entities $lote.ToArray() -Headers $Headers)
            $lote.Clear()
        }
    }
    if ($lote.Count -gt 1) {
        [void](Invoke-LinxSave -Controller 'LinxFrameworkUsuario' -Entities $lote.ToArray() -Headers $Headers)
    }
}

function Clear-UserModulesCache {
    try {
        $params = @{
            Uri = "$ServiceUrl/LinxFrameworkModulo/CleanUserModulesCache"
            Method = 'Get'
            TimeoutSec = $TimeoutSec
            UseBasicParsing = $true
        }
        [void](Invoke-WebRequest @params)
        Write-Host 'Cache de modulos do Service limpo. Recarregue a tela para ver a grade.'
    }
    catch {
        Write-Host "Nao foi possivel limpar o cache de modulos: $($_.Exception.Message)"
    }
}

function Get-ValorParametroUsuario {
    param([string]$Titulo, [string]$UidUsuario, [hashtable]$Headers)
    $lista = '{0}{{TCS_USUARIO|{1}}}' -f $Titulo, $UidUsuario
    $url = "$ServiceUrl/LinxFrameworkParametro/GetParameterValue?serializedParameterList=" + (ConvertTo-EntitySearch $lista)
    $params = @{ Uri = $url; Method = 'Get'; TimeoutSec = $TimeoutSec; UseBasicParsing = $true }
    if ($Headers) { $params.Headers = $Headers }
    try {
        $response = Invoke-WebRequest @params
    }
    catch {
        throw "Falha ao ler o parametro ${Titulo}: $(Get-WebErrorDetail $_)"
    }
    $texto = ([string]$response.Content).Trim().Trim('"')
    $partes = $texto.Split('|')
    if ($partes.Length -lt 2) { return '' }
    return [string]$partes[1]
}

function Get-IdParametro {
    param([string]$Titulo, [int]$IdAplicativo)
    if (-not $script:CacheParametro) { $script:CacheParametro = @{} }
    $chave = '{0}|{1}' -f $Titulo, $IdAplicativo
    if ($script:CacheParametro.ContainsKey($chave)) { return [int64]$script:CacheParametro[$chave] }
    $linhas = @(Invoke-LinxGet -Controller 'LinxFrameworkParametroAutorizacao' -Action 'GetTcsParametroAutorizacaoByEntitySearchNoAssociations' -EntitySearch ("TcsParametroAutorizacao{TituloParametro#==#" + (Format-SearchText $Titulo) + "}"))
    $linha = $linhas | Where-Object { $_.TituloParametro -eq $Titulo -and [int]$_.IdTcsAplicativo -eq $IdAplicativo } | Select-Object -First 1
    $id = [int64]0
    if ($linha) { $id = [int64]$linha.IdParametro }
    $script:CacheParametro[$chave] = $id
    return $id
}

function Add-ValorParametroPadrao {
    param([int64]$IdParametro, [string]$Valor, [hashtable]$Headers)
    $existentes = @(Invoke-LinxGet -Controller 'LinxFrameworkParametro' -Action 'GetTcsParametroValorPByEntitySearchNoAssociations' -EntitySearch ("TcsParametroValorP{IdParametro#==#" + (Format-SearchInt $IdParametro) + "}") -Headers $Headers)
    $atual = $existentes | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.ValorParametro) } | Select-Object -First 1
    if ($atual) { return }
    $entidade = [ordered]@{
        '$type' = 'Linx.Framework.BV.Parametro.TcsParametroValorP, Linx.Framework.BV'
        IdParametroValor = -1
        IdParametro = $IdParametro
        ValorParametro = $Valor
        PossuiVariacao = $false
        LxDatatypeParametro = 1
        ValorParametroBool = $false
        ValorParametroData = '2000-01-01T00:00:00.000Z'
        entityAspect = New-Aspect -TypeName 'TcsParametroValorP:#Linx.Framework.BV.Parametro' -State 'Added' -KeyProperty 'IdParametroValor'
    }
    [void](Invoke-LinxSave -Controller 'LinxFrameworkParametro' -Entities @($entidade) -Headers $Headers)
}

function Save-GrupoModuloPadrao {
    param($Ambiente, [string]$UidUsuario)
    $idAplicativo = [int]$Ambiente.IdTcsAplicativo
    if ($idAplicativo -le 0) { return }
    $headers = @{
        CurrentUser = $UidUsuario
        CurrentCompany = [string]$Ambiente.UidEmpresa
        EconomicGroup = $uidEmpresa
        Environment = "$($Ambiente.IdTcsAmbiente)"
    }
    $valor = Get-ValorParametroUsuario -Titulo 'GRUPO_MODULO' -UidUsuario $UidUsuario -Headers $headers
    if (-not [string]::IsNullOrWhiteSpace($valor)) { return }
    $idParametro = Get-IdParametro -Titulo 'GRUPO_MODULO' -IdAplicativo $idAplicativo
    if ($idParametro -le 0) {
        Write-Host "Ambiente $($Ambiente.IdTcsAmbiente): parametro GRUPO_MODULO nao encontrado para o aplicativo $idAplicativo."
        return
    }
    $nomeGrupo = "Grupo Módulo - Aplicativo $idAplicativo"
    $modulos = @(Get-ModulosPortalAmbiente -IdLinx $Ambiente.IdLinx -IdAplicativo $idAplicativo -Catalogo $modulosCatalogo)
    $descAplicativo = ''
    if ($modulos.Count -gt 0 -and $modulos[0].PSObject.Properties['DescricaoAplicativo']) {
        $descAplicativo = [string]$modulos[0].DescricaoAplicativo
    }
    if ([string]::IsNullOrWhiteSpace($descAplicativo)) { $descAplicativo = "Aplicativo $idAplicativo" }
    $grupos = @(Invoke-LinxGet -Controller 'LinxFrameworkModulo' -Action 'GetTcsModuloGrupoNoAssociations' -Headers $headers)
    $grupo = $grupos | Where-Object { $_.DescGrupoModulo -eq $nomeGrupo -and [int]$_.IdTcsAplicativo -eq $idAplicativo } | Select-Object -First 1
    $idGrupo = [int64]0
    if ($grupo) {
        $idGrupo = [int64]$grupo.IdGrupoModulo
        if (-not [string]::IsNullOrWhiteSpace([string]$grupo.DescricaoAplicativo)) { $descAplicativo = [string]$grupo.DescricaoAplicativo }
    }
    else {
        $novo = [ordered]@{
            '$type' = 'Linx.Framework.BV.Modulo.TcsModuloGrupo, Linx.Framework.BV'
            IdGrupoModulo = -1
            DescGrupoModulo = $nomeGrupo
            IdTcsAplicativo = $idAplicativo
            DescricaoAplicativo = $descAplicativo
            entityAspect = New-Aspect -TypeName 'TcsModuloGrupo:#Linx.Framework.BV.Modulo' -State 'Added' -KeyProperty 'IdGrupoModulo'
        }
        $salvo = Invoke-LinxSave -Controller 'LinxFrameworkModulo' -Entities @($novo) -Headers $headers
        $gravado = @($salvo.Entities) | Where-Object { $_.DescGrupoModulo -eq $nomeGrupo } | Select-Object -First 1
        if ($gravado) { $idGrupo = [int64]$gravado.IdGrupoModulo }
    }
    if ($idGrupo -le 0) {
        throw "Ambiente $($Ambiente.IdTcsAmbiente): o grupo de modulos nao foi gravado."
    }
    $membros = @(Invoke-LinxGet -Controller 'LinxFrameworkModulo' -Action 'GetTcsModuloDoGrupoByEntitySearchNoAssociations' -EntitySearch ("TcsModuloDoGrupo{IdGrupoModulo#==#" + (Format-SearchInt $idGrupo) + "}") -Headers $headers)
    $ja = @{}
    foreach ($membro in $membros) { $ja[[int64]$membro.IdModulo] = $true }
    $faltam = @($modulos | Where-Object { -not $ja.ContainsKey([int64]$_.IdModulo) })
    if ($faltam.Count -gt 0) {
        $lote = New-Object System.Collections.Generic.List[object]
        [void]$lote.Add([ordered]@{
            '$type' = 'Linx.Framework.BV.Modulo.TcsModuloGrupo, Linx.Framework.BV'
            IdGrupoModulo = $idGrupo
            DescGrupoModulo = $nomeGrupo
            IdTcsAplicativo = $idAplicativo
            DescricaoAplicativo = $descAplicativo
            entityAspect = New-Aspect -TypeName 'TcsModuloGrupo:#Linx.Framework.BV.Modulo' -State 'Modified'
        })
        $tempModulo = -1
        foreach ($modulo in $faltam) {
            $desc = [string]$modulo.DescModulo
            if ([string]::IsNullOrWhiteSpace($desc)) { $desc = [string]$modulo.IdModulo }
            if ($desc.Length -gt 60) { $desc = $desc.Substring(0, 60) }
            [void]$lote.Add([ordered]@{
                '$type' = 'Linx.Framework.BV.Modulo.TcsModuloDoGrupoDetalhe, Linx.Framework.BV'
                IdModuloDoGrupo = $tempModulo
                IdGrupoModulo = $idGrupo
                IdModulo = [int64]$modulo.IdModulo
                DescModulo = $desc
                entityAspect = New-Aspect -TypeName 'TcsModuloDoGrupoDetalhe:#Linx.Framework.BV.Modulo' -State 'Added' -KeyProperty 'IdModuloDoGrupo'
            })
            $tempModulo--
        }
        [void](Invoke-LinxSave -Controller 'LinxFrameworkModulo' -Entities $lote.ToArray() -Headers $headers)
    }
    Add-ValorParametroPadrao -IdParametro $idParametro -Valor ([string]$idGrupo) -Headers $headers
    $idNivel = Get-IdParametro -Titulo 'NIVEL_ACESSO_PARAMETRO' -IdAplicativo 1
    if ($idNivel -gt 0) {
        $nivel = Get-ValorParametroUsuario -Titulo 'NIVEL_ACESSO_PARAMETRO' -UidUsuario $UidUsuario -Headers $headers
        if ([string]::IsNullOrWhiteSpace($nivel)) {
            Add-ValorParametroPadrao -IdParametro $idNivel -Valor '0' -Headers $headers
        }
    }
    Write-Host "Ambiente $($Ambiente.IdTcsAmbiente): GRUPO_MODULO=$idGrupo para o aplicativo $idAplicativo."
}

function Get-ConexaoControleSistema {
    param([int]$IdTcsAmbiente)
    $filtro = "TcsAmbienteConexao{IdTcsAmbiente#==#" + (Format-SearchInt $IdTcsAmbiente) + ";NomeConexao#==#SControleSistema}"
    $conexao = @(Invoke-LinxGet -Controller 'LinxFrameworkAmbiente' -Action 'GetTcsAmbienteConexaoByEntitySearchNoAssociations' -EntitySearch $filtro) | Select-Object -First 1
    if (-not $conexao) {
        $conexao = @(Invoke-LinxGet -Controller 'LinxFrameworkConexao' -Action 'GetTcsAmbienteConexaoByEntitySearchNoAssociations' -EntitySearch $filtro) | Select-Object -First 1
    }
    return $conexao
}

function Test-NomeConfiguracao {
    param([string]$Texto)
    if ([string]::IsNullOrWhiteSpace($Texto)) { return $false }
    $form = $Texto.Normalize([System.Text.NormalizationForm]::FormD)
    $limpo = New-Object System.Text.StringBuilder
    foreach ($caractere in $form.ToCharArray()) {
        if ([System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($caractere) -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) {
            [void]$limpo.Append($caractere)
        }
    }
    return ($limpo.ToString().ToLowerInvariant() -eq 'configuracao')
}

function Get-AplicacaoConfiguracao {
    $apps = @(Invoke-LinxGet -Controller 'LinxFrameworkAplicacao' -Action 'GetTcsAplicacaoNoAssociations')
    return $apps | Where-Object { (Test-NomeConfiguracao ([string]$_.DescricaoAplicativo)) -and $_.EmDesenvolvimento -ne $true } | Select-Object -First 1
}

function Get-ModeloConfiguracao {
    param($Aplicacao)
    $lista = @(Invoke-LinxGet -Controller 'LinxFrameworkAmbiente' -Action 'GetTcsAmbienteByEntitySearchNoAssociations' -EntitySearch ("TcsAmbiente{IdAplicacao#==#" + (Format-SearchInt ([int]$Aplicacao.IdAplicacao)) + "}"))
    foreach ($ambiente in @($lista | Where-Object { $_.EmDesenvolvimento -ne $true })) {
        $conexao = Get-ConexaoControleSistema -IdTcsAmbiente ([int]$ambiente.IdTcsAmbiente)
        if ($conexao -and -not [string]::IsNullOrWhiteSpace([string]$conexao.NomeBanco) -and -not [string]::IsNullOrWhiteSpace([string]$conexao.StringConexao)) {
            return [pscustomobject]@{ Ambiente = $ambiente; Conexao = $conexao }
        }
    }
    return $null
}

function Test-EmpresasTemConfiguracao {
    param($Aplicacao)
    $idAplicacao = [int]$Aplicacao.IdAplicacao
    foreach ($idEmpresa in $empresas) {
        $lista = @(Invoke-LinxGet -Controller 'LinxFrameworkAmbiente' -Action 'GetTcsAmbienteByEntitySearchNoAssociations' -EntitySearch ("TcsAmbiente{IdLinx#==#" + (Format-SearchInt $idEmpresa) + "}"))
        foreach ($ambiente in $lista) {
            $id = 0
            [void][int]::TryParse("$($ambiente.IdAplicacao)", [ref]$id)
            if ($id -eq $idAplicacao -and $ambiente.EmDesenvolvimento -ne $true) { return $true }
        }
    }
    return $false
}

function Add-AmbienteConfiguracao {
    param($Aplicacao, $Modelo, [hashtable]$Headers)
    $tempAmbiente = -1
    $tempConexao = -2
    $descricao = ("{0} ({1})" -f [string]$Aplicacao.DescricaoAplicativo, $nomeEmpresa)
    if ($descricao.Length -gt 250) { $descricao = $descricao.Substring(0, 250) }
    $conexaoModelo = $Modelo.Conexao
    $ambienteNovo = [ordered]@{
        '$type' = 'Linx.Framework.BV.Ambiente.TcsAmbiente, Linx.Framework.BV'
        IdTcsAmbiente = $tempAmbiente
        DescricaoAmbiente = $descricao
        DescricaoAplicacao = [string]$Aplicacao.DescricaoAplicacao
        DescricaoAplicativo = [string]$Aplicacao.DescricaoAplicativo
        EmDesenvolvimento = $false
        IdAplicacao = [int]$Aplicacao.IdAplicacao
        IdLinx = $idGpecon
        IdTcsAplicativo = [int]$Aplicacao.IdTcsAplicativo
        NomeEmpresa = $nomeEmpresa
        UidAplicacao = [string]$Aplicacao.UidAplicacao
        UidEmpresa = $uidEmpresa
        Url = [string]$Aplicacao.Url
        UrlWorkArea = $Aplicacao.UrlWorkArea
        entityAspect = New-Aspect -TypeName 'TcsAmbiente:#Linx.Framework.BV.Ambiente' -State 'Added' -KeyProperty 'IdTcsAmbiente'
    }
    $conexaoNova = [ordered]@{
        '$type' = 'Linx.Framework.BV.Ambiente.TcsAmbienteConexao, Linx.Framework.BV'
        IdTcsAmbienteConexao = $tempConexao
        IdTcsAmbiente = $tempAmbiente
        IdTcsAplicativoConexao = [int]$conexaoModelo.IdTcsAplicativoConexao
        IdTcsBancoServidor = [int]$conexaoModelo.IdTcsBancoServidor
        IdConexaoDb = [int]$conexaoModelo.IdConexaoDb
        NomeConexao = 'ControleSistema'
        NomeBanco = [string]$conexaoModelo.NomeBanco
        NomeServidor = [string]$conexaoModelo.NomeServidor
        DescricaoBancoServidor = [string]$conexaoModelo.DescricaoBancoServidor
        StringConexao = [string]$conexaoModelo.StringConexao
        LxTipoServidor = [int]$conexaoModelo.LxTipoServidor
        LxTipoServidorName = [string]$conexaoModelo.LxTipoServidorName
        IdLinx = $idGpecon
        NomeEmpresa = $nomeEmpresa
        DescricaoAmbiente = $descricao
        DescricaoAplicacao = [string]$Aplicacao.DescricaoAplicacao
        DescricaoAplicativo = [string]$Aplicacao.DescricaoAplicativo
        entityAspect = New-Aspect -TypeName 'TcsAmbienteConexao:#Linx.Framework.BV.Ambiente' -State 'Added' -KeyProperty 'IdTcsAmbienteConexao'
    }
    Write-Host ("Gravando ambiente de configuracao {0} no banco {1}..." -f $descricao, $conexaoModelo.NomeBanco)
    [void](Invoke-LinxSave -Controller 'LinxFrameworkAmbiente' -Entities @($ambienteNovo, $conexaoNova) -Headers $Headers)
    $gravados = @(Invoke-LinxGet -Controller 'LinxFrameworkAmbiente' -Action 'GetTcsAmbienteByEntitySearchNoAssociations' -EntitySearch ("TcsAmbiente{IdLinx#==#" + (Format-SearchInt $idGpecon) + "}"))
    $novo = $gravados | Where-Object { [int]$_.IdAplicacao -eq [int]$Aplicacao.IdAplicacao -and [string]$_.DescricaoAmbiente -eq $descricao } | Select-Object -First 1
    if (-not $novo) {
        $novo = $gravados | Where-Object { [int]$_.IdAplicacao -eq [int]$Aplicacao.IdAplicacao -and $_.EmDesenvolvimento -ne $true } | Select-Object -First 1
    }
    if (-not $novo) {
        throw 'O Service nao retornou o ambiente de configuracao depois da gravacao.'
    }
    Write-Host "Ambiente de configuracao gravado. ID_TCS_AMBIENTE=$($novo.IdTcsAmbiente)"
    return $novo
}

function Add-AcessosAdminFaltantes {
    param([hashtable]$Headers)
    $acessosAdmin = @(Invoke-LinxGet -Controller 'LinxFrameworkUsuarioAutorizacao' -Action 'GetTcsUsuarioAcessoByEntitySearchNoAssociations' -EntitySearch ("TcsUsuarioAcesso{IdUsuario#==#" + (Format-SearchInt $idNovo) + "}"))
    $porAmbiente = @{}
    foreach ($acesso in $acessosAdmin) { $porAmbiente[[int]$acesso.IdTcsAmbiente] = $acesso }
    $faltam = @($ambientesSql | Where-Object { -not $porAmbiente.ContainsKey([int]$_.IdTcsAmbiente) })
    $padraoAntigo = @($acessosAdmin | Where-Object { $_.IndicaAcessoPadrao -eq $true -and [int]$_.IdTcsAmbiente -ne [int]$padraoId })
    $acessoPadraoNovo = $null
    if ($porAmbiente.ContainsKey([int]$padraoId) -and $porAmbiente[[int]$padraoId].IndicaAcessoPadrao -ne $true) {
        $acessoPadraoNovo = $porAmbiente[[int]$padraoId]
    }
    if ($faltam.Count -eq 0 -and $padraoAntigo.Count -eq 0 -and -not $acessoPadraoNovo) { return }

    $pai = [ordered]@{
        '$type' = 'Linx.Framework.BV.UsuarioAutorizacao.TcsUsuarioAutenticacao, Linx.Framework.BV'
        IdUsuario = $idNovo
        UidUsuario = [string]$criado.UidUsuario
        NomeAutenticacao = $LoginAdmin
        IdLinx = $idGpecon
    }
    foreach ($prop in @($criado.PSObject.Properties)) {
        if ($prop.Name -in @('$id', '$type', 'entityAspect', 'ConfirmacaoUsuario', 'ConfirmacaoUsuario1', 'TcsIdentidadeExternaList', 'TcsUsuarioAcessoList', 'TcsUsuarioGpeconList', 'LxPfjFisicaJuridicaName', 'LxTipoLogradouroName', 'TemporaryIdUsuario')) { continue }
        $valor = $prop.Value
        if ($null -eq $valor) { continue }
        if ($valor -is [System.Collections.IEnumerable] -and -not ($valor -is [string])) { continue }
        if ($valor -is [datetime]) {
            $pai[$prop.Name] = $valor.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
            continue
        }
        $escalar = $valor -is [string] -or $valor -is [bool] -or $valor -is [byte] -or $valor -is [int] -or $valor -is [int64] -or $valor -is [double] -or $valor -is [decimal] -or $valor -is [single] -or $valor -is [guid]
        if ($escalar) { $pai[$prop.Name] = $valor }
    }
    $pai['entityAspect'] = New-Aspect -TypeName 'TcsUsuarioAutenticacao:#Linx.Framework.BV.UsuarioAutorizacao' -State 'Modified'
    if ($faltam.Count -gt 0) {
        $lote = New-Object System.Collections.Generic.List[object]
        [void]$lote.Add($pai)
        $tempAcessoLocal = -1
        foreach ($ambiente in $faltam) {
            [void]$lote.Add((New-AcessoAdmin -Ambiente $ambiente -IdUsuario $idNovo -TempId $tempAcessoLocal -PadraoId $padraoId -AcessosDoAlvo $acessosAlvo))
            $tempAcessoLocal--
        }
        Write-Host ("Gravando {0} acessos que faltavam. Acesso padrao: ambiente {1}." -f $faltam.Count, $padraoId)
        [void](Invoke-LinxSave -Controller 'LinxFrameworkUsuarioAutorizacao' -Entities $lote.ToArray() -Headers $Headers)
    }
    $ajustesPadrao = @()
    foreach ($acesso in $padraoAntigo) { $ajustesPadrao += [pscustomobject]@{ Acesso = $acesso; Valor = $false; Original = $true } }
    if ($acessoPadraoNovo) { $ajustesPadrao += [pscustomobject]@{ Acesso = $acessoPadraoNovo; Valor = $true; Original = $false } }
    if ($ajustesPadrao.Count -eq 0) { return }
    $lotePadrao = New-Object System.Collections.Generic.List[object]
    [void]$lotePadrao.Add($pai)
    foreach ($ajuste in $ajustesPadrao) {
        $acesso = $ajuste.Acesso
        $aspecto = New-Aspect -TypeName 'TcsUsuarioAcesso:#Linx.Framework.BV.UsuarioAutorizacao' -State 'Modified'
        $aspecto.originalValuesMap = @{ IndicaAcessoPadrao = [bool]$ajuste.Original }
        $alterado = [ordered]@{
            '$type' = 'Linx.Framework.BV.UsuarioAutorizacao.TcsUsuarioAcesso, Linx.Framework.BV'
        }
        foreach ($prop in @($acesso.PSObject.Properties)) {
            if ($prop.Name -in @('$id', '$type', 'entityAspect', 'TcsUsuarioAutenticacao')) { continue }
            $valor = $prop.Value
            if ($null -eq $valor) { continue }
            if ($valor -is [System.Collections.IEnumerable] -and -not ($valor -is [string])) { continue }
            $escalar = $valor -is [string] -or $valor -is [bool] -or $valor -is [byte] -or $valor -is [int] -or $valor -is [int64] -or $valor -is [double] -or $valor -is [decimal] -or $valor -is [single] -or $valor -is [guid]
            if ($escalar) { $alterado[$prop.Name] = $valor }
        }
        $alterado['IndicaAcessoPadrao'] = [bool]$ajuste.Valor
        $alterado['entityAspect'] = $aspecto
        [void]$lotePadrao.Add($alterado)
    }
    Write-Host ("Acesso padrao anterior deixa de ser o padrao. Novo padrao: ambiente {0}." -f $padraoId)
    [void](Invoke-LinxSave -Controller 'LinxFrameworkUsuarioAutorizacao' -Entities $lotePadrao.ToArray() -Headers $Headers)
    $conferidos = @(Invoke-LinxGet -Controller 'LinxFrameworkUsuarioAutorizacao' -Action 'GetTcsUsuarioAcessoByEntitySearchNoAssociations' -EntitySearch ("TcsUsuarioAcesso{IdUsuario#==#" + (Format-SearchInt $idNovo) + "}"))
    $ainda = @($conferidos | Where-Object { $_.IndicaAcessoPadrao -eq $true -and [int]$_.IdTcsAmbiente -ne [int]$padraoId })
    $oDesejado = @($conferidos | Where-Object { [int]$_.IdTcsAmbiente -eq [int]$padraoId -and $_.IndicaAcessoPadrao -eq $true })
    if ($ainda.Count -gt 0 -or $oDesejado.Count -eq 0) {
        $ids = ($ainda | ForEach-Object { [string]$_.IdTcsAmbiente }) -join ', '
        throw "O acesso padrao nao ficou somente no ambiente $padraoId. Ainda marcados: $ids."
    }
}

function New-AcessoAdmin {
    param($Ambiente, $IdUsuario, $TempId, $PadraoId, $AcessosDoAlvo)
    $acessoAlvo = @($AcessosDoAlvo) | Where-Object { [int]$_.IdTcsAmbiente -eq $Ambiente.IdTcsAmbiente } | Select-Object -First 1
    $multi = $false
    if ($acessoAlvo -and $acessoAlvo.IndicaMultiGpecon -eq $true) { $multi = $true }
    return [ordered]@{
        '$type' = 'Linx.Framework.BV.UsuarioAutorizacao.TcsUsuarioAcesso, Linx.Framework.BV'
        IdTcsUsuarioAcesso = $TempId
        IdUsuario = $IdUsuario
        IdTcsAmbiente = $Ambiente.IdTcsAmbiente
        IdLinxEmpresa = $Ambiente.IdLinx
        IdTcsAplicativo = $Ambiente.IdTcsAplicativo
        IdAplicacaoAmbiente = $Ambiente.IdAplicacao
        DescricaoAmbiente = [string]$Ambiente.Descricao
        DescricaoAplicacao = [string]$Ambiente.DescricaoAplicacao
        EmDesenvolvimento = [bool]$Ambiente.EmDesenvolvimento
        IndicaAdministrador = $true
        IndicaMultiGpecon = $multi
        IndicaAcessoPadrao = ($Ambiente.IdTcsAmbiente -eq $PadraoId)
        entityAspect = New-Aspect -TypeName 'TcsUsuarioAcesso:#Linx.Framework.BV.UsuarioAutorizacao' -State 'Added' -KeyProperty 'IdTcsUsuarioAcesso'
    }
}

Write-Host "Service: $ServiceUrl"
Write-Host "Alvo: $LoginAlvo"

$usuarios = Invoke-LinxGet -Controller 'LinxFrameworkUsuarioAutorizacao' -Action 'GetTcsUsuarioAutenticacaoByEntitySearchNoAssociations' -EntitySearch ("TcsUsuarioAutenticacao{NomeAutenticacao#==#" + (Format-SearchText $LoginAlvo) + "}")
$alvo = $usuarios | Where-Object { $_.NomeAutenticacao -eq $LoginAlvo } | Select-Object -First 1
if (-not $alvo) {
    throw "Usuario alvo nao encontrado: $LoginAlvo"
}

$idGpecon = [int]$alvo.IdLinx
$uidEmpresa = [string]$alvo.UidEmpresa
$nomeEmpresa = [string]$alvo.NomeEmpresa
$empresaGpecon = @(Invoke-LinxGet -Controller 'LinxFrameworkEmpresa' -Action 'GetTcsEmpresaAutenticacaoByEntitySearchNoAssociations' -EntitySearch ("TcsEmpresaAutenticacao{IdLinx#==#" + (Format-SearchInt $idGpecon) + "}")) | Where-Object { [int]$_.IdLinx -eq $idGpecon } | Select-Object -First 1
if ($empresaGpecon) {
    if ([string]::IsNullOrWhiteSpace($uidEmpresa)) { $uidEmpresa = [string]$empresaGpecon.UidEmpresa }
    if ([string]::IsNullOrWhiteSpace($nomeEmpresa)) { $nomeEmpresa = [string]$empresaGpecon.NomeEmpresa }
}
if (-not $NomeAdmin) { $NomeAdmin = 'Admin ' + [string]$alvo.NomeUsuario }
if (-not $Email) { $Email = ($LoginAdmin -replace '[^a-zA-Z0-9\.\-]', '') + '@example.com' }
if ($Email -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') {
    throw "E-mail invalido para o Membership: $Email. Informe -Email com um endereco valido."
}

$jaExiste = Invoke-LinxGet -Controller 'LinxFrameworkUsuarioAutorizacao' -Action 'GetTcsUsuarioAutenticacaoByEntitySearchNoAssociations' -EntitySearch ("TcsUsuarioAutenticacao{NomeAutenticacao#==#" + (Format-SearchText $LoginAdmin) + "}")
$criado = $jaExiste | Where-Object { $_.NomeAutenticacao -eq $LoginAdmin } | Select-Object -First 1

Write-Host "Empresa: $idGpecon - $nomeEmpresa"
Write-Host "Novo admin: $LoginAdmin"
Write-Host "E-mail: $Email"

$empresas = New-Object System.Collections.Generic.List[int]
[void]$empresas.Add($idGpecon)
$vinculos = @(Invoke-LinxGet -Controller 'LinxFrameworkEmpresa' -Action 'GetTcsEmpresaGpeconByEntitySearchNoAssociations' -EntitySearch ("TcsEmpresaGpecon{IdGrupoEconomico#==#" + (Format-SearchInt $idGpecon) + "}"))
foreach ($vinculo in $vinculos) {
    $idMembro = 0
    [void][int]::TryParse("$($vinculo.IdLinxGpecon)", [ref]$idMembro)
    if ($idMembro -gt 0 -and -not $empresas.Contains($idMembro)) {
        [void]$empresas.Add($idMembro)
    }
}

$ambientes = New-Object System.Collections.Generic.List[object]
foreach ($idEmpresa in $empresas) {
    $lista = @(Invoke-LinxGet -Controller 'LinxFrameworkEmpresa' -Action 'GetTcsAmbienteByEntitySearchNoAssociations' -EntitySearch ("TcsAmbiente{IdLinx#==#" + (Format-SearchInt $idEmpresa) + "}"))
    foreach ($ambiente in $lista) {
        if ($ambiente.EmDesenvolvimento -eq $true) { continue }
        if (-not ($ambientes | Where-Object { $_.IdTcsAmbiente -eq $ambiente.IdTcsAmbiente })) {
            [void]$ambientes.Add($ambiente)
        }
    }
}

$acessosAlvo = @(Invoke-LinxGet -Controller 'LinxFrameworkUsuarioAutorizacao' -Action 'GetTcsUsuarioAcessoByEntitySearchNoAssociations' -EntitySearch ("TcsUsuarioAcesso{IdUsuario#==#" + (Format-SearchInt $alvo.IdUsuario) + "}"))
foreach ($acesso in $acessosAlvo) {
    $idAcesso = 0
    [void][int]::TryParse("$($acesso.IdTcsAmbiente)", [ref]$idAcesso)
    if ($idAcesso -le 0) { continue }
    if ($ambientes | Where-Object { [int]$_.IdTcsAmbiente -eq $idAcesso }) { continue }
    $extra = @(Invoke-LinxGet -Controller 'LinxFrameworkEmpresa' -Action 'GetTcsAmbienteByEntitySearchNoAssociations' -EntitySearch ("TcsAmbiente{IdTcsAmbiente#==#" + (Format-SearchInt $idAcesso) + "}")) | Select-Object -First 1
    if ($extra -and $extra.EmDesenvolvimento -ne $true) {
        [void]$ambientes.Add($extra)
    }
}
if ($ambientes.Count -eq 0) {
    throw "Nenhum ambiente ativo encontrado para a empresa $idGpecon."
}

$script:CriouConfiguracao = $false
$script:IdConfiguracao = 0
$script:PlanejaConfiguracao = $false
$aplicacaoConfig = Get-AplicacaoConfiguracao
if (-not $aplicacaoConfig) {
    Write-Host 'Aplicacao Configuracao nao encontrada neste Service. Nenhum ambiente de configuracao sera criado.'
}
elseif (Test-EmpresasTemConfiguracao -Aplicacao $aplicacaoConfig) {
    Write-Host 'A empresa ja tem ambiente de configuracao.'
}
else {
    $modeloConfig = Get-ModeloConfiguracao -Aplicacao $aplicacaoConfig
    if (-not $modeloConfig) {
        throw 'Nao ha ambiente de Configuracao com conexao ControleSistema para usar como modelo.'
    }
    $nomeConfig = ("{0} ({1})" -f [string]$aplicacaoConfig.DescricaoAplicativo, $nomeEmpresa)
    Write-Host ("Empresa sem ambiente de configuracao. Sera criado {0}, banco {1}, a partir do ambiente {2}." -f $nomeConfig, $modeloConfig.Conexao.NomeBanco, $modeloConfig.Ambiente.IdTcsAmbiente)
    if ($Confirmar) {
        $idAmbienteExistente = [int]($ambientes | Select-Object -First 1).IdTcsAmbiente
        $headerConfig = @{
            CurrentUser = [string]$alvo.UidUsuario
            CurrentCompany = $uidEmpresa
            EconomicGroup = $uidEmpresa
            Environment = "$idAmbienteExistente"
        }
        $ambienteConfig = Add-AmbienteConfiguracao -Aplicacao $aplicacaoConfig -Modelo $modeloConfig -Headers $headerConfig
        [void]$ambientes.Add($ambienteConfig)
        $script:CriouConfiguracao = $true
        $script:IdConfiguracao = [int]$ambienteConfig.IdTcsAmbiente
    }
    else {
        $script:PlanejaConfiguracao = $true
    }
}

$ambientesSql = @()
foreach ($ambiente in ($ambientes | Sort-Object IdTcsAmbiente)) {
    $conexao = Get-ConexaoControleSistema -IdTcsAmbiente ([int]$ambiente.IdTcsAmbiente)
    $servidor = ''
    $banco = ''
    $temString = $false
    $analitico = $false
    if ($conexao) {
        $servidor = [string]$conexao.NomeServidor
        $banco = [string]$conexao.NomeBanco
        $stringConexao = [string]$conexao.StringConexao
        if ([string]::IsNullOrWhiteSpace($stringConexao)) {
            $idBanco = 0
            [void][int]::TryParse("$($conexao.IdTcsBancoServidor)", [ref]$idBanco)
            if ($idBanco -gt 0) {
                $bancoSrv = @(Invoke-LinxGet -Controller 'LinxFrameworkConexao' -Action 'GetTcsBancoServidorByEntitySearchNoAssociations' -EntitySearch ("TcsBancoServidor{IdTcsBancoServidor#==#" + (Format-SearchInt $idBanco) + "}")) | Where-Object { [int]$_.IdTcsBancoServidor -eq $idBanco } | Select-Object -First 1
                if ($bancoSrv) {
                    if ([string]::IsNullOrWhiteSpace($servidor)) { $servidor = [string]$bancoSrv.NomeServidor }
                    if ([string]::IsNullOrWhiteSpace($banco)) { $banco = [string]$bancoSrv.NomeBanco }
                    $stringConexao = [string]$bancoSrv.StringConexao
                }
            }
        }
        $texto = ($stringConexao + ' ' + $servidor + ' ' + $banco)
        $temString = -not [string]::IsNullOrWhiteSpace($stringConexao)
        $analitico = $texto -match 'asazure'
    }
    $idLinxAmbiente = 0
    [void][int]::TryParse("$($ambiente.IdLinx)", [ref]$idLinxAmbiente)
    if ($idLinxAmbiente -le 0) { $idLinxAmbiente = $idGpecon }
    $idAplicativo = 0
    $idAplicacao = 0
    $acessoDoAlvo = $acessosAlvo | Where-Object { [int]$_.IdTcsAmbiente -eq [int]$ambiente.IdTcsAmbiente } | Select-Object -First 1
    if ($acessoDoAlvo) {
        [void][int]::TryParse("$($acessoDoAlvo.IdTcsAplicativo)", [ref]$idAplicativo)
        [void][int]::TryParse("$($acessoDoAlvo.IdAplicacaoAmbiente)", [ref]$idAplicacao)
    }
    if ($idAplicativo -le 0 -or $idAplicacao -le 0) {
        $resolvido = Get-AplicativoAmbiente -IdTcsAmbiente ([int]$ambiente.IdTcsAmbiente)
        if ($idAplicativo -le 0) { $idAplicativo = [int]$resolvido.IdTcsAplicativo }
        if ($idAplicacao -le 0) { $idAplicacao = [int]$resolvido.IdAplicacao }
    }
    $uidAmbiente = [string]$ambiente.UidEmpresa
    if ([string]::IsNullOrWhiteSpace($uidAmbiente)) {
        if ($idLinxAmbiente -eq $idGpecon) { $uidAmbiente = $uidEmpresa }
        else { $uidAmbiente = Get-UidEmpresa -IdLinx $idLinxAmbiente }
    }
    if ([string]::IsNullOrWhiteSpace($uidAmbiente)) { $uidAmbiente = $uidEmpresa }
    $item = [pscustomobject]@{
        IdTcsAmbiente = [int]$ambiente.IdTcsAmbiente
        Descricao = [string]$ambiente.DescricaoAmbiente
        Servidor = $servidor
        Banco = $banco
        IdLinx = $idLinxAmbiente
        IdTcsAplicativo = $idAplicativo
        IdAplicacao = $idAplicacao
        DescricaoAplicacao = [string]$ambiente.DescricaoAplicacao
        EmDesenvolvimento = ($ambiente.EmDesenvolvimento -eq $true)
        UidEmpresa = $uidAmbiente
        ReplicaAplicacao = ($conexao -and $temString -and -not $analitico)
    }
    $ambientesSql += $item
    if ($item.IdLinx -ne $idGpecon -and $item.UidEmpresa -eq $uidEmpresa) {
        Write-Host "Ambiente $($item.IdTcsAmbiente): empresa $($item.IdLinx) sem UID proprio. A regra pode sair no grupo economico."
    }
    if ($item.IdTcsAplicativo -le 0) {
        Write-Host "Ambiente $($item.IdTcsAmbiente): aplicativo nao identificado. Os modulos do portal dessa empresa entram sem filtro de aplicativo."
    }
    if ($item.ReplicaAplicacao) { $marca = 'aplicacao' }
    elseif (-not $conexao) { $marca = 'sem conexao de aplicacao' }
    elseif ($analitico) { $marca = 'banco analitico, sem regra de modulo' }
    else { $marca = 'conexao sem texto, somente portal' }
    Write-Host ("Ambiente {0} {1} [{2}] empresa={3} aplicativo={4} banco={5}" -f $item.IdTcsAmbiente, $item.Descricao, $marca, $item.IdLinx, $item.IdTcsAplicativo, $item.Banco)
}

$padraoId = $null
$comPadrao = $acessosAlvo | Where-Object { $_.IndicaAcessoPadrao -eq $true -and ($ambientesSql.IdTcsAmbiente -contains [int]$_.IdTcsAmbiente) } | Select-Object -First 1
if ($comPadrao) { $padraoId = [int]$comPadrao.IdTcsAmbiente }
if (-not $padraoId) { $padraoId = [int]($ambientesSql | Select-Object -First 1).IdTcsAmbiente }
$configItem = $null
if ($aplicacaoConfig) {
    $configItem = $ambientesSql | Where-Object { [int]$_.IdAplicacao -eq [int]$aplicacaoConfig.IdAplicacao } | Select-Object -First 1
}
if ($configItem) {
    $padraoId = [int]$configItem.IdTcsAmbiente
    Write-Host "Acesso padrao do admin: ambiente de configuracao $padraoId. O login alvo nao muda."
}
elseif ($script:PlanejaConfiguracao) {
    Write-Host 'Com -Confirmar o acesso padrao do admin passa a ser o ambiente de configuracao novo. O login alvo nao muda.'
}

$modulosCatalogo = @(Invoke-LinxGet -Controller 'LinxFrameworkModuloAutorizacao' -Action 'GetTcsModuloAutorizacaoNoAssociations')
$modulosEmpresa = @(Invoke-LinxGet -Controller 'LinxFrameworkEmpresa' -Action 'GetTcsEmpresaModuloByEntitySearchNoAssociations' -EntitySearch ("TcsEmpresaModulo{IdLinx#==#" + (Format-SearchInt $idGpecon) + "}"))
$idsEmpresa = @($modulosEmpresa | ForEach-Object { [int64]$_.IdModulo })
$script:CacheIdsEmpresaModulo[$idGpecon] = $idsEmpresa
$modulosNovos = @($modulosCatalogo | Where-Object { $idsEmpresa -notcontains [int64]$_.IdModulo })
Write-Host ("Modulos do catalogo: {0}. Vinculos atuais da empresa: {1}. A liberar: {2}." -f $modulosCatalogo.Count, $modulosEmpresa.Count, $modulosNovos.Count)
Write-Host ("Acesso padrao: ambiente {0}. Acessos de administrador: {1}." -f $padraoId, $ambientesSql.Count)

foreach ($ambiente in $ambientesSql) {
    if (-not $ambiente.ReplicaAplicacao) { continue }
    $headersApp = @{
        CurrentCompany = [string]$ambiente.UidEmpresa
        EconomicGroup = $uidEmpresa
        Environment = "$($ambiente.IdTcsAmbiente)"
    }
    try {
        $modulosApp = @(Invoke-LinxGet -Controller 'LinxFrameworkModulo' -Action 'GetTcsModuloNoAssociations' -Headers $headersApp)
        $ativos = @($modulosApp | Where-Object { $_.Inativo -ne $true })
        $portal = @(Get-ModulosPortalAmbiente -IdLinx $ambiente.IdLinx -IdAplicativo $ambiente.IdTcsAplicativo -Catalogo $modulosCatalogo)
        Write-Host ("Ambiente {0}: empresa {1}, aplicativo {2}, {3} modulos locais e {4} do portal." -f $ambiente.IdTcsAmbiente, $ambiente.IdLinx, $ambiente.IdTcsAplicativo, $ativos.Count, $portal.Count)
    }
    catch {
        Write-Host ("Ambiente {0}: leitura dos modulos do aplicativo falhou. {1}" -f $ambiente.IdTcsAmbiente, $_.Exception.Message)
    }
}

$comReplica = @($ambientesSql | Where-Object { $_.ReplicaAplicacao })
$semReplica = @($ambientesSql | Where-Object { -not $_.ReplicaAplicacao })
if ($semReplica.Count -gt 0) {
    Write-Host 'Ambientes sem conexao de aplicacao recebem administrador no portal. A replica para o banco padrao do Service nao e disparada.'
}

if (-not $Confirmar) {
    Write-Host 'SIMULACAO: nada foi gravado. Com -Confirmar o ambiente de configuracao que faltar e criado, as regras saem na empresa de cada ambiente e o cache de modulos e limpo.'
    return
}

$headerSessao = @{
    CurrentUser = [string]$alvo.UidUsuario
    CurrentCompany = $uidEmpresa
    EconomicGroup = $uidEmpresa
    Environment = "$padraoId"
}

if ($criado) {
    $idNovo = [int64]$criado.IdUsuario
    $headerSessao['CurrentUser'] = [string]$criado.UidUsuario
    Write-Host "Login $LoginAdmin ja existe. ID_USUARIO=$idNovo. Modulos da empresa e regras que faltam serao gravados."
}
else {
$tempUsuario = -1
$agora = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
$uidNovo = [guid]::NewGuid().ToString()
$lxPfj = 1
if ($alvo.LxPfjFisicaJuridica) { $lxPfj = [int]$alvo.LxPfjFisicaJuridica }

$usuarioNovo = [ordered]@{
    '$type' = 'Linx.Framework.BV.UsuarioAutorizacao.TcsUsuarioAutenticacao, Linx.Framework.BV'
    IdUsuario = $tempUsuario
    UidUsuario = $uidNovo
    NomeAutenticacao = $LoginAdmin
    NomeCurtoUsuario = $LoginAdmin.Substring(0, [Math]::Min(60, $LoginAdmin.Length))
    NomeUsuario = $NomeAdmin
    NomeEmpresa = $nomeEmpresa
    UidEmpresa = $uidEmpresa
    Inativo = $false
    VigenciaInicial = '2000-01-01T00:00:00.000Z'
    VigenciaFinal = '2099-12-31T00:00:00.000Z'
    DataExpiracaoSenha = '2099-12-31T00:00:00.000Z'
    DataCadastro = $agora
    Email = $Email
    IdLinx = $idGpecon
    LxPfjFisicaJuridica = $lxPfj
    AutenticacaoWindows = $false
    IndicaAcessoSuporte = $false
    IndicaUsuarioServico = $false
    CriaUsuario = $false
    GeraSenhaUsuario = $false
    ConfirmacaoUsuario = $Senha
    ConfirmacaoUsuario1 = $Senha
    entityAspect = New-Aspect -TypeName 'TcsUsuarioAutenticacao:#Linx.Framework.BV.UsuarioAutorizacao' -State 'Added' -KeyProperty 'IdUsuario'
}

$entidades = New-Object System.Collections.Generic.List[object]
[void]$entidades.Add($usuarioNovo)
$tempAcesso = -1
foreach ($ambiente in $comReplica) {
    [void]$entidades.Add((New-AcessoAdmin -Ambiente $ambiente -IdUsuario $tempUsuario -TempId $tempAcesso -PadraoId $padraoId -AcessosDoAlvo $acessosAlvo))
    $tempAcesso--
}

Write-Host 'Gravando o login...'
[void](Invoke-LinxSave -Controller 'LinxFrameworkUsuarioAutorizacao' -Entities $entidades.ToArray() -Headers $headerSessao)
$criado = @(Invoke-LinxGet -Controller 'LinxFrameworkUsuarioAutorizacao' -Action 'GetTcsUsuarioAutenticacaoByEntitySearchNoAssociations' -EntitySearch ("TcsUsuarioAutenticacao{NomeAutenticacao#==#" + (Format-SearchText $LoginAdmin) + "}")) | Where-Object { $_.NomeAutenticacao -eq $LoginAdmin } | Select-Object -First 1
if (-not $criado) {
    throw 'O Service nao retornou o admin depois da gravacao.'
}
$idNovo = [int64]$criado.IdUsuario
Write-Host "Admin gravado. ID_USUARIO=$idNovo UID=$($criado.UidUsuario)"

if ($semReplica.Count -gt 0) {
    $paiPortal = [ordered]@{
        '$type' = 'Linx.Framework.BV.UsuarioAutorizacao.TcsUsuarioAutenticacao, Linx.Framework.BV'
        IdUsuario = $idNovo
        UidUsuario = [string]$criado.UidUsuario
        NomeAutenticacao = $LoginAdmin
        IdLinx = $idGpecon
        entityAspect = New-Aspect -TypeName 'TcsUsuarioAutenticacao:#Linx.Framework.BV.UsuarioAutorizacao' -State 'Unchanged'
    }
    $loteAcesso = New-Object System.Collections.Generic.List[object]
    [void]$loteAcesso.Add($paiPortal)
    foreach ($ambiente in $semReplica) {
        [void]$loteAcesso.Add((New-AcessoAdmin -Ambiente $ambiente -IdUsuario $idNovo -TempId $tempAcesso -PadraoId $padraoId -AcessosDoAlvo $acessosAlvo))
        $tempAcesso--
    }
    Write-Host "Gravando $($semReplica.Count) acessos de administrador no portal..."
    [void](Invoke-LinxSave -Controller 'LinxFrameworkUsuarioAutorizacao' -Entities $loteAcesso.ToArray() -Headers $headerSessao)
}

}

Add-AcessosAdminFaltantes -Headers $headerSessao

if ($modulosNovos.Count -gt 0) {
    Write-Host "Liberando $($modulosNovos.Count) modulos para a empresa..."
    Save-ModulosEmpresa -Modulos $modulosNovos -Headers $headerSessao -Empresa $empresaGpecon
    $script:CacheIdsEmpresaModulo.Remove($idGpecon)
}

foreach ($ambiente in $ambientesSql) {
    if (-not $ambiente.ReplicaAplicacao) {
        Write-Host "Ambiente $($ambiente.IdTcsAmbiente): sem banco de aplicacao SQL, regras de modulo nao enviadas."
        continue
    }
    $headersGrupo = @{
        CurrentUser = [string]$criado.UidUsuario
        CurrentCompany = $uidEmpresa
        EconomicGroup = $uidEmpresa
        Environment = "$($ambiente.IdTcsAmbiente)"
    }
    $headersApp = @{
        CurrentUser = [string]$criado.UidUsuario
        CurrentCompany = [string]$ambiente.UidEmpresa
        EconomicGroup = $uidEmpresa
        Environment = "$($ambiente.IdTcsAmbiente)"
    }
    try {
        $usuarioApp = @(Invoke-LinxGet -Controller 'LinxFrameworkUsuario' -Action 'GetTcsUsuarioByEntitySearchNoAssociations' -EntitySearch ("TcsUsuario{IdUsuario#==#" + (Format-SearchInt $idNovo) + "}") -Headers $headersGrupo) | Where-Object { [int64]$_.IdUsuario -eq $idNovo } | Select-Object -First 1
        if (-not $usuarioApp) {
            Write-Host "Ambiente $($ambiente.IdTcsAmbiente): usuario nao replicado no banco $($ambiente.Banco)."
            continue
        }
        $modulosApp = @(Invoke-LinxGet -Controller 'LinxFrameworkModulo' -Action 'GetTcsModuloNoAssociations' -Headers $headersApp)
        $portal = @(Get-ModulosPortalAmbiente -IdLinx $ambiente.IdLinx -IdAplicativo $ambiente.IdTcsAplicativo -Catalogo $modulosCatalogo)
        $regras = @(Invoke-LinxGet -Controller 'LinxFrameworkUsuario' -Action 'GetTcsUsuarioRegraModuloByEntitySearchNoAssociations' -EntitySearch ("TcsUsuarioRegraModulo{IdUsuario#==#" + (Format-SearchInt $idNovo) + "}") -Headers $headersApp)
        $idsRegra = @{}
        foreach ($regra in $regras) { $idsRegra[[int64]$regra.IdModulo] = $true }
        $vistos = @{}
        $faltantes = New-Object System.Collections.Generic.List[object]
        foreach ($modulo in @($modulosApp | Where-Object { $_.Inativo -ne $true })) {
            $idModulo = [int64]$modulo.IdModulo
            if ($idsRegra.ContainsKey($idModulo) -or $vistos.ContainsKey($idModulo)) { continue }
            $vistos[$idModulo] = $true
            [void]$faltantes.Add($modulo)
        }
        foreach ($modulo in $portal) {
            $idModulo = [int64]$modulo.IdModulo
            if ($idsRegra.ContainsKey($idModulo) -or $vistos.ContainsKey($idModulo)) { continue }
            $vistos[$idModulo] = $true
            [void]$faltantes.Add($modulo)
        }
        if ($faltantes.Count -eq 0) {
            Write-Host "Ambiente $($ambiente.IdTcsAmbiente): acesso total ja coberto na empresa $($ambiente.IdLinx)."
            continue
        }
        Write-Host "Ambiente $($ambiente.IdTcsAmbiente): gravando acesso total em $($faltantes.Count) modulos da empresa $($ambiente.IdLinx)..."
        Save-RegrasModulo -Ambiente $ambiente -IdUsuario $idNovo -UidUsuario ([string]$criado.UidUsuario) -Nome $NomeAdmin -Modulos $faltantes.ToArray() -Headers $headersApp -Usuario $usuarioApp
    }
    catch {
        $mensagem = [string]$_.Exception.Message
        if ($mensagem.Length -gt 500) { $mensagem = $mensagem.Substring(0, 500) }
        Write-Host "Ambiente $($ambiente.IdTcsAmbiente): $mensagem"
    }
    Save-GrupoModuloPadrao -Ambiente $ambiente -UidUsuario ([string]$criado.UidUsuario)
}

Clear-UserModulesCache
Write-Host "Gravado. Entre com $LoginAdmin no ambiente $padraoId da empresa $nomeEmpresa."
