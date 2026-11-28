# FpsSafety — Guard, ledger e mudanças reversíveis com verificação.
# Regras: docs/SPEC.md (R-01..R-06). Nenhuma função aqui interage com processos de jogos.
Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot '..\lib\FpsCommon.ps1')

# ============================================================ utilidades
function Get-FpsProp($o, [string]$n, $default = $null) {
    # Arrays são devolvidos intactos (inclusive vazios) — evita o desenrolar do pipeline (revisão #10).
    $v = $default
    if ($null -ne $o) {
        if ($o -is [System.Collections.IDictionary]) { if ($o.Contains($n)) { $v = $o[$n] } }
        else { $p = $o.PSObject.Properties[$n]; if ($p) { $v = $p.Value } }
    }
    if ($v -is [array]) { return , $v }
    return $v
}

# ============================================================ Lista de bloqueio (revisão #2) — sem override
$script:DeniedServices = @('WinDefend', 'WdNisSvc', 'WdNisDrv', 'WdFilter', 'WdBoot', 'Sense', 'SecurityHealthService', 'wscsvc', 'mpssvc', 'BFE',
    'vgc', 'vgk', 'BEService', 'BEDaisy', 'sen_service', 'EasyAntiCheat', 'EasyAntiCheat_EOS', 'FACEIT', 'faceit', 'TrustedInstaller', 'EventLog', 'CryptSvc')
$script:DeniedRegPrefixes = @(
    'SYSTEM\CurrentControlSet\Control\DeviceGuard', 'SYSTEM\CurrentControlSet\Control\CI', 'SYSTEM\CurrentControlSet\Control\SecureBoot',
    'SYSTEM\CurrentControlSet\Control\Lsa', 'SYSTEM\CurrentControlSet\Control\SecurityProviders', 'SYSTEM\CurrentControlSet\Control\Session Manager\Kernel',
    'SOFTWARE\Microsoft\Windows Defender', 'SOFTWARE\Policies\Microsoft\Windows Defender', 'SOFTWARE\Policies\Microsoft\Windows\DeviceGuard',
    'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options', 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon',
    'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System', 'SOFTWARE\Microsoft\Windows Defender Security Center')
