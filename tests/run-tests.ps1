# Executa todas as suítes. Falha (exit 1) se qualquer suíte falhar, sair com código ≠ 0 ou não imprimir seu resumo.
param([string[]]$Suites = @('Test-StaticPolicy.ps1', 'Test-Safety.ps1', 'Test-DiagReadOnly.ps1', 'Test-GuardHook.ps1', 'Test-E2E-Apply.ps1', 'Test-Capture.ps1'), [switch]$SkipPython)
$ErrorActionPreference = 'Continue'
$here = $PSScriptRoot
$rows = @(); $bad = $false
foreach ($s in $Suites) {
    Write-Host "`n### $s" -ForegroundColor Cyan
    $out = @(powershell -NoProfile -ExecutionPolicy Bypass -File $(if ([IO.Path]::IsPathRooted($s)) { $s } else { Join-Path $here $s }) 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $out | Where-Object { $_ -match '^\s+(PASS|FAIL|SKIP)|^\[|WARNING|Exception|error' } | ForEach-Object { Write-Host $_ }
    $sum = $out | Where-Object { $_ -match '^\[(\w+)\] (\d+) pass, (\d+) fail, (\d+) skip' } | Select-Object -Last 1
    if ($sum -and $sum -match '^\[(\w+)\] (\d+) pass, (\d+) fail, (\d+) skip') {
        $rows += [pscustomobject]@{ Suite = $Matches[1]; Pass = [int]$Matches[2]; Fail = [int]$Matches[3]; Skip = [int]$Matches[4]; Exit = $code }
        if ([int]$Matches[3] -gt 0 -or $code -ne 0) { $bad = $true }
    } else {
        $rows += [pscustomobject]@{ Suite = $s; Pass = 0; Fail = 1; Skip = 0; Exit = $code }; $bad = $true
        Write-Host "  SEM RESUMO (a suíte abortou?) — últimas linhas:" -ForegroundColor Red; $out | Select-Object -Last 8 | ForEach-Object { Write-Host "    $_" }
    }
}
if (-not $SkipPython) {
Write-Host "`n### Python (test_*.py)" -ForegroundColor Cyan
Push-Location (Join-Path $here '..')
$env:PYTHONIOENCODING = 'utf-8'   # console cp1252 quebrava a saída com 'Δ' (revisão I8)
$pyOut = @(python -m unittest discover -s tests -p "test_*.py" 2>&1 | ForEach-Object { "$_" })
$py = $LASTEXITCODE
Pop-Location
$pyOut | Where-Object { $_ -match '^(Ran|OK|FAILED|FAIL:|ERROR:)' } | ForEach-Object { Write-Host $_ }
$ran = $pyOut | Where-Object { $_ -match '^Ran (\d+) test' } | Select-Object -Last 1
$pyN = if ($ran -match '^Ran (\d+)') { [int]$Matches[1] } else { 0 }
$rows += [pscustomobject]@{ Suite = 'Python'; Pass = $(if ($py -eq 0) { $pyN } else { 0 }); Fail = $(if ($py -eq 0) { 0 } else { 1 }); Skip = 0; Exit = $py }
if ($py -ne 0 -or $pyN -eq 0) { $bad = $true }
}
Write-Host "`n===== RESUMO"
$rows | Format-Table Suite, Pass, Fail, Skip, Exit -AutoSize | Out-String | Write-Host
if ($bad) { Write-Host "RESULTADO: FALHA" -ForegroundColor Red; exit 1 } else { Write-Host "RESULTADO: OK" -ForegroundColor Green; exit 0 }
