# AC-14 / AC-15 — varredura estática do código de tools/ por padrões proibidos.
# Isenção só por REGRA e por LINHA: comentário "policy-allow:<regra>" na própria linha (listado no fim).
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestKit.ps1')
$root = Resolve-Path (Join-Path $PSScriptRoot '..\plugins\fps-agent')
$files = @(Get-ChildItem (Join-Path $root 'tools') -Recurse -Include *.ps1, *.psm1, *.py)
$script:allowed = @()

$rules = [ordered]@{
    'persist'      = @('New-Service', 'sc(\.exe)?\s+create', 'Register-ScheduledTask', 'schtasks', 'New-ScheduledTask', 'Set-Service\b.*-StartupType\s+Automatic', 'Start Menu\\Programs\\Startup')
    'run-write'    = @('(Set|New)-ItemProperty.*CurrentVersion\\Run', 'SetValue\(.*CurrentVersion\\Run')
    'run-read'     = @('CurrentVersion\\Run(?!Once)')
    'proc-api'     = @('OpenProcess', 'WriteProcessMemory', 'ReadProcessMemory', 'CreateRemoteThread', 'VirtualAllocEx', 'SetWindowsHookEx', 'LoadLibrary',
                       'NtSuspendProcess', 'DebugActiveProcess', 'Add-Type', 'DllImport', '\bctypes\b', 'Win32_Process\b', 'PriorityClass', 'ProcessorAffinity')
    'proc-handle'  = @('\$_\.Path\b', '\.StartTime\b', '\$_\.CPU\b', '\.MainModule', '\.Modules\b', '\.Handle\b', 'Get-Process[^|]*\|[^|]*\b(Path|CPU|StartTime|Modules)\b')
    'own-child'    = @('\.Kill\(', 'Stop-Process', 'Debug-Process', 'WaitForExit', 'HasExited')
    'overlay-detect' = @('RTSS', 'RivaTuner', 'Afterburner', 'inject', 'nvidiaProfileInspector')
}

function Scan([string]$RuleId) {
    $hits = @()
    foreach ($f in $files) {
        $n = 0
        foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
            $n++
            if ($line.TrimStart().StartsWith('#')) { continue }
            foreach ($p in $rules[$RuleId]) {
                if ($line -match $p) {
                    if ($line -match "policy-allow:$RuleId\b") { $script:allowed += "$($f.Name):$n[$RuleId]" } else { $hits += "$($f.Name):$n [$p]" }
                }
            }
        }
    }
    return , @($hits | Select-Object -Unique)
}

Test-Case 'AC-14 não cria serviços, tarefas agendadas nem itens de inicialização' { $h = Scan 'persist'; Assert-Equal 0 $h.Count ($h -join '; ') }
Test-Case 'AC-14 nenhuma escrita direta em chaves Run (só desativar via StartupApproved)' { $h = Scan 'run-write'; Assert-Equal 0 $h.Count ($h -join '; ') }
Test-Case 'AC-14 toda menção a chaves Run está marcada como leitura' { $h = Scan 'run-read'; Assert-Equal 0 $h.Count ($h -join '; ') }
Test-Case 'AC-15 sem APIs de interação com processos' { $h = Scan 'proc-api'; Assert-Equal 0 $h.Count ($h -join '; ') }
Test-Case 'AC-15 sem propriedades que abrem handle de processo' { $h = Scan 'proc-handle'; Assert-Equal 0 $h.Count ($h -join '; ') }
Test-Case 'AC-15 controle de processo só sobre filhos próprios (marcados)' { $h = Scan 'own-child'; Assert-Equal 0 $h.Count ($h -join '; ') }
Test-Case 'AC-15 sem overlays/injeção (detecção marcada)' { $h = Scan 'overlay-detect'; Assert-Equal 0 $h.Count ($h -join '; ') }
Test-Case 'AC-15 Stop-Process nunca recebe nome de processo (só -Id de filho)' {
    $bad = @()
    foreach ($f in $files) { $n = 0; foreach ($l in [IO.File]::ReadAllLines($f.FullName)) { $n++; if ($l -match 'Stop-Process' -and $l -notmatch 'Stop-Process\s+-Id\s+\$') { $bad += "$($f.Name):$n" } } }
    Assert-Equal 0 $bad.Count ($bad -join '; ')
}
Test-Case 'Nenhuma função com nome de apelido embutido do PowerShell (o apelido vence a função sem aviso)' {
    # Regressão: a função "NV" do inventário era engolida pelo apelido nv (New-Variable) e todo "não verificado" virava nulo.
    $bad = @()
    $all = @(Get-ChildItem $root -Recurse -Include *.ps1, *.psm1)
    foreach ($f in $all) { foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f.FullName), '(?im)^\s*function\s+([\w-]+)')) { $n = $m.Groups[1].Value; if (Get-Alias -Name $n -ErrorAction SilentlyContinue) { $bad += "$($f.Name): $n" } } }
    Assert-Equal 0 $bad.Count ($bad -join '; ')
}
Test-Case 'Scripts PowerShell têm BOM UTF-8 (o PowerShell 5.1 lê arquivo sem BOM como ANSI e corrompe acentos)' {
    $bad = @(Get-ChildItem $root -Recurse -Include *.ps1, *.psm1 | Where-Object { $b = [IO.File]::ReadAllBytes($_.FullName); -not ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) } | ForEach-Object Name)
    Assert-Equal 0 $bad.Count ($bad -join '; ')
}
Write-Host ("Isenções policy-allow: " + (($script:allowed | Select-Object -Unique) -join ', '))
$r = Complete-Tests 'StaticPolicy'; $r
exit $r.Fail