$script:AllowedGroupSids = @('S-1-5-32-559')   # Performance Log Users
$script:AllowedHkcuPrefixes = @('Software\Microsoft\GameBar', 'System\GameConfigStore', 'Software\Microsoft\Windows\CurrentVersion\GameDVR',
    'Software\Microsoft\DirectX\UserGpuPreferences', 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved', 'Software\FPSAgentTest', 'Software\FPSAgentE2E')
$script:AllowedHklmPrefixes = @('SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved', 'SOFTWARE\FPSAgentTest', 'SOFTWARE\FPSAgentE2E')

function Get-FpsDeniedServiceNames {
    $n = @($script:DeniedServices)
    try { foreach ($gp in @(Get-FpsAllGameProfiles)) { $n += @($gp.anticheat.blocking_services) } } catch { }
    return , @($n | ForEach-Object { $_.ToLowerInvariant() } | Select-Object -Unique)
}

function Assert-FpsTargetAllowed([string]$Type, $Spec) {
    switch ($Type) {
        'service' {
            $name = ([string](Get-FpsProp $Spec 'Name')).ToLowerInvariant()
            if ((Get-FpsDeniedServiceNames) -contains $name -or $name -like 'easyanticheat*' -or $name -like 'be*service*' -or $name -like 'sen_*') {
                throw "NEGADO: '$name' é serviço de anti-cheat/segurança — nunca alterado por esta ferramenta." }
        }
        'registry' {
            $rp = Split-FpsRegPath (Get-FpsProp $Spec 'Path')
            # Lista de PERMISSÃO (revisão C1): só as chaves que o produto usa, mais as raízes de teste. A lista de bloqueio abaixo continua valendo.
            $allow = if ($rp.Hive -eq [Microsoft.Win32.RegistryHive]::LocalMachine) { $script:AllowedHklmPrefixes } else { $script:AllowedHkcuPrefixes }
            $okPrefix = $false
            foreach ($a in $allow) {
                $isTestRoot = ($a -match 'FPSAgent(Test|E2E)$')
                if ($rp.Sub.Equals($a, [StringComparison]::OrdinalIgnoreCase) -or $rp.Sub.StartsWith($a + '\', [StringComparison]::OrdinalIgnoreCase) -or ($isTestRoot -and $rp.Sub.StartsWith($a, [StringComparison]::OrdinalIgnoreCase))) { $okPrefix = $true; break }
            }
            if (-not $okPrefix) { throw "NEGADO: chave fora da lista de permissão do FPS Agent ($($rp.Hive)\$($rp.Sub))." }
            if ($rp.Hive -eq [Microsoft.Win32.RegistryHive]::LocalMachine) {
                $sub = $rp.Sub -replace '^(?i)SYSTEM\\ControlSet\d{3}', 'SYSTEM\CurrentControlSet'
                foreach ($p in $script:DeniedRegPrefixes) { if ($sub.StartsWith($p, [StringComparison]::OrdinalIgnoreCase)) { throw "NEGADO: chave de segurança protegida ($p)." } }
                if ($sub -match '^(?i)SYSTEM\\CurrentControlSet\\Services\\([^\\]+)') {
                    $svc = $Matches[1].ToLowerInvariant()
                    if ((Get-FpsDeniedServiceNames) -contains $svc) { throw "NEGADO: configuração do serviço protegido '$svc'." }
                }
            }
            if ($rp.Sub -match '(?i)\\Policies\\Microsoft\\Windows Defender') { throw "NEGADO: política do Defender." }
        }
        'localgroup' {
            $g = [string](Get-FpsProp $Spec 'GroupSid')
            if ($script:AllowedGroupSids -notcontains $g) { throw "NEGADO: só é permitido o grupo Performance Log Users (S-1-5-32-559); recebido $g." }
        }
    }
}

function Get-FpsTargetKey([string]$Type, $Spec) {
    switch ($Type) {
        'registry' { $rp = Split-FpsRegPath (Get-FpsProp $Spec 'Path'); return ("registry|{0}|{1}|{2}" -f $rp.Hive, $rp.Sub.ToLowerInvariant(), ([string](Get-FpsProp $Spec 'Name' '')).ToLowerInvariant()) }
        'ini' { return ("ini|{0}|{1}|{2}" -f ([string](Get-FpsProp $Spec 'File')).ToLowerInvariant(), ([string](Get-FpsProp $Spec 'Section')).ToLowerInvariant(), ([string](Get-FpsProp $Spec 'Key')).ToLowerInvariant()) }
        'powerplan' { return 'powerplan|active' }
        'service' { return ("service|{0}" -f ([string](Get-FpsProp $Spec 'Name')).ToLowerInvariant()) }
        'localgroup' { return ("localgroup|{0}|{1}" -f (Get-FpsProp $Spec 'GroupSid'), (Get-FpsProp $Spec 'MemberSid')) }
    }
}

$script:ActiveStatuses = @('applied', 'verify_failed', 'apply_failed_rollback_failed', 'apply_failed_rollback_unverified', 'prepared_only', 'restore_failed', 'restore_verify_failed')

function ConvertTo-FpsCompareString($v) {
    if ($null -eq $v) { return '<null>' }
    if ($v -is [string]) { return 's:' + $v }
    if ($v -is [bool]) { return 'b:' + $v }
    if ($v -is [System.Collections.IEnumerable]) { return 'a:' + ((@($v) | ForEach-Object { ConvertTo-FpsCompareString $_ }) -join [char]1) }
    if ($v -is [ValueType]) { return 'n:' + ([decimal]$v).ToString([Globalization.CultureInfo]::InvariantCulture) }
    return 'o:' + [string]$v
}

function Compare-FpsState($Actual, $Expected) {
    # Verdadeiro se cada campo de $Expected é igual em $Actual. Retorna lista de divergências.
    $diffs = New-Object System.Collections.ArrayList
    $keys = if ($Expected -is [System.Collections.IDictionary]) { @($Expected.Keys) } else { @($Expected.PSObject.Properties | ForEach-Object Name) }
    foreach ($k in $keys) {
        $a = ConvertTo-FpsCompareString (Get-FpsProp $Actual $k)
        $e = ConvertTo-FpsCompareString (Get-FpsProp $Expected $k)
        if ($a -ne $e) { [void]$diffs.Add("$k`: esperado=$e atual=$a") }
    }
    return $diffs.ToArray()   # vazio => nenhuma saída; chamadores usam @(...)
}

# ============================================================ Guard (R-01)
function Get-FpsAllGameProfiles {
    $dir = Join-Path (Get-FpsRoot) 'games'
    $files = @(Get-ChildItem -LiteralPath $dir -Filter *.json -ErrorAction Stop)
    if ($files.Count -eq 0) { throw "Nenhum perfil de jogo em $dir" }
    foreach ($f in $files) { Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json }
}

function Test-FpsGameClosed {
    <# Verifica TODOS os perfis de jogo. Falha fechado: qualquer erro => Closed=$false.
       -ProcessNames/-RunningServices: listas simuladas (testes). A variável de ambiente
       FPSAGENT_TEST_EXTRA_PROCESSES só ADICIONA processos (nunca remove) — torna o Guard mais estrito. #>
    [CmdletBinding()]
    param([string[]]$ProcessNames, [string[]]$RunningServices)
    $res = [ordered]@{ Closed = $false; Blockers = @(); Warnings = @(); Error = $null }
    try {
        $profiles = @(Get-FpsAllGameProfiles)
        if ($null -eq $ProcessNames) { $ProcessNames = @(Get-Process -ErrorAction Stop | ForEach-Object { $_.ProcessName + '.exe' }) }
        if ($null -eq $RunningServices) { $RunningServices = @(Get-CimInstance Win32_Service -Filter "State='Running'" -ErrorAction Stop | ForEach-Object { $_.Name }) }
        if ($env:FPSAGENT_TEST_EXTRA_PROCESSES) { $ProcessNames = @($ProcessNames) + @($env:FPSAGENT_TEST_EXTRA_PROCESSES -split ';' | Where-Object { $_ }) }
        $procSet = @{}; foreach ($p in $ProcessNames) { $procSet[$p.ToLowerInvariant()] = $p }
        $svcSet = @{}; foreach ($s in $RunningServices) { $svcSet[$s.ToLowerInvariant()] = $s }
        $blockers = New-Object System.Collections.ArrayList; $warnings = New-Object System.Collections.ArrayList
        foreach ($gp in $profiles) {
            foreach ($n in @($gp.anticheat.blocking_processes)) { if ($procSet.ContainsKey($n.ToLowerInvariant())) { [void]$blockers.Add("processo $n ($($gp.id))") } }
            foreach ($n in @($gp.anticheat.blocking_services)) { if ($svcSet.ContainsKey($n.ToLowerInvariant())) { [void]$blockers.Add("serviço $n ($($gp.id))") } }
            foreach ($n in @($gp.anticheat.warning_processes)) { if ($procSet.ContainsKey($n.ToLowerInvariant())) { [void]$warnings.Add("processo $n ($($gp.id))") } }
        }
        $res.Blockers = @($blockers | Select-Object -Unique)
        $res.Warnings = @($warnings | Select-Object -Unique)
        $res.Closed = ($res.Blockers.Count -eq 0)
    } catch {
        $res.Closed = $false; $res.Error = "Guard falhou fechado: $($_.Exception.Message)"
    }
    return [pscustomobject]$res
}

function Assert-FpsGameClosed {
    $g = Test-FpsGameClosed
    if (-not $g.Closed) {
        $why = if ($g.Error) { $g.Error } else { 'ativos: ' + ($g.Blockers -join ', ') }
        throw "BLOQUEADO pelo Guard — feche o jogo e o anti-cheat antes de alterar/restaurar ($why)."
    }
    if ($g.Warnings.Count -gt 0) { Write-Warning ("Aberto (não bloqueia): " + ($g.Warnings -join ', ')) }
}

# ============================================================ Ledger
function Get-FpsLedgerPath { Join-Path (Get-FpsDataDir) 'ledger.jsonl' }

function Write-FpsLedger($Record) {
    $p = Get-FpsLedgerPath
    $line = ($Record | ConvertTo-Json -Depth 8 -Compress) + "`n"
    # Se a última escrita ficou truncada (sem \n), começa numa linha nova (revisão #7).
    if ((Test-Path -LiteralPath $p) -and (Get-Item -LiteralPath $p).Length -gt 0) {
        $fs = [IO.File]::Open($p, 'Open', 'Read', 'ReadWrite')
        try { [void]$fs.Seek(-1, 'End'); if ($fs.ReadByte() -ne 10) { $line = "`n" + $line } } finally { $fs.Close() }
    }
    [IO.File]::AppendAllText($p, $line, (New-Object Text.UTF8Encoding($false)))
}

function Read-FpsLedger {
    $p = Get-FpsLedgerPath
    if (-not (Test-Path -LiteralPath $p)) { return }
    $out = New-Object System.Collections.ArrayList; $n = 0
    foreach ($l in [IO.File]::ReadAllLines($p)) {
        $n++
        if (-not $l.Trim()) { continue }
        try { [void]$out.Add(($l | ConvertFrom-Json)) }
        catch { Write-Warning "Ledger: linha $n inválida ignorada (escrita interrompida?). Revise $p." }
    }
    return $out.ToArray()   # enumerado no pipeline
}

# ============================================================ Handler: registry
$script:RegKinds = @('String', 'ExpandString', 'Binary', 'DWord', 'QWord', 'MultiString')

function Split-FpsRegPath([string]$Path) {
    # Caminho malformado é RECUSADO, não "consertado": barra dupla, "/" ou espaço nas pontas de um trecho permitiam escapar da
    # lista de bloqueio (revisão independente C1 — o .NET junta "\\" e abre a chave protegida).
    if ($Path -match '/' -or $Path.TrimEnd('\') -match '\\\\' -or @($Path.TrimEnd('\') -split '\\' | Where-Object { $_ -ne $_.Trim() }).Count -gt 0) {
        throw "Caminho de registro inválido (barra dupla, '/' ou espaço nas pontas): $Path" }
    $p = $Path.TrimEnd('\')
    if ($p -match '^(HKCU|HKEY_CURRENT_USER):?\\(.+)$') { return @{ Hive = [Microsoft.Win32.RegistryHive]::CurrentUser; Sub = $Matches[2]; Admin = $false } }
    if ($p -match '^(HKLM|HKEY_LOCAL_MACHINE):?\\(.+)$') { return @{ Hive = [Microsoft.Win32.RegistryHive]::LocalMachine; Sub = $Matches[2]; Admin = $true } }
    throw "Caminho de registro não suportado (use HKCU:\ ou HKLM:\): $Path"
}

function Open-FpsRegBase($Hive) { [Microsoft.Win32.RegistryKey]::OpenBaseKey($Hive, [Microsoft.Win32.RegistryView]::Registry64) }

function ConvertTo-FpsRegData([string]$Kind, $Raw) {
    switch ($Kind) {
        'Binary'      { if ($Raw -is [string]) { return $Raw } ; return [Convert]::ToBase64String([byte[]]$Raw) }
        'DWord'       { if ($Raw -is [int]) { return [int64][BitConverter]::ToUInt32([BitConverter]::GetBytes([int32]$Raw), 0) } ; return [int64]$Raw }
        'QWord'       { return [int64]$Raw }
        'MultiString' { return ,([string[]]@($Raw)) }
        default       { return [string]$Raw }
    }
}

function ConvertFrom-FpsRegData([string]$Kind, $Data) {
    switch ($Kind) {
        'Binary'      { return ,([Convert]::FromBase64String([string]$Data)) }
        'DWord'       { return [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]([int64]$Data)), 0) }
        'QWord'       { return [int64]$Data }
        'MultiString' { return ,([string[]]@($Data)) }
        default       { return [string]$Data }
    }
}

function Read-FpsRegistryState($Spec) {
    $rp = Split-FpsRegPath (Get-FpsProp $Spec 'Path'); $name = [string](Get-FpsProp $Spec 'Name' '')
    $base = Open-FpsRegBase $rp.Hive
    try {
        # Cadeia de subchaves inexistentes (do primeiro nível ausente até a folha) — para restaurar chaves criadas.
        $parts = $rp.Sub -split '\\'; $missing = @(); $acc = ''
        for ($i = 0; $i -lt $parts.Count; $i++) {
            $acc = if ($acc) { "$acc\$($parts[$i])" } else { $parts[$i] }
            if ($missing.Count -gt 0) { $missing += $acc; continue }
            $t = $base.OpenSubKey($acc, $false)
            if ($t) { $t.Close() } else { $missing += $acc }
        }
        $state = [ordered]@{ KeyExists = ($missing.Count -eq 0); MissingKeyChain = $missing; Exists = $false; Kind = $null; Data = $null }
        if (-not $state.KeyExists) { return $state }
        $k = $base.OpenSubKey($rp.Sub, $false)
        try {
            if (@($k.GetValueNames()) -contains $name) {
                $state.Exists = $true
                $state.Kind = $k.GetValueKind($name).ToString()
                $raw = $k.GetValue($name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                $state.Data = ConvertTo-FpsRegData $state.Kind $raw
            }
        } finally { $k.Close() }
        return $state
    } finally { $base.Close() }
}

function Write-FpsRegistryState($Spec, $State) {
    $rp = Split-FpsRegPath (Get-FpsProp $Spec 'Path'); $name = [string](Get-FpsProp $Spec 'Name' '')
    $base = Open-FpsRegBase $rp.Hive
    try {
        if (Get-FpsProp $State 'Exists') {
            $kind = [string](Get-FpsProp $State 'Kind')
            if ($script:RegKinds -notcontains $kind) { throw "Tipo de valor não suportado: $kind" }
            $k = $base.CreateSubKey($rp.Sub)   # abre a existente sem apagar valores, ou cria
            try { $k.SetValue($name, (ConvertFrom-FpsRegData $kind (Get-FpsProp $State 'Data')), [Microsoft.Win32.RegistryValueKind]$kind) } finally { $k.Close() }
        } else {
            $k = $base.OpenSubKey($rp.Sub, $true)
            if ($k) { try { $k.DeleteValue($name, $false) } finally { $k.Close() } }
            $chain = Get-FpsProp $State 'MissingKeyChain' @()   # Get-FpsProp já devolve o array intacto
            if ($null -eq $chain) { $chain = @() } elseif ($chain -isnot [array]) { $chain = @($chain) }
            if (-not (Get-FpsProp $State 'KeyExists' $true) -and $chain.Count -gt 0) {
                for ($i = $chain.Count - 1; $i -ge 0; $i--) {
                    $t = $base.OpenSubKey($chain[$i], $false)
                    if (-not $t) { continue }
                    $empty = ($t.ValueCount -eq 0 -and $t.SubKeyCount -eq 0); $t.Close()
                    if ($empty) { $base.DeleteSubKey($chain[$i], $false) } else { break }
                }
            }
        }
    } finally { $base.Close() }
}

function Get-FpsRegistryDesired($Spec) {
    if (Get-FpsProp $Spec 'Delete' $false) { return [ordered]@{ Exists = $false } }
    $kind = [string](Get-FpsProp $Spec 'Kind')
    if ($script:RegKinds -notcontains $kind) { throw "Kind inválido '$kind'. Use: $($script:RegKinds -join ', ')" }
    $hasValue = if ($Spec -is [System.Collections.IDictionary]) { $Spec.Contains('Value') } else { [bool]$Spec.PSObject.Properties['Value'] }
    if (-not $hasValue -or $null -eq (Get-FpsProp $Spec 'Value')) { throw "Spec registry requer Value (ou Delete=`$true)." }
    return [ordered]@{ Exists = $true; Kind = $kind; Data = (ConvertTo-FpsRegData $kind (Get-FpsProp $Spec 'Value')) }
}

# ============================================================ Handler: ini
# Cada linha guarda seu terminador original (CRLF/LF/CR/''), e o espaçamento ao redor do valor é preservado (revisão #5).
# Arquivo sem BOM precisa ser UTF-8 válido; seção/chave duplicada = arquivo ambíguo => recusa.
function Read-FpsIniRaw([string]$File) {
    $bytes = [IO.File]::ReadAllBytes($File); $bom = 0
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { $enc = New-Object Text.UTF8Encoding($true, $true); $bom = 3 }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { $enc = New-Object Text.UnicodeEncoding($false, $true, $true); $bom = 2 }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) { $enc = New-Object Text.UnicodeEncoding($true, $true, $true); $bom = 2 }
    else { $enc = New-Object Text.UTF8Encoding($false, $true) }
    try { $text = $enc.GetString($bytes, $bom, $bytes.Length - $bom) }
    catch { throw "Arquivo não é UTF-8/UTF-16 válido (ANSI?) — recusado para não corromper bytes: $File" }
    $parts = [regex]::Split($text, '(\r\n|\n|\r)')
    $lines = New-Object System.Collections.ArrayList; $eols = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $parts.Count; $i += 2) {
        [void]$lines.Add($parts[$i])
        [void]$eols.Add($(if ($i + 1 -lt $parts.Count) { $parts[$i + 1] } else { '' }))
    }
    $crlf = @($eols | Where-Object { $_ -eq "`r`n" }).Count; $lf = @($eols | Where-Object { $_ -eq "`n" }).Count
    return @{ Encoding = $enc; HasBom = ($bom -gt 0); NewLine = $(if ($lf -gt $crlf) { "`n" } else { "`r`n" }); Lines = $lines; Eols = $eols }
}

function Write-FpsIniRaw([string]$File, $Raw) {
    $sb = New-Object Text.StringBuilder
    for ($i = 0; $i -lt $Raw.Lines.Count; $i++) { [void]$sb.Append($Raw.Lines[$i]); [void]$sb.Append($Raw.Eols[$i]) }
    $body = $Raw.Encoding.GetBytes($sb.ToString())
    $pre = if ($Raw.HasBom) { $Raw.Encoding.GetPreamble() } else { [byte[]]@() }
    $tmp = "$File.fpsagent.tmp"
    try {
        [IO.File]::WriteAllBytes($tmp, [byte[]]($pre + $body))
        [IO.File]::Replace($tmp, $File, [NullString]::Value)   # $null viraria '' (caminho ilegal)
    } finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force } }
}

