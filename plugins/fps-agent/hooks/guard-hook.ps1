# Hook PreToolUse do FPS Agent (ativo enquanto uma skill do plugin está em uso).
# Lê o JSON da chamada no stdin. Comandos (Bash/PowerShell) e edições de arquivo (Write/Edit/MultiEdit/NotebookEdit) proibidos
# => sai com código 2 e o motivo no stderr (o Claude Code bloqueia). JSON ilegível => não decide (sai 0): FpsSafety e
# permissões continuam protegendo; erro inesperado do próprio hook => bloqueia (falha fechado).
$ErrorActionPreference = 'Stop'
try { . (Join-Path $PSScriptRoot 'GuardRules.ps1') } catch { [Console]::Error.WriteLine("FPS Agent: regras do hook não carregaram ($($_.Exception.Message)) — comando bloqueado por segurança."); exit 2 }
try { $raw = [Console]::In.ReadToEnd(); if (-not $raw) { exit 0 }; $j = $raw | ConvertFrom-Json } catch { exit 0 }
try {
    $ti = if ($j.PSObject.Properties['tool_input']) { $j.tool_input } else { $null }
    $why = $null; $what = ''
    if ($ti -and $ti.PSObject.Properties['command'] -and $ti.command) {
        $what = [string]$ti.command
        $why = Test-FpsGuardCommand $what $false
        if (-not $why) { $why = Test-FpsGuardCommand $what (Test-FpsGameOrAnticheatRunning) }
    } else {
        foreach ($k in 'file_path', 'notebook_path', 'path') { if ($ti -and $ti.PSObject.Properties[$k] -and $ti.$k) { $what = [string]$ti.$k; $why = Test-FpsGuardFile $what; break } }
    }
    # Diagnóstico opcional (testes): registra cada decisão do hook.
    if ($env:FPSAGENT_HOOK_LOG) { try { [IO.File]::AppendAllText($env:FPSAGENT_HOOK_LOG, ("{0}`t{1}`t{2}`n" -f (Get-Date -Format o), $(if ($why) { 'DENY' } else { 'ALLOW' }), $what), (New-Object Text.UTF8Encoding($false))) } catch { } }
    if ($why) {
        [Console]::Error.WriteLine("FPS Agent bloqueou: $why Explique ao usuário em linguagem simples e siga pelo caminho seguro.")
        exit 2
    }
    exit 0
} catch { [Console]::Error.WriteLine("FPS Agent: erro no hook de segurança ($($_.Exception.Message)) — comando bloqueado por segurança."); exit 2 }
