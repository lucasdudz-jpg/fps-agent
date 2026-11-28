<#
.SYNOPSIS  Executa um lote APROVADO de mudanças (ou restaurações) via FpsSafety e grava o resultado em JSON.
.DESCRIPTION
  Chamado pelo fpsagent.ps1 — direto (mudanças de usuário: HKCU, .ini) ou elevado com 1 UAC (HKLM, serviços, grupos,
  ponto de restauração). Toda regra do FpsSafety continua valendo aqui: Guard (jogo fechado), lista de bloqueio sem
  override, backup antes, verificação depois, ledger.
  Arquivo de tarefa (JSON):
    { "task": "apply", "changeSet": "...", "approval": "<palavras do usuário>", "restorePoint": true,
      "changes": [ { "type": "ini|registry|powerplan|service|localgroup", "spec": {...}, "description": "...", "finding": "JOGO-02" } ] }
    { "task": "restore", "ids": ["<id>", ...], "force": false }
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$TaskFile, [Parameter(Mandatory)][string]$ResultFile, [string]$DataDir)
$ErrorActionPreference = 'Stop'
if ($DataDir) { $env:FPSAGENT_DATA = $DataDir }   # o processo elevado não herda variáveis; a pasta de dados é a do usuário que joga
$out = [ordered]@{ inicio = (Get-Date).ToString('o'); elevado = $false; restorePoint = $null; resultados = @(); erro = $null }
try {
    Import-Module (Join-Path $PSScriptRoot 'FpsSafety.psm1') -Force
    . (Join-Path $PSScriptRoot '..\lib\FpsCommon.ps1')
    $out.elevado = Test-FpsElevated
    $t = Get-Content -LiteralPath $TaskFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $g = Test-FpsGameClosed
    if (-not $g.Closed) { throw "Guard bloqueou (feche o jogo e o anti-cheat): $($g.Blockers -join ', ') $($g.Error)" }
    if ($t.task -eq 'apply') {
        if ("$($t.approval)".Trim().Length -lt 3) { throw 'Lote sem aprovação do usuário.' }
        if ($t.PSObject.Properties['restorePoint'] -and $t.restorePoint) {
            if ($out.elevado) { $out.restorePoint = New-FpsRestorePoint -Description "antes de $($t.changeSet)" }
            else { $out.restorePoint = [ordered]@{ Created = $false; Note = 'sem elevação neste lote' } }
        }
        foreach ($c in @($t.changes)) {
            $r = [ordered]@{ finding = $(if ($c.PSObject.Properties['finding']) { $c.finding } else { $null }); type = $c.type; description = $c.description }
            try {
                $res = Invoke-FpsChange -Type $c.type -Spec (ConvertTo-FpsHashtable $c.spec) -ChangeSet $t.changeSet -Approval $t.approval -Description $c.description
                $r.id = $res.Id; $r.status = $res.Status; $r.before = $res.Before; $r.after = $res.After; $r.error = $res.Error
            } catch { $r.status = 'recusado'; $r.error = $_.Exception.Message }
            $out.resultados += [pscustomobject]$r
        }
    } elseif ($t.task -eq 'restore') {
        $force = [bool]($t.PSObject.Properties['force'] -and $t.force)
        foreach ($id in @($t.ids)) {
            try { $res = Restore-FpsChange -Id $id -Force:$force; $out.resultados += [pscustomobject]@{ id = $id; status = $res.Status; diffs = $res.Diffs; error = $res.Error } }
            catch { $out.resultados += [pscustomobject]@{ id = $id; status = 'recusado'; error = $_.Exception.Message } }
        }
    } else { throw "Tarefa desconhecida: $($t.task)" }
} catch { $out.erro = $_.Exception.Message }
$out.fim = (Get-Date).ToString('o')
[IO.File]::WriteAllText($ResultFile, ($out | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