function Add-FpsIniLine($Raw, [int]$Index, [string]$Text) {
    # Inserção simétrica a Remove-FpsIniLine (mantém bytes idênticos após desfazer).
    if ($Index -ge $Raw.Lines.Count) {
        $last = $Raw.Lines.Count - 1
        if ($last -ge 0 -and $Raw.Eols[$last] -eq '') { $Raw.Eols[$last] = $Raw.NewLine }
        [void]$Raw.Lines.Add($Text); [void]$Raw.Eols.Add('')
    } else { $Raw.Lines.Insert($Index, $Text); $Raw.Eols.Insert($Index, $Raw.NewLine) }
}

function Remove-FpsIniLine($Raw, [int]$Index) {
    $wasLast = ($Index -eq $Raw.Lines.Count - 1)
    $Raw.Lines.RemoveAt($Index); $Raw.Eols.RemoveAt($Index)
    if ($wasLast -and $Raw.Lines.Count -gt 0) { $Raw.Eols[$Raw.Lines.Count - 1] = '' }
}

function Find-FpsIniLocation($Lines, [string]$Section, [string]$Key) {
    $secRx = '^\s*\[' + [regex]::Escape($Section) + '\]\s*$'; $keyRx = '^\s*' + [regex]::Escape($Key) + '\s*='
    $starts = @(for ($i = 0; $i -lt $Lines.Count; $i++) { if ($Lines[$i] -match $secRx) { $i } })
    if ($starts.Count -gt 1) { throw "Seção [$Section] duplicada — arquivo ambíguo, recusado." }
    $start = if ($starts.Count) { $starts[0] } else { -1 }
    $end = $Lines.Count; $keys = @()
    if ($start -ge 0) {
        for ($i = $start + 1; $i -lt $Lines.Count; $i++) {
            if ($Lines[$i] -match '^\s*\[') { $end = $i; break }
            if ($Lines[$i] -match $keyRx) { $keys += $i }
        }
    }
    if ($keys.Count -gt 1) { throw "Chave '$Key' duplicada em [$Section] — arquivo ambíguo, recusado." }
    return @{ Start = $start; End = $end; Key = $(if ($keys.Count) { $keys[0] } else { -1 }) }
}

