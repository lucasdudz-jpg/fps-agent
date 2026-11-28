<#
.SYNOPSIS  Adiciona o usuário atual ao grupo "Performance Log Users" (S-1-5-32-559) para o PresentMon rodar sem admin.
.DESCRIPTION
  Mudança classe C, registrada no ledger e reversível:  Restore-FpsChange -Id <id>  (como administrador).
  Rodar em PowerShell COMO ADMINISTRADOR, com o jogo fechado. Efeito só após logoff/logon.
#>
param([Parameter(Mandatory)][string]$Approval)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\safety\FpsSafety.psm1') -Force
$r = Invoke-FpsChange -Type localgroup -Spec @{ GroupSid = 'S-1-5-32-559'; Present = $true } -ChangeSet 'setup-etw-access' -Approval $Approval `
    -Description 'Permitir captura ETW (PresentMon) sem admin: usuário atual em Performance Log Users'
$r | Format-List Id, Status, Before, After, Error
if ($r.Status -eq 'applied') { Write-Host "OK. Faça logoff/logon para o grupo valer. Reverter: Import-Module .\tools\safety\FpsSafety.psm1; Restore-FpsChange -Id $($r.Id)" -ForegroundColor Green }
