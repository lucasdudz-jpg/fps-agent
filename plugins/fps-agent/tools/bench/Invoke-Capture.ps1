<#
.SYNOPSIS  Captura temporária de desempenho (R-07, AC-08, AC-09).
.DESCRIPTION
  PresentMon (ETW, fora do processo) + nvidia-smi (só se houver GPU NVIDIA) + contadores de CPU do Windows via WMI.
  Não altera o sistema e não abre handle para o processo do jogo (apenas enumera nomes).
  Bipe curto = gravação começou; bipe duplo = terminou. Tudo encerra por timeout; a limpeza é verificada.
  Requer admin OU membro de "Performance Log Users" (S-1-5-32-559) com logoff/logon após a inclusão.
  Portabilidade: GPU de qualquer marca (o PresentMon mede GPU ocupada em todas); WMI não depende do idioma do Windows.
.EXAMPLE
  .\Invoke-Capture.ps1 -Game r6siege -Label baseline-1 -DurationSec 60 -DelaySec 10
#>
[CmdletBinding()]
param(
    [string]$Game = 'r6siege',
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9._-]{1,60}$')][string]$Label,
    [ValidateRange(5, 300)][int]$DurationSec = 60,
    [ValidateRange(0, 120)][int]$DelaySec = 10,
    [string]$ProcessName,            # alvo alternativo (validação fora do jogo)
    [string]$Notes = '',
    [switch]$NoBeep,
    [int]$TestAbortAfterSec = 0      # somente testes: mata o PresentMon cedo para validar a limpeza
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\FpsCommon.ps1')

$GPU_FIELDS = 'timestamp,temperature.gpu,clocks.gr,clocks.mem,utilization.gpu,utilization.memory,power.draw,pstate,clocks_event_reasons.active,memory.used,fan.speed'

function Beep([int]$n) { if (-not $NoBeep) { for ($i = 0; $i -lt $n; $i++) { try { [console]::Beep(1200, 180) } catch {}; Start-Sleep -Milliseconds 120 } } }

# ---------- pré-condições (nada é iniciado antes delas)
$PM_EXE = Get-FpsPresentMonPath
if (-not $PM_EXE) { throw "PresentMon ausente ou com hash diferente do oficial. Rode: fpsagent.ps1 setup (baixa a versão oficial da Intel e confere o hash)." }
$gp = Get-FpsGameProfile $Game
$target = if ($ProcessName) { $ProcessName } else { $gp.capture_process }
$targetBase = [IO.Path]::GetFileNameWithoutExtension($target)
$running = @(Get-Process -Name $targetBase -ErrorAction SilentlyContinue)   # só nome/Id — sem handle
if ($running.Count -eq 0) { throw "Processo-alvo '$target' não está rodando. Abra o jogo antes da captura." }
$etw = Test-FpsEtwAccess
if (-not $etw.Ok) { throw "Sem permissão de medição (ETW): rode 'fpsagent.ps1 setup' (pede 1 aprovação de administrador) e depois saia e entre de novo no Windows." }
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue

$ts = Get-FpsTimestamp
$session = "FPSAgent_$ts"
$dir = Join-Path (Get-FpsDataDir 'runs') "$ts`_$Label"
New-Item -ItemType Directory -Path $dir | Out-Null

# ---------- manifesto (condições)
$ini = Get-FpsSettingsFile $gp
$iniInfo = $null
if ($ini -and -not $ProcessName) {
    $v = Read-FpsIni $ini.FullName; $vals = [ordered]@{}
    foreach ($sec in 'DISPLAY', 'DISPLAY_SETTINGS', 'CUSTOM_QUALITY') { if ($v.Contains($sec)) { foreach ($k in $v[$sec].Keys) { if ($k -notmatch '^GPU') { $vals["$sec.$k"] = $v[$sec][$k] } } } }
    $iniInfo = [ordered]@{ arquivo = $ini.FullName; sha256 = (Get-FileHash -LiteralPath $ini.FullName -Algorithm SHA256).Hash; modificado = $ini.LastWriteTime.ToString('o'); valores = $vals }
}
$gpuDriver = $null
try {
    if ($smi) { $gpuDriver = 'NVIDIA ' + ((& nvidia-smi --query-gpu=driver_version --format=csv,noheader) | Select-Object -First 1) }
    else { $vc = @(Get-CimInstance Win32_VideoController | Where-Object { $_.CurrentRefreshRate }) | Select-Object -First 1; if ($vc) { $gpuDriver = "$($vc.Name) $($vc.DriverVersion)" } }
} catch { $gpuDriver = "nao_verificado: $($_.Exception.Message)" }
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$manifest = [ordered]@{
    versao_manifesto = 2; label = $Label; jogo = $Game; processo_alvo = $target; instancias_alvo = $running.Count; notas = $Notes
    inicio = (Get-Date).ToString('o'); delay_s = $DelaySec; duracao_s = $DurationSec; sessao_etw = $session
    elevado = $etw.Admin; performance_log_users = $etw.PerformanceLogUsers
    presentmon = [ordered]@{ exe = [IO.Path]::GetFileName($PM_EXE); sha256 = (Get-FpsPresentMonInfo).Sha256 }
    exe_jogo = @(if (-not $ProcessName) { Find-FpsGameInstalls $gp | ForEach-Object { $i = Get-Item -LiteralPath $_.exe; [ordered]@{ loja = $_.loja; versao = $i.VersionInfo.FileVersion; modificado = $i.LastWriteTime.ToString('o') } } })
    configuracoes_jogo = $iniInfo
    driver_gpu = $gpuDriver
    telemetria_gpu = if ($smi) { 'nvidia-smi' } else { 'indisponível (GPU não NVIDIA): GPU ocupada vem do PresentMon' }
    plano_energia = ((powercfg /getactivescheme) -join ' ').Trim()
    windows_build = "$($cv.CurrentBuild).$($cv.UBR)"
    processos_ativos = @(Get-Process | ForEach-Object { $_.ProcessName } | Sort-Object -Unique)
    status = 'em_andamento'; erro = $null; limpeza = $null; arquivos = $null; fim = $null
}
$mPath = Join-Path $dir 'manifest.json'
Write-FpsJson $manifest $mPath