function Split-FpsIniValue([string]$Line) {
    $eq = $Line.IndexOf('='); $rest = $Line.Substring($eq + 1)
    if ($rest.Trim() -eq '') { return @{ Prefix = $Line; Value = ''; Suffix = '' } }
    $lead = $rest.Length - $rest.TrimStart().Length; $trail = $rest.Length - $rest.TrimEnd().Length
    return @{ Prefix = $Line.Substring(0, $eq + 1 + $lead); Value = $rest.Trim(); Suffix = $rest.Substring($rest.Length - $trail) }
}

function Read-FpsIniState($Spec) {
    $f = [string](Get-FpsProp $Spec 'File')
    $s = [ordered]@{ FileExists = (Test-Path -LiteralPath $f -PathType Leaf); SectionExists = $false; KeyExists = $false; Value = $null; ReadOnly = $false }
    if (-not $s.FileExists) { return $s }
    $s.ReadOnly = [bool]((Get-Item -LiteralPath $f).Attributes -band [IO.FileAttributes]::ReadOnly)
    $raw = Read-FpsIniRaw $f
    $loc = Find-FpsIniLocation $raw.Lines (Get-FpsProp $Spec 'Section') (Get-FpsProp $Spec 'Key')
    $s.SectionExists = ($loc.Start -ge 0)
    if ($loc.Key -ge 0) { $s.KeyExists = $true; $s.Value = (Split-FpsIniValue $raw.Lines[$loc.Key]).Value }
    return $s
}

