<#
.SYNOPSIS  Série de capturas para benchmark: 1 aquecimento (descartado) + N execuções, sem interação.
.DESCRIPTION
  Modo rota (padrão) — o usuário faz uma rota fixa a pé:
    1 bipe = gravação começou (faça a rota) · 2 bipes = terminou (volte ao início) · 3 bipes = série concluída
  Modo -BuiltinBenchmark — benchmark do próprio jogo (rota sempre igual, ~71 s + ~3 s de carregamento):
    1 bipe = clique em "Executar benchmark" · 3 bipes = série concluída
    A gravação começa -StartOffsetSec depois do bipe (cobre reação + carregamento) e termina antes do fim do
    benchmark. O resultado que o jogo grava (Documentos\My Games\Rainbow Six - Siege\Benchmark\*.ini) é copiado
    para a pasta da execução como conferência.
  Não toca no jogo: espera o processo aparecer só enumerando nomes (sem handle), como o Invoke-Capture.
.EXAMPLE
  .\Invoke-CaptureSeries.ps1 -Config baseline -BuiltinBenchmark -Runs 5 -Notes "benchmark do jogo"
#>
[CmdletBinding()]
param(
    [string]$Game = 'r6siege',
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9._-]{1,40}$')][string]$Config,
    [ValidateRange(1, 10)][int]$Runs = 5,
    [ValidateRange(5, 300)][int]$DurationSec = 60,
    [ValidateRange(5, 120)][int]$PauseSec = 30,
    [ValidateRange(0, 1800)][int]$WaitForGameSec = 900,
    [switch]$BuiltinBenchmark,
    [ValidateRange(0, 30)][int]$StartOffsetSec = 1,   # grava desde o bipe: a transição de início fica sempre dentro (análise --bench)
    [ValidateRange(0, 120)][int]$FirstBeepAfterSec = 10,
    [switch]$NoWarmup,
    [string]$Notes = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\FpsCommon.ps1')
$cap = Join-Path $PSScriptRoot 'Invoke-Capture.ps1'
$gp = Get-FpsGameProfile $Game
$base = [IO.Path]::GetFileNameWithoutExtension($gp.capture_process)
$benchDir = Get-FpsBenchmarkDir $gp

function Beep([int]$n) { for ($i = 0; $i -lt $n; $i++) { try { [console]::Beep(1000, 300) } catch {}; Start-Sleep -Milliseconds 150 } }

# Espera o jogo (só nomes de processo).
$deadline = (Get-Date).AddSeconds($WaitForGameSec)
while (-not (Get-Process -Name $base -ErrorAction SilentlyContinue)) {
    if ((Get-Date) -gt $deadline) { throw "O jogo ($($gp.capture_process)) não abriu em $WaitForGameSec s. Nada foi capturado." }
    Start-Sleep -Seconds 5
}

$labels = @()
if (-not $NoWarmup) { $labels += "$Config-aquecimento" }
$labels += 1..$Runs | ForEach-Object { "$Config-$_" }
$modo = if ($BuiltinBenchmark) { 'benchmark do jogo' } else { 'rota fixa' }
$notesFull = ("[$modo] " + $Notes).Trim()

if ($BuiltinBenchmark) { Write-Host "Jogo detectado. Primeiro bipe em $FirstBeepAfterSec s: clique em 'Executar benchmark'."; Start-Sleep -Seconds $FirstBeepAfterSec }
else { Write-Host "Jogo detectado. Primeira gravação começa em $PauseSec s." }

# Benchmark do jogo: gravação começa ~1 s após o bipe; o início real (carregamento, ~3,5 s após o clique) cai dentro
# dela para cliques em até ~25 s. A análise (--bench) usa 45 s após esse início → gravar 80 s se a duração não foi escolhida.
# (Com 8 s de atraso, um clique rápido fazia o benchmark começar antes da gravação — reflexBoost-1/2.)
if ($BuiltinBenchmark -and -not $PSBoundParameters.ContainsKey('DurationSec')) { $DurationSec = 80 }

$results = @()
foreach ($l in $labels) {
    $t0 = Get-Date
    if ($BuiltinBenchmark) {
        Beep 1
        $r = & $cap -Game $Game -Label $l -DurationSec $DurationSec -DelaySec $StartOffsetSec -NoBeep -Notes $notesFull | Select-Object -Last 1
    } else {
        $r = & $cap -Game $Game -Label $l -DurationSec $DurationSec -DelaySec $PauseSec -Notes $notesFull | Select-Object -Last 1
    }
    $results += [pscustomobject]@{ Label = $l; Status = $r.Status; Error = $r.Error; CleanupOk = $r.CleanupOk; Dir = $r.Dir; ResultadoJogo = $null }
    if ($r.Status -ne 'ok') { Write-Warning "Captura $l falhou: $($r.Error). Série interrompida."; break }
    if ($BuiltinBenchmark) {
        Start-Sleep -Seconds $PauseSec   # benchmark termina e o usuário fecha a tela de resultado
        $ini = Get-ChildItem -LiteralPath $benchDir -Filter 'Benchmark-*.ini' -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTime -gt $t0 } | Sort-Object LastWriteTime | Select-Object -Last 1
        if ($ini) { Copy-Item -LiteralPath $ini.FullName -Destination (Join-Path $r.Dir 'jogo-benchmark.ini'); $results[-1].ResultadoJogo = $ini.Name }
        else { Write-Warning "$l`: o jogo não gravou resultado de benchmark após o bipe (o benchmark rodou?)." }
    }
}
Beep 3
$results | Format-Table Label, Status, CleanupOk, ResultadoJogo, Error -AutoSize | Out-String | Write-Host
$results