function Start-FpsSampler([string]$Script, [string]$Name) {
    # Coletor em PowerShell oculto: 1 amostra/s, cada linha gravada na hora, termina sozinho no fim da janela.
    Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-NonInteractive', '-EncodedCommand', [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Script))) `
        -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $dir "$Name.out.txt") -RedirectStandardError (Join-Path $dir "$Name.err.txt")
}

$procs = [ordered]@{}
try {
    $total = $DelaySec + $DurationSec
    $pmArgs = @('--process_name', $target, '--output_file', "`"$(Join-Path $dir 'presentmon.csv')`"", '--delay', $DelaySec, '--timed', $DurationSec,
                '--terminate_after_timed', '--no_console_stats', '--date_time', '--track_pc_latency', '--session_name', $session, '--stop_existing_session')
    $procs.presentmon = Start-Process -FilePath $PM_EXE -ArgumentList $pmArgs -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $dir 'presentmon.out.txt') -RedirectStandardError (Join-Path $dir 'presentmon.err.txt')
    if ($smi) {
        # nvidia-smi em loop (-lms/-f) guarda tudo em buffer e perde os dados ao ser encerrado → 1 consulta/s gravada na hora.
        $gpuCsv = (Join-Path $dir 'gpu.csv').Replace("'", "''")
        $procs.nvidia_smi = Start-FpsSampler @"
`$f = '$gpuCsv'; `$q = '--query-gpu=$GPU_FIELDS'; `$end = (Get-Date).AddSeconds($($total + 3)); `$enc = New-Object Text.UTF8Encoding(`$false)
[IO.File]::WriteAllLines(`$f, [string[]](& nvidia-smi `$q --format=csv,nounits), `$enc)
while ((Get-Date) -lt `$end) { Start-Sleep -Milliseconds 1000; `$l = & nvidia-smi `$q --format=csv,noheader,nounits; if (`$l) { [IO.File]::AppendAllLines(`$f, [string[]]`$l, `$enc) } }
"@ 'nvidia-smi'
    }
    # CPU via WMI (nomes de classe não mudam com o idioma do Windows; o typeperf usava nomes em inglês e falhava em pt-BR).
    $cpuCsv = (Join-Path $dir 'cpu.csv').Replace("'", "''")
    $procs.cpu = Start-FpsSampler @"