function Write-FpsIniState($Spec, $State) {
    $f = [string](Get-FpsProp $Spec 'File'); $sec = [string](Get-FpsProp $Spec 'Section'); $key = [string](Get-FpsProp $Spec 'Key')
    if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { throw "Arquivo não existe (nunca criamos arquivos): $f" }
    if ((Get-Item -LiteralPath $f).Attributes -band [IO.FileAttributes]::ReadOnly) { throw "Arquivo somente leitura — não alterado: $f" }
    $raw = Read-FpsIniRaw $f
    $loc = Find-FpsIniLocation $raw.Lines $sec $key
    if (Get-FpsProp $State 'KeyExists') {
        $val = [string](Get-FpsProp $State 'Value')
        if ($loc.Key -ge 0) {
            $p = Split-FpsIniValue $raw.Lines[$loc.Key]; $raw.Lines[$loc.Key] = $p.Prefix + $val + $p.Suffix
        } elseif ($loc.Start -ge 0) {
            $ins = $loc.Start + 1
            for ($i = $loc.Start + 1; $i -lt $loc.End; $i++) { if ($raw.Lines[$i].Trim()) { $ins = $i + 1 } }
            Add-FpsIniLine $raw $ins "$key=$val"
        } else {
            $at = $raw.Lines.Count
            if ($at -gt 0 -and $raw.Lines[$at - 1] -eq '' -and $raw.Eols[$at - 1] -eq '') { $at-- }   # antes da "linha" vazia final
            Add-FpsIniLine $raw $at "[$sec]"; Add-FpsIniLine $raw ($at + 1) "$key=$val"
        }
    } else {
        if ($loc.Key -ge 0) { Remove-FpsIniLine $raw $loc.Key }
        if (-not (Get-FpsProp $State 'SectionExists' $true)) {
            $loc2 = Find-FpsIniLocation $raw.Lines $sec $key
            if ($loc2.Start -ge 0) {
                $hasContent = $false
                for ($i = $loc2.Start + 1; $i -lt $loc2.End; $i++) { if ($raw.Lines[$i].Trim()) { $hasContent = $true } }
                if (-not $hasContent) { Remove-FpsIniLine $raw $loc2.Start }
            }
        }
    }
    Write-FpsIniRaw $f $raw
}

function Get-FpsIniDesired($Spec) { [ordered]@{ KeyExists = $true; Value = [string](Get-FpsProp $Spec 'Value') } }

