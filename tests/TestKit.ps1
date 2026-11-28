# Mini-harness de testes (sem dependências). Dot-source.
$script:TK = @{ Pass = 0; Fail = 0; Skip = 0; Failures = New-Object System.Collections.ArrayList }

function Test-Case([string]$Name, [scriptblock]$Body) {
    try { & $Body; $script:TK.Pass++; Write-Host "  PASS  $Name" -ForegroundColor Green }
    catch {
        if ($_.Exception.Message -like 'SKIP:*') { $script:TK.Skip++; Write-Host "  SKIP  $Name — $($_.Exception.Message.Substring(5))" -ForegroundColor Yellow; return }
        $script:TK.Fail++; [void]$script:TK.Failures.Add("$Name :: $($_.Exception.Message)")
        Write-Host "  FAIL  $Name — $($_.Exception.Message)" -ForegroundColor Red
    }
}
function Skip-Test([string]$Why) { throw "SKIP:$Why" }
function Assert-True($Cond, [string]$Msg = 'condição falsa') { if (-not $Cond) { throw $Msg } }
function Assert-Equal($Expected, $Actual, [string]$Msg = '') {
    if ("$Expected" -ne "$Actual") { throw "esperado <$Expected> obtido <$Actual> $Msg" }
}
function Assert-Throws([scriptblock]$Body, [string]$Like = '*') {
    $threw = $false; $m = ''
    try { & $Body } catch { $threw = $true; $m = $_.Exception.Message }
    if (-not $threw) { throw "esperava exceção ($Like), nada lançado" }
    if ($m -notlike $Like) { throw "exceção diferente: '$m' (esperado ~ '$Like')" }
}
function Complete-Tests([string]$Suite) {
    Write-Host ("[{0}] {1} pass, {2} fail, {3} skip" -f $Suite, $script:TK.Pass, $script:TK.Fail, $script:TK.Skip)
    return [pscustomobject]@{ Suite = $Suite; Pass = $script:TK.Pass; Fail = $script:TK.Fail; Skip = $script:TK.Skip; Failures = @($script:TK.Failures) }
}