`$f = '$cpuCsv'; `$end = (Get-Date).AddSeconds($($total + 2)); `$enc = New-Object Text.UTF8Encoding(`$false); `$ic = [Globalization.CultureInfo]::InvariantCulture
[IO.File]::WriteAllLines(`$f, [string[]]@('timestamp,util_total_pct,perf_vs_base_pct,max_core_pct,dpc_pct,interrupt_pct'), `$enc)
while ((Get-Date) -lt `$end) {
  `$t0 = Get-Date
  try {
    `$all = @(Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -ErrorAction Stop)
    `$tot = `$all | Where-Object { `$_.Name -eq '_Total' } | Select-Object -First 1
    `$cores = @(`$all | Where-Object { `$_.Name -notmatch '_Total' } | ForEach-Object { [double]`$_.PercentProcessorTime })
    `$mx = if (`$cores.Count) { (`$cores | Measure-Object -Maximum).Maximum } else { '' }
    `$l = '{0},{1},{2},{3},{4},{5}' -f `$t0.ToString('yyyy-MM-ddTHH:mm:ss.fff', `$ic), `$tot.PercentProcessorUtility, `$tot.PercentProcessorPerformance, `$mx, `$tot.PercentDPCTime, `$tot.PercentInterruptTime
    [IO.File]::AppendAllLines(`$f, [string[]]@(`$l), `$enc)
  } catch { }
  `$wait = 1000 - ((Get-Date) - `$t0).TotalMilliseconds; if (`$wait -gt 0) { Start-Sleep -Milliseconds ([int]`$wait) }
}
"@ 'cpu'

    Write-Host "Captura '$Label': gravação começa em $DelaySec s e dura $DurationSec s. Volte ao jogo."
    Start-Sleep -Seconds 1
    if ($procs.presentmon.HasExited) { throw "PresentMon encerrou imediatamente: $((Get-Content (Join-Path $dir 'presentmon.err.txt') -Raw))" }   # policy-allow:own-child
    if ($TestAbortAfterSec -gt 0) { Start-Sleep -Seconds $TestAbortAfterSec; Stop-Process -Id $procs.presentmon.Id -Force; throw "abortado pelo teste após $TestAbortAfterSec s" }   # policy-allow:own-child
    Start-Sleep -Seconds ([Math]::Max(0, $DelaySec - 1)); Beep 1
    if (-not $procs.presentmon.WaitForExit(($DurationSec + 30) * 1000)) { throw "PresentMon não terminou no tempo limite ($($DurationSec + 30) s)" }   # policy-allow:own-child
    Beep 2
    # Coletores terminam sozinhos logo após a janela; espera-os em vez de encerrá-los à força.
    foreach ($k in 'nvidia_smi', 'cpu') { if ($procs.Contains($k) -and $procs[$k]) { $null = $procs[$k].WaitForExit(10000) } }   # policy-allow:own-child
    $manifest.status = 'ok'
} catch {
    $manifest.status = 'erro'; $manifest.erro = $_.Exception.Message
} finally {
    # ---------- limpeza verificada (R-07). Cada etapa isolada: nenhuma falha aborta as seguintes.
    $ErrorActionPreference = 'Continue'
    $rx = [regex]::Escape($session); $cleanErr = @()
    foreach ($k in @($procs.Keys)) {
        $p = $procs[$k]
        try { if ($p -and -not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction Stop } } catch { $cleanErr += "stop $k`: $($_.Exception.Message)" }   # policy-allow:own-child
    }
    Start-Sleep -Milliseconds 500
    try { if ((logman query -ets 2>$null) -match $rx) { $null = & $PM_EXE --terminate_existing_session --session_name $session 2>$null } } catch { $cleanErr += "pm-terminate: $($_.Exception.Message)" }
    try { if ((logman query -ets 2>$null) -match $rx) { $null = logman stop $session -ets 2>$null } } catch { $cleanErr += "logman stop: $($_.Exception.Message)" }
    $leftP = @(); $leftE = @()
    try { $leftP = @($procs.Keys | Where-Object { $procs[$_] -and (Get-Process -Id $procs[$_].Id -ErrorAction SilentlyContinue) }) } catch { $cleanErr += "check procs: $($_.Exception.Message)" }
    try { $leftE = @((logman query -ets 2>$null) | Where-Object { $_ -match $rx } | ForEach-Object { $_.Trim() }) } catch { $leftE = @('verificação falhou'); $cleanErr += "check etw: $($_.Exception.Message)" }
    $manifest.limpeza = [ordered]@{ processos_restantes = $leftP; sessoes_etw_restantes = $leftE; erros = $cleanErr; ok = ($leftP.Count -eq 0 -and $leftE.Count -eq 0) }
    $manifest.arquivos = [ordered]@{}
    foreach ($f in 'presentmon.csv', 'gpu.csv', 'cpu.csv') { $fp = Join-Path $dir $f; $manifest.arquivos[$f] = if (Test-Path -LiteralPath $fp) { (Get-Item -LiteralPath $fp).Length } else { 0 } }
    # Sem quadros não é "ok". GPU (só NVIDIA) e CPU são complementares: ausência vira aviso, não erro.
    if ($manifest.status -eq 'ok') {
        if ($manifest.arquivos['presentmon.csv'] -le 0) { $manifest.status = 'erro'; $manifest.erro = 'captura sem quadros (presentmon.csv vazio)' }
        $avisos = @()
        if ($smi -and $manifest.arquivos['gpu.csv'] -le 0) { $avisos += 'gpu.csv vazio' }
        if ($manifest.arquivos['cpu.csv'] -le 60) { $avisos += 'cpu.csv sem amostras' }
        $manifest.avisos = $avisos
    }
    $manifest.fim = (Get-Date).ToString('o')
    Write-FpsJson $manifest $mPath
}
if (-not $manifest.limpeza.ok) { Write-Warning "LIMPEZA INCOMPLETA: $($manifest.limpeza | ConvertTo-Json -Compress)" }
Write-Host "Status: $($manifest.status) $($manifest.erro) · Pasta: $dir"
[pscustomobject]@{ Dir = $dir; Status = $manifest.status; Error = $manifest.erro; CleanupOk = $manifest.limpeza.ok }