# ============================================================ Handler: powerplan
function Read-FpsPowerPlanState($Spec) {
    $o = (powercfg /getactivescheme) -join ' '
    if ($o -notmatch '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') { throw "Não foi possível ler o plano ativo: $o" }
    [ordered]@{ ActiveScheme = $Matches[1].ToLowerInvariant() }
}
function Write-FpsPowerPlanState($Spec, $State) {
    $g = [string](Get-FpsProp $State 'ActiveScheme')
    $null = powercfg /setactive $g
    if ($LASTEXITCODE -ne 0) { throw "powercfg /setactive $g falhou (exit $LASTEXITCODE)" }
}
function Get-FpsPowerPlanDesired($Spec) {
    $g = ([string](Get-FpsProp $Spec 'Scheme')).ToLowerInvariant()
    if ($g -notmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$') { throw "Scheme deve ser um GUID: '$g'" }
    if (((powercfg /list) -join ' ') -notmatch [regex]::Escape($g)) { throw "Plano de energia inexistente: $g" }
    [ordered]@{ ActiveScheme = $g }
}

# ============================================================ Handler: service
function Read-FpsServiceState($Spec) {
    $n = [string](Get-FpsProp $Spec 'Name')
    $svc = Get-CimInstance Win32_Service -Filter ("Name='" + $n.Replace("'", "''") + "'") -ErrorAction Stop
    if (-not $svc) { return [ordered]@{ Exists = $false; StartMode = $null; Running = $false } }
    $mode = switch ($svc.StartMode) { 'Auto' { if ($svc.DelayedAutoStart) { 'AutomaticDelayed' } else { 'Automatic' } } 'Manual' { 'Manual' } 'Disabled' { 'Disabled' } default { [string]$svc.StartMode } }
    [ordered]@{ Exists = $true; StartMode = $mode; Running = ($svc.State -eq 'Running') }
}
function Write-FpsServiceState($Spec, $State) {
    $n = [string](Get-FpsProp $Spec 'Name')
    $map = @{ Automatic = 'auto'; AutomaticDelayed = 'delayed-auto'; Manual = 'demand'; Disabled = 'disabled' }
    $mode = [string](Get-FpsProp $State 'StartMode')
    if (-not $map.ContainsKey($mode)) { throw "StartMode não suportado: $mode" }
    $null = sc.exe config $n start= $map[$mode]
    if ($LASTEXITCODE -ne 0) { throw "sc.exe config $n falhou (exit $LASTEXITCODE)" }
    $want = [bool](Get-FpsProp $State 'Running' $false); $cur = (Read-FpsServiceState $Spec).Running
    if ($want -and -not $cur) { Start-Service -Name $n -ErrorAction Stop }
    if (-not $want -and $cur) {
        # Sem -Force: não derruba dependentes que o restore não religaria (revisão #12).
        $deps = @((Get-Service -Name $n).DependentServices | Where-Object { $_.Status -eq 'Running' } | ForEach-Object { $_.Name })
        if ($deps.Count -gt 0) { throw "Parar '$n' derrubaria serviços dependentes ativos: $($deps -join ', ')" }
        Stop-Service -Name $n -ErrorAction Stop
    }
}
function Get-FpsServiceDesired($Spec) {
    $before = Read-FpsServiceState $Spec
    if (-not $before.Exists) { throw "Serviço inexistente: $(Get-FpsProp $Spec 'Name')" }
    if (@('Automatic', 'AutomaticDelayed', 'Manual', 'Disabled') -notcontains $before.StartMode) { throw "Serviço de boot/sistema — não suportado: $($before.StartMode)" }
    $d = [ordered]@{ StartMode = [string](Get-FpsProp $Spec 'StartMode') }
    if (Get-FpsProp $Spec 'Stop' $false) { $d.Running = $false }
    return $d
}

# ============================================================ Handler: localgroup
function Get-FpsGroupMemberSids([string]$GroupSid) {
    $grp = Get-LocalGroup -SID $GroupSid -ErrorAction Stop
    try { return @(Get-LocalGroupMember -Group $grp -ErrorAction Stop | ForEach-Object { $_.SID.Value }) }
    catch {
        # Contorno do bug de SIDs órfãos do Get-LocalGroupMember: ADSI.
        $adsi = [ADSI]("WinNT://./" + $grp.Name + ",group")
        return @($adsi.Invoke('Members') | ForEach-Object {
            $b = $_.GetType().InvokeMember('objectSid', 'GetProperty', $null, $_, $null)
            (New-Object Security.Principal.SecurityIdentifier($b, 0)).Value })
    }
}
function Read-FpsLocalGroupState($Spec) {
    [ordered]@{ Present = (@(Get-FpsGroupMemberSids (Get-FpsProp $Spec 'GroupSid')) -contains [string](Get-FpsProp $Spec 'MemberSid')) }
}
function Write-FpsLocalGroupState($Spec, $State) {
    $g = Get-LocalGroup -SID ([string](Get-FpsProp $Spec 'GroupSid')) -ErrorAction Stop
    # SID em string: Add/Remove-LocalGroupMember aceitam nome ou SID textual, mas NÃO um objeto
    # SecurityIdentifier (falha ao converter para LocalPrincipal). A validação abaixo só garante o formato.
    $m = (New-Object Security.Principal.SecurityIdentifier([string](Get-FpsProp $Spec 'MemberSid'))).Value
    $now = (Read-FpsLocalGroupState $Spec).Present
    if ((Get-FpsProp $State 'Present') -and -not $now) { Add-LocalGroupMember -Group $g -Member $m -ErrorAction Stop }
    if (-not (Get-FpsProp $State 'Present') -and $now) { Remove-LocalGroupMember -Group $g -Member $m -ErrorAction Stop }
}
function Get-FpsLocalGroupDesired($Spec) { [ordered]@{ Present = [bool](Get-FpsProp $Spec 'Present' $true) } }

# ============================================================ despacho
function Get-FpsHandler([string]$Type) {
    switch ($Type) {
        'registry'   { return @{ Read = ${function:Read-FpsRegistryState};  Write = ${function:Write-FpsRegistryState};  Desired = ${function:Get-FpsRegistryDesired} } }
        'ini'        { return @{ Read = ${function:Read-FpsIniState};       Write = ${function:Write-FpsIniState};       Desired = ${function:Get-FpsIniDesired} } }
        'powerplan'  { return @{ Read = ${function:Read-FpsPowerPlanState}; Write = ${function:Write-FpsPowerPlanState}; Desired = ${function:Get-FpsPowerPlanDesired} } }
        'service'    { return @{ Read = ${function:Read-FpsServiceState};   Write = ${function:Write-FpsServiceState};   Desired = ${function:Get-FpsServiceDesired} } }
        'localgroup' { return @{ Read = ${function:Read-FpsLocalGroupState}; Write = ${function:Write-FpsLocalGroupState}; Desired = ${function:Get-FpsLocalGroupDesired} } }
        default { throw "Tipo de mudança desconhecido: $Type" }
    }
}

function Test-FpsNeedsAdmin([string]$Type, $Spec) {
    switch ($Type) {
        'registry' { return (Split-FpsRegPath (Get-FpsProp $Spec 'Path')).Admin }
        'service' { return $true }
        'localgroup' { return $true }
        default { return $false }
    }
}

function Resolve-FpsSpec([string]$Type, [hashtable]$Spec, [string]$Game) {
    $s = @{} + $Spec
    if ($Type -eq 'ini') {
        if (-not $s.ContainsKey('File') -or -not $s.File) {
            if (-not $Game) { throw "Spec ini sem File e sem -Game" }
            $f = Get-FpsSettingsFile (Get-FpsGameProfile $Game)
            if (-not $f) { throw "Arquivo de configurações do jogo '$Game' não encontrado" }
            $s.File = $f.FullName
        }
        foreach ($k in 'Section', 'Key') { if (-not $s.ContainsKey($k) -or -not $s[$k]) { throw "Spec ini requer $k" } }
        if (-not $s.ContainsKey('Value') -or ([string]$s.Value) -match "[`r`n]") { throw "Spec ini requer Value (sem quebras de linha)" }
    }
    if ($Type -eq 'localgroup') {
        if (-not $s.ContainsKey('GroupSid')) { throw "Spec localgroup requer GroupSid" }
        if (-not $s.ContainsKey('MemberSid')) {
            # Usuário interativo (quem joga), não necessariamente a conta que elevou o PowerShell (revisão #12).
            $cur = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            $u = (Get-CimInstance Win32_ComputerSystem).UserName
            if ($u) {
                $sid = (New-Object Security.Principal.NTAccount($u)).Translate([Security.Principal.SecurityIdentifier]).Value
                if ($sid -ne $cur) { Write-Warning "PowerShell elevado com outra conta; usando o usuário interativo $u." }
                $s.MemberSid = $sid
            } else { $s.MemberSid = $cur }
        }
    }
    if ($Type -eq 'registry' -and -not $s.ContainsKey('Name')) { throw "Spec registry requer Name ('' = valor padrão)" }
    return $s
}

# ============================================================ API pública
function Invoke-FpsChange {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('registry', 'ini', 'powerplan', 'service', 'localgroup')][string]$Type,
        [Parameter(Mandatory)][hashtable]$Spec,
        [Parameter(Mandatory)][string]$ChangeSet,
        [Parameter(Mandatory)][string]$Approval,
        [Parameter(Mandatory)][string]$Description,
        [string]$Game = 'r6siege'
    )
    if ($Approval.Trim().Length -lt 3) { throw "Aprovação explícita obrigatória (R-02)." }
    Assert-FpsGameClosed                                                     # R-01
    $spec = Resolve-FpsSpec $Type $Spec $Game
    Assert-FpsTargetAllowed $Type $spec                                      # lista de bloqueio (sem override)
    if ((Test-FpsNeedsAdmin $Type $spec) -and -not (Test-FpsElevated)) { throw "Esta mudança ($Type) exige PowerShell como administrador (R-06). Nada foi aplicado." }
    $tkey = Get-FpsTargetKey $Type $spec
    $foreign = @(Get-FpsChange | Where-Object { $script:ActiveStatuses -contains $_.Status -and $_.TargetKey -eq $tkey -and $_.ChangeSet -ne $ChangeSet })
    if ($foreign.Count -gt 0) { throw "Alvo já alterado por mudança não restaurada de outro conjunto ($($foreign[-1].Id), '$($foreign[-1].ChangeSet)'). Restaure-a antes ou use o mesmo conjunto." }
    $h = Get-FpsHandler $Type
    $desired = & $h.Desired $spec
    $before = & $h.Read $spec
    if ($Type -eq 'registry' -and $before.Exists -and $script:RegKinds -notcontains $before.Kind) { throw "Valor existente de tipo $($before.Kind) não suportado." }
    if ($Type -eq 'ini') {
        if (-not $before.FileExists) { throw "Arquivo inexistente: $($spec.File)" }
        if ($before.ReadOnly) { throw "Arquivo somente leitura: $($spec.File)" }
    }
    $id = "$(Get-FpsTimestamp)-$([guid]::NewGuid().ToString('N').Substring(0, 6))"
    $rec = [ordered]@{ event = 'prepare'; id = $id; ts = (Get-Date).ToString('o'); changeSet = $ChangeSet; type = $Type; target = $tkey; spec = $spec; before = $before; desired = $desired; approval = $Approval; description = $Description; backup = $null }
    if ($Type -eq 'ini') {                                                   # R-03: backup do arquivo inteiro
        $bdir = Get-FpsDataDir "backups\$id"; $dst = Join-Path $bdir ([IO.Path]::GetFileName($spec.File))
        Copy-Item -LiteralPath $spec.File -Destination $dst -ErrorAction Stop
        $h1 = (Get-FileHash -LiteralPath $spec.File -Algorithm SHA256).Hash; $h2 = (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash
        if ($h1 -ne $h2) { throw "Backup divergente — nada aplicado." }
        $rec.backup = @{ path = $dst; sha256 = $h1 }
    }
    Write-FpsLedger $rec                                                     # R-03: antes de aplicar (lança se falhar)
    $status = 'applied'; $err = $null; $after = $null; $diffs = @()
    try {
        & $h.Write $spec $desired
        $after = & $h.Read $spec
        $diffs = @(Compare-FpsState $after $desired)
        if ($diffs.Count -gt 0) { $status = 'verify_failed' }               # R-04
    } catch {
        $err = $_.Exception.Message; $status = 'apply_failed_rolled_back'
        try { & $h.Write $spec $before; $chk = @(Compare-FpsState (& $h.Read $spec) $before); if ($chk.Count -gt 0) { $status = 'apply_failed_rollback_unverified' } }
        catch { $status = 'apply_failed_rollback_failed'; $err += " | rollback: $($_.Exception.Message)" }
    }
    $afterHash = if ($Type -eq 'ini' -and (Test-Path -LiteralPath $spec.File)) { (Get-FileHash -LiteralPath $spec.File -Algorithm SHA256).Hash } else { $null }
    $done = [ordered]@{ event = 'apply'; id = $id; ts = (Get-Date).ToString('o'); changeSet = $ChangeSet; type = $Type; status = $status; after = $after; afterFileSha256 = $afterHash; diffs = $diffs; error = $err }
    Write-FpsLedger $done
    $out = [pscustomobject]@{ Id = $id; Status = $status; Type = $Type; Before = $before; After = $after; Diffs = $diffs; Error = $err }
    if ($status -ne 'applied') { Write-Warning "Mudança $id terminou como $status. $err $($diffs -join '; ')" }
    return $out
}

