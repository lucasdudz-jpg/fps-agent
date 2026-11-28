# AC-01 / AC-02 — o inventário não altera o estado vigiado e termina em < 60 s.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestKit.ps1')
$root = Resolve-Path (Join-Path $PSScriptRoot '..\plugins\fps-agent')

function Get-WatchedState {
    $keys = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run',
        'HKCU:\Software\Microsoft\GameBar', 'HKCU:\System\GameConfigStore',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR',
        'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences',
        'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers',
        'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard',
        'HKLM:\SYSTEM\CurrentControlSet\Control\Power')
    $sb = New-Object Text.StringBuilder
    foreach ($k in $keys) {
        [void]$sb.AppendLine("## $k")
        $p = Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue
        if ($p) { foreach ($x in ($p.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | Sort-Object Name)) { $v = $x.Value; if ($v -is [byte[]]) { $v = [Convert]::ToBase64String($v) } elseif ($v -is [array]) { $v = $v -join '|' }; [void]$sb.AppendLine("$($x.Name)=$v") } }
    }
    [void]$sb.AppendLine('## services'); Get-CimInstance Win32_Service | Sort-Object Name | ForEach-Object { [void]$sb.AppendLine("$($_.Name)=$($_.StartMode)") }
    [void]$sb.AppendLine('## power'); [void]$sb.AppendLine(((powercfg /getactivescheme) -join ' '))
    [void]$sb.AppendLine('## ini')
    Get-ChildItem "$env:USERPROFILE\Documents\My Games" -Recurse -Filter *.ini -ErrorAction SilentlyContinue | Sort-Object FullName | ForEach-Object { [void]$sb.AppendLine("$($_.FullName)=$((Get-FileHash -LiteralPath $_.FullName).Hash)") }
    [void]$sb.AppendLine('## etw'); logman query -ets | Where-Object { $_ -match 'FPSAgent' } | ForEach-Object { [void]$sb.AppendLine($_) }
    [void]$sb.AppendLine('## hkcu-software'); Get-ChildItem 'HKCU:\Software' | Sort-Object Name | ForEach-Object { [void]$sb.AppendLine($_.PSChildName) }
    return $sb.ToString()
}

$out = Join-Path ([IO.Path]::GetTempPath()) ("fpsagent-diagtest-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $out | Out-Null
try {
    $before = Get-WatchedState
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $res = & (Join-Path $root 'tools\diag\Get-Inventory.ps1') -OutDir $out | Select-Object -Last 1
    $secs = $sw.Elapsed.TotalSeconds
    $after = Get-WatchedState

    Test-Case 'AC-01 estado vigiado idêntico antes/depois' {
        if ($before -ne $after) {
            $b = $before -split "`r?`n"; $a = $after -split "`r?`n"
            $d = Compare-Object $b $a | Select-Object -First 10 | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" }
            throw ("divergências: " + ($d -join ' || '))
        }
    }
    Test-Case "AC-02 termina em < 60 s (medido: $([math]::Round($secs,1)) s)" { Assert-True ($secs -lt 60) }
    Test-Case 'AC-02 JSON válido com seções obrigatórias' {
        $j = Get-Content -LiteralPath $res.Json -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($s in 'meta', 'os', 'equipamento', 'placa', 'cpu', 'boost', 'memoria', 'gpus', 'nvidia', 'nvidia_app', 'monitores', 'energia', 'windows_jogos', 'seguranca', 'armazenamento', 'drivers_plataforma', 'inicializacao', 'servicos_terceiros', 'processos', 'software', 'jogo', 'ferramentas') { Assert-True ($j.PSObject.Properties[$s]) "seção ausente: $s" }
    }
    Test-Case 'AC-02 campos sem acesso marcados nao_verificado com motivo' {
        $j = Get-Content -LiteralPath $res.Json -Raw -Encoding UTF8 | ConvertFrom-Json
        Assert-Equal 'nao_verificado' $j.cpu.temperatura.status
        if (-not $j.meta.elevado) { Assert-Equal 'nao_verificado' $j.seguranca.bitlocker_c.status; Assert-True ($j.seguranca.bitlocker_c.motivo -like '*administrador*') }
        if ($j.meta.jogo_aberto) { Assert-Equal 'nao_verificado' $j.boost.status } else { Assert-True ($j.boost.PSObject.Properties['boost_ativo_provavel']) 'teste de boost não rodou com o jogo fechado' }
    }
    Test-Case 'AC-02 resumo Markdown gerado' { Assert-True ((Get-Item -LiteralPath $res.Markdown).Length -gt 200) }
    Test-Case 'AC-02 escreveu apenas no diretório de saída' { Assert-Equal 2 (@(Get-ChildItem -LiteralPath $out).Count) }
} finally { Remove-Item -LiteralPath $out -Recurse -Force -ErrorAction SilentlyContinue }
$r = Complete-Tests 'DiagReadOnly'; $r
exit $r.Fail
