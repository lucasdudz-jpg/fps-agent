# AC-08 / AC-09 — captura fora do jogo (alvo: app do próprio usuário que desenha via DXGI, ex.: navegador).
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestKit.ps1')
$root = Resolve-Path (Join-Path $PSScriptRoot '..\plugins\fps-agent')
$cap = Join-Path $root 'tools\bench\Invoke-Capture.ps1'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("fpsagent-cap-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $tmp | Out-Null
$realBin = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'FPSAgent\bin'
$env:FPSAGENT_DATA = $tmp
# O PresentMon instalado pelo setup fica na pasta de dados real; a captura de teste usa uma pasta temporária.
New-Item -ItemType Directory (Join-Path $tmp 'bin') | Out-Null
Get-ChildItem -LiteralPath $realBin -Filter 'PresentMon-*.exe' -ErrorAction SilentlyContinue | Copy-Item -Destination (Join-Path $tmp 'bin')

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')
$plu = @([Security.Principal.WindowsIdentity]::GetCurrent().Groups | ForEach-Object Value) -contains 'S-1-5-32-559'
$targetApp = @('chrome', 'msedge', 'Code', 'firefox', 'claude') | Where-Object { Get-Process -Name $_ -ErrorAction SilentlyContinue } | Select-Object -First 1
function Need-Etw { if (-not ($admin -or $plu)) { Skip-Test 'sem acesso ETW (rodar Grant-EtwAccess + logoff)' }; if (-not $targetApp) { Skip-Test 'nenhum app-alvo aberto (Chrome/Edge/VS Code)' } }
function Our-Leftovers { @(Get-Process -Name 'PresentMon-2.6.0-x64', 'typeperf' -ErrorAction SilentlyContinue).Count + @((logman query -ets) | Where-Object { $_ -match 'FPSAgent_' }).Count }

try {
    Test-Case 'AC-08 processo-alvo ausente: erro antes de iniciar qualquer coisa' {
        $before = Our-Leftovers
        Assert-Throws { & $cap -Label t -ProcessName 'NaoExiste_FPSAgent.exe' -DurationSec 5 -DelaySec 0 -NoBeep } '*não está rodando*'
        Assert-Equal $before (Our-Leftovers)
        Assert-Equal 0 @(Get-ChildItem (Join-Path $tmp 'runs') -ErrorAction SilentlyContinue).Count 'criou pasta de captura'
    }
    Test-Case 'AC-08/09 captura normal: manifesto completo e limpeza' {
        Need-Etw
        $r = & $cap -Label normal -ProcessName "$targetApp.exe" -DurationSec 6 -DelaySec 1 -NoBeep -Notes 'teste' | Select-Object -Last 1
        # App coberto (ex.: jogo em tela cheia na frente) não apresenta quadros: limitação do alvo, não da captura.
        if ($r.Status -eq 'erro' -and "$($r.Error)" -match 'sem quadros') { Assert-True $r.CleanupOk 'limpeza incompleta'; Skip-Test "$targetApp não desenhou quadros (janela coberta/ociosa)" }
        Assert-Equal 'ok' $r.Status $r.Error
        Assert-True $r.CleanupOk 'limpeza incompleta'
        Assert-Equal 0 (Our-Leftovers) 'restaram processos/sessões'
        $m = Get-Content (Join-Path $r.Dir 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($k in 'label', 'processo_alvo', 'inicio', 'fim', 'driver_gpu', 'plano_energia', 'windows_build', 'processos_ativos', 'presentmon', 'limpeza', 'arquivos') { Assert-True ($m.PSObject.Properties[$k] -and $null -ne $m.$k) "manifesto sem $k" }
        if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) { Assert-True ($m.arquivos.'gpu.csv' -gt 0) 'gpu.csv vazio' }
        Assert-True ($m.arquivos.'cpu.csv' -gt 60) 'cpu.csv sem amostras (coletor WMI)'
        $script:normalDir = $r.Dir
    }
    Test-Case 'AC-08 aborto no meio: limpeza ainda completa' {
        Need-Etw
        $r = & $cap -Label abort -ProcessName "$targetApp.exe" -DurationSec 30 -DelaySec 0 -NoBeep -TestAbortAfterSec 2 | Select-Object -Last 1
        Assert-Equal 'erro' $r.Status
        Assert-True $r.CleanupOk 'limpeza incompleta após aborto'
        Assert-Equal 0 (Our-Leftovers)
    }
    Test-Case 'Cabeçalho real do PresentMon contém colunas esperadas' {
        Need-Etw
        if (-not (Get-Variable normalDir -Scope Script -ErrorAction SilentlyContinue)) { Skip-Test 'captura normal não gerou quadros' }
        $csv = Join-Path $script:normalDir 'presentmon.csv'
        if (-not (Test-Path $csv) -or (Get-Item $csv).Length -eq 0) { Skip-Test 'app-alvo não apresentou quadros' }
        $h = (Get-Content $csv -TotalCount 1)
        foreach ($c in 'Application', 'MsBetweenPresents', 'MsGPUBusy', 'PresentMode') { Assert-True ($h -match $c) "coluna ausente: $c (cabeçalho: $h)" }
    }
} finally {
    Remove-Item Env:\FPSAGENT_DATA -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
$r = Complete-Tests 'Capture'; $r
exit $r.Fail