function Get-FpsChange {
    [CmdletBinding()] param([string]$ChangeSet, [string]$Id)
    $ledger = @(Read-FpsLedger); $byId = [ordered]@{}; $seq = 0
    foreach ($r in $ledger) {
        if (-not $r.PSObject.Properties['event']) { continue }
        if ($r.event -eq 'prepare') {
            $seq++
            $tk = if ($r.PSObject.Properties['target'] -and $r.target) { $r.target } else { try { Get-FpsTargetKey $r.type $r.spec } catch { "desconhecido|$($r.id)" } }
            $byId[$r.id] = [pscustomobject]@{ Id = $r.id; Seq = $seq; ChangeSet = $r.changeSet; Type = $r.type; TargetKey = $tk; Description = $r.description; Status = 'prepared_only'; Prepared = $r.ts; Restored = $null; Record = $r; Apply = $null }
            continue
        }
        if (-not $r.PSObject.Properties['id'] -or -not $byId.Contains($r.id)) { continue }
        if ($r.event -eq 'apply') { $byId[$r.id].Status = $r.status; $byId[$r.id].Apply = $r }
        if ($r.event -eq 'restore') { $byId[$r.id].Status = $r.status; $byId[$r.id].Restored = $r.ts }
    }
    $all = @($byId.Values)
    if ($ChangeSet) { $all = @($all | Where-Object { $_.ChangeSet -eq $ChangeSet }) }
    if ($Id) { $all = @($all | Where-Object { $_.Id -eq $Id }) }
    return $all
}

