# AC-42 — ponta a ponta do produto: fpsagent.ps1 apply → status → undo, só com alvos de TESTE (nenhuma configuração real):
#   chave HKCU:\Software\FPSAgentE2E (criada e removida) e uma CÓPIA temporária de um GameSettings.ini.
# Requer o jogo/anti-cheat fechados (o Guard bloqueia — e isso também é verificado). -IncludeAdmin testa o lote elevado
# (chave HKLM:\SOFTWARE\FPSAgentE2E) e pede 1 UAC ao usuário.
param([switch]$IncludeAdmin)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestKit.ps1')
$root = Resolve-Path (Join-Path $PSScriptRoot '..\plugins\fps-agent')
$cli = Join-Path $root 'tools\fpsagent.ps1'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("fpsagent-e2e-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $tmp | Out-Null
$env:FPSAGENT_DATA = Join-Path $tmp 'data'
$ini = Join-Path $tmp 'GameSettings.ini'
[IO.File]::WriteAllText($ini, "[DISPLAY_SETTINGS]`r`nVSync=1`r`nWindowMode=0`r`n[DISPLAY]`r`nNVReflex=0`r`n", (New-Object Text.UTF8Encoding($false)))
$iniHash = (Get-FileHash $ini -Algorithm SHA256).Hash
function Write-FpsJsonTest($o, [string]$Path) { [IO.File]::WriteAllText($Path, ($o | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false))) }
function Invoke-Cli([string[]]$a) { $ErrorActionPreference = 'Continue'; $o = & powershell -NoProfile -ExecutionPolicy Bypass -File $cli @a 2>&1 | ForEach-Object { "$_" }; return ($o -join "`n") }
Import-Module (Join-Path $root 'tools\safety\FpsSafety.psm1') -Force
$closed = (Test-FpsGameClosed).Closed
try {
    Test-Case 'AC-42 apply é bloqueado com o jogo aberto (Guard)' {
        if ($closed) { Skip-Test 'jogo fechado — caso coberto em Test-Safety com processo simulado' }
        $plan = Join-Path $tmp 'p0.json'
        Write-FpsJsonTest @{ changeSet = 'e2e0'; approval = 'teste automatizado'; changes = @(@{ type = 'registry'; spec = @{ Path = 'HKCU:\Software\FPSAgentE2E'; Name = 'X'; Kind = 'DWord'; Value = 1 }; description = 'teste' }) } $plan
        $o = Invoke-Cli @('apply', '-Plan', $plan)
        Assert-True ($o -match 'Feche o jogo') "saída: $o"
        Assert-True (-not (Test-Path 'HKCU:\Software\FPSAgentE2E')) 'chave criada com o jogo aberto'
    }
    Test-Case 'AC-42 apply (usuário) → status → undo devolve tudo exatamente' {
        if (-not $closed) { Skip-Test 'jogo/anti-cheat aberto' }
        $plan = Join-Path $tmp 'p1.json'
        Write-FpsJsonTest @{ changeSet = 'e2e-user'; approval = 'teste automatizado'; restorePoint = $false; changes = @(
                @{ type = 'registry'; spec = @{ Path = 'HKCU:\Software\FPSAgentE2E'; Name = 'GameModeTeste'; Kind = 'DWord'; Value = 1 }; description = 'chave de teste' },
                @{ type = 'ini'; spec = @{ File = $ini; Section = 'DISPLAY_SETTINGS'; Key = 'VSync'; Value = '0' }; description = 'VSync teste' },
                @{ type = 'ini'; spec = @{ File = $ini; Section = 'DISPLAY'; Key = 'NVReflex'; Value = '1' }; description = 'Reflex teste' }) } $plan
        $o = Invoke-Cli @('apply', '-Plan', $plan)
        Assert-True (([regex]::Matches($o, '\[applied\]')).Count -eq 3) "esperado 3 applied: $o"
        Assert-Equal 1 (Get-ItemProperty 'HKCU:\Software\FPSAgentE2E' -Name GameModeTeste).GameModeTeste
        Assert-True ((Get-Content $ini -Raw) -match 'VSync=0' -and (Get-Content $ini -Raw) -match 'NVReflex=1') 'ini não mudou'
        $s = Invoke-Cli @('status'); Assert-True ($s -match 'e2e-user') "status sem o conjunto: $s"
        $u = Invoke-Cli @('undo', '-ChangeSet', 'e2e-user')
        Assert-True (([regex]::Matches($u, '\[restored\]')).Count -eq 3) "esperado 3 restored: $u"
        Assert-True (-not (Test-Path 'HKCU:\Software\FPSAgentE2E')) 'chave criada não foi removida'
        Assert-Equal $iniHash (Get-FileHash $ini -Algorithm SHA256).Hash 'ini não voltou byte a byte'
        $u2 = Invoke-Cli @('undo', '-ChangeSet', 'e2e-user'); Assert-True ($u2 -match 'Nada ativo') "desfazer 2x deveria ser no-op: $u2"
    }
    Test-Case 'AC-42 plano sem aprovação é recusado' {
        $plan = Join-Path $tmp 'p2.json'
        Write-FpsJsonTest @{ changeSet = 'e2e-x'; approval = ''; changes = @() } $plan
        Assert-True ((Invoke-Cli @('apply', '-Plan', $plan)) -match 'approval') 'aceitou plano sem aprovação'
    }
    Test-Case 'AC-42 alvo de segurança é recusado mesmo num plano "aprovado"' {
        if (-not $closed) { Skip-Test 'jogo/anti-cheat aberto' }
        $plan = Join-Path $tmp 'p3.json'
        Write-FpsJsonTest @{ changeSet = 'e2e-neg'; approval = 'teste automatizado'; changes = @(@{ type = 'service'; spec = @{ Name = 'BEService'; StartMode = 'Disabled'; Stop = $true }; description = 'NUNCA' }) } $plan
        $o = Invoke-Cli @('apply', '-Plan', $plan)
        Assert-True ($o -match 'NEGADO|recusado|Permissão') "não recusou: $o"
    }
    Test-Case 'AC-42 lote elevado (HKLM de teste) com 1 UAC → undo' {
        if (-not $IncludeAdmin) { Skip-Test 'use -IncludeAdmin (pede 1 UAC por etapa)' }
        if (-not $closed) { Skip-Test 'jogo/anti-cheat aberto' }
        $plan = Join-Path $tmp 'p4.json'
        Write-FpsJsonTest @{ changeSet = 'e2e-admin'; approval = 'teste automatizado'; restorePoint = $false; changes = @(@{ type = 'registry'; spec = @{ Path = 'HKLM:\SOFTWARE\FPSAgentE2E'; Name = 'Teste'; Kind = 'DWord'; Value = 7 }; description = 'chave de teste HKLM' }) } $plan
        $o = Invoke-Cli @('apply', '-Plan', $plan); Assert-True ($o -match '\[applied\]') "apply elevado: $o"
        $u = Invoke-Cli @('undo', '-ChangeSet', 'e2e-admin'); Assert-True ($u -match '\[restored\]') "undo elevado: $u"
        Assert-True (-not (Test-Path 'HKLM:\SOFTWARE\FPSAgentE2E')) 'chave HKLM de teste ficou'
    }
} finally {
    if (Test-Path 'HKCU:\Software\FPSAgentE2E') { Remove-Item 'HKCU:\Software\FPSAgentE2E' -Recurse -Force }
    Remove-Item Env:\FPSAGENT_DATA -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
$r = Complete-Tests 'E2E'; $r
exit $r.Fail