function Restore-FpsChange {
    <# -Force: restaura mesmo com mudança posterior no mesmo alvo ou com o estado atual diferente do aplicado (drift). #>
    [CmdletBinding()] param([Parameter(Mandatory)][string]$Id, [switch]$Force)
    Assert-FpsGameClosed                                                     # R-01
    $all = @(Get-FpsChange)
    $c = @($all | Where-Object { $_.Id -eq $Id })
    if ($c.Count -eq 0) { throw "Mudança não encontrada: $Id" }
    $c = $c[0]
    if ($c.Status -eq 'restored') { Write-Host "Mudança $Id já está restaurada — nada a fazer."; return [pscustomobject]@{ Id = $Id; Status = 'already_restored'; Diffs = @() } }
    if ($c.Status -eq 'apply_failed_rolled_back') { Write-Host "Mudança $Id falhou e já foi revertida na aplicação — nada a fazer."; return [pscustomobject]@{ Id = $Id; Status = 'nothing_to_restore'; Diffs = @() } }
    $r = $c.Record; $spec = $r.spec; $before = $r.before
    if ((Test-FpsNeedsAdmin $r.type $spec) -and -not (Test-FpsElevated)) { throw "Restaurar ($($r.type)) exige PowerShell como administrador." }
    # Mudança posterior não restaurada no mesmo alvo => restaurar esta primeiro deixaria o estado errado (revisão #3).
    $later = @($all | Where-Object { $_.TargetKey -eq $c.TargetKey -and $_.Seq -gt $c.Seq -and $script:ActiveStatuses -contains $_.Status })
    if ($later.Count -gt 0 -and -not $Force) { throw "Há mudança posterior não restaurada no mesmo alvo ($($later[-1].Id)). Restaure-a primeiro (ou use -Force)." }
    $h = Get-FpsHandler $r.type
    # Drift: o estado atual deveria ser o aplicado; se não é, algo/alguém mudou depois (revisão #3).
    $drift = @()
    if (@('applied', 'verify_failed') -contains $c.Status) {
        $drift = @(Compare-FpsState (& $h.Read $spec) $r.desired)
        if ($drift.Count -gt 0 -and -not $Force) { throw "Estado atual difere do que foi aplicado (alterado depois?): $($drift -join '; '). Revise; use -Force para restaurar mesmo assim." }
    } else { Write-Warning "Mudança $Id em estado incerto ($($c.Status)) — restaurando para o estado anterior registrado." }
    $fileUntouched = $false
    if ($r.type -eq 'ini' -and $c.Apply -and $c.Apply.PSObject.Properties['afterFileSha256'] -and $c.Apply.afterFileSha256) {
        $fileUntouched = ((Get-FileHash -LiteralPath $spec.File -Algorithm SHA256).Hash -eq $c.Apply.afterFileSha256)
    }
    $status = 'restored'; $err = $null; $diffs = @()
    try {
        & $h.Write $spec $before
        $diffs = @(Compare-FpsState (& $h.Read $spec) $before)               # R-04
        if ($fileUntouched -and $r.backup) {                                 # ini intacto desde o apply => bytes devem voltar idênticos ao backup
            $now = (Get-FileHash -LiteralPath $spec.File -Algorithm SHA256).Hash
            if ($now -ne $r.backup.sha256) { $diffs += "arquivo: sha256 $now <> backup $($r.backup.sha256) (backup completo em $($r.backup.path))" }
        }
        if ($diffs.Count -gt 0) { $status = 'restore_verify_failed' }
    } catch { $status = 'restore_failed'; $err = $_.Exception.Message }
    Write-FpsLedger ([ordered]@{ event = 'restore'; id = $Id; ts = (Get-Date).ToString('o'); status = $status; forced = [bool]$Force; drift = $drift; diffs = $diffs; error = $err })
    if ($status -ne 'restored') { Write-Warning "Restauração de ${Id}: $status. $err $($diffs -join '; ')" }
    return [pscustomobject]@{ Id = $Id; Status = $status; Diffs = $diffs; Drift = $drift; Error = $err }
}

function Restore-FpsChangeSet {
    [CmdletBinding()] param([Parameter(Mandatory)][string]$ChangeSet, [switch]$Force)
    # Inclui estados incertos (rollback_failed/unverified/prepared_only) — revisão #4.
    $items = @(Get-FpsChange -ChangeSet $ChangeSet | Where-Object { $script:ActiveStatuses -contains $_.Status } | Sort-Object Seq -Descending)   # R-05
    foreach ($i in $items) { Restore-FpsChange -Id $i.Id -Force:$Force }
}

function Disable-FpsStartupEntry {
    <# Desativa um item de inicialização do jeito do Gerenciador de Tarefas (StartupApproved, binário 03...).
       Scope: HKCU | HKLM | HKLM32 | UserFolder | CommonFolder. Reversível via Restore-FpsChange. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][ValidateSet('HKCU', 'HKLM', 'HKLM32', 'UserFolder', 'CommonFolder')][string]$Scope,
          [Parameter(Mandatory)][string]$ChangeSet, [Parameter(Mandatory)][string]$Approval, [string]$Description = "Desativar inicialização: $Name")
    $sa = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    switch ($Scope) {
        'HKCU'         { $path = "HKCU:\$sa\Run";   $exists = $null -ne (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name $Name -ErrorAction SilentlyContinue) }   # policy-allow:run-read
        'HKLM'         { $path = "HKLM:\$sa\Run";   $exists = $null -ne (Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run' -Name $Name -ErrorAction SilentlyContinue) }   # policy-allow:run-read
        'HKLM32'       { $path = "HKLM:\$sa\Run32"; $exists = $null -ne (Get-ItemProperty 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' -Name $Name -ErrorAction SilentlyContinue) }   # policy-allow:run-read
        'UserFolder'   { $path = "HKCU:\$sa\StartupFolder"; $exists = Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('Startup')) $Name) }
        'CommonFolder' { $path = "HKLM:\$sa\StartupFolder"; $exists = Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('CommonStartup')) $Name) }
    }
    if (-not $exists) { throw "Item de inicialização '$Name' não encontrado em $Scope." }
    $bytes = [byte[]](@(3, 0, 0, 0) + [BitConverter]::GetBytes([DateTime]::UtcNow.ToFileTimeUtc()))
    Invoke-FpsChange -Type registry -Spec @{ Path = $path; Name = $Name; Kind = 'Binary'; Value = $bytes } -ChangeSet $ChangeSet -Approval $Approval -Description $Description
}

function New-FpsRestorePoint {
    [CmdletBinding()] param([Parameter(Mandatory)][string]$Description)
    if (-not (Test-FpsElevated)) { throw "Ponto de restauração exige administrador." }
    Assert-FpsGameClosed                                                     # VSS gera I/O pesado — nunca com o jogo aberto
    $beforeSeq = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue | ForEach-Object SequenceNumber)
    $note = $null
    try { Checkpoint-Computer -Description "FPSAgent: $Description" -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningVariable w -WarningAction SilentlyContinue; if ($w) { $note = ($w -join ' ') } }
    catch { $note = $_.Exception.Message }
    $new = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Where-Object { $beforeSeq -notcontains $_.SequenceNumber })
    $created = ($new.Count -gt 0)
    $seq = if ($created) { $new[-1].SequenceNumber } else { $null }
    Write-FpsLedger ([ordered]@{ event = 'restorepoint'; ts = (Get-Date).ToString('o'); description = $Description; created = $created; sequence = $seq; note = $note })
    return [pscustomobject]@{ Created = $created; Sequence = $seq; Note = $note }
}

function Test-FpsChangeNeedsAdmin([string]$Type, $Spec) {
    # Público: o executor de planos separa o que roda como usuário (HKCU, .ini) do que precisa de UAC (HKLM, serviços, grupos).
    return [bool](Test-FpsNeedsAdmin $Type (Resolve-FpsSpec $Type (ConvertTo-FpsHashtable $Spec) 'r6siege'))
}

function ConvertTo-FpsHashtable($o) {
    if ($o -is [hashtable]) { return $o }
    $h = @{}
    foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = $p.Value }
    return $h
}

Export-ModuleMember -Function Test-FpsGameClosed, Assert-FpsGameClosed, Invoke-FpsChange, Get-FpsChange, Restore-FpsChange, Restore-FpsChangeSet, Disable-FpsStartupEntry, New-FpsRestorePoint, Read-FpsLedger, Compare-FpsState, Test-FpsChangeNeedsAdmin, ConvertTo-FpsHashtable
