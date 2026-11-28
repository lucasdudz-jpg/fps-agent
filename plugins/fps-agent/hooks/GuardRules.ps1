# Regras do hook de segurança (dot-source). Funções puras: recebem o comando (ou o arquivo) e se o jogo está aberto; devolvem o
# motivo do bloqueio ou $null. Testadas em tests/Test-GuardHook.ps1. É uma rede de segurança a mais — o FpsSafety continua valendo.
# (?s): os padrões atravessam linhas (um comando de várias linhas não escapa). Revisão independente C3.
Set-StrictMode -Version 2.0

$script:GameAc = '(RainbowSix\w*|BEService\w*|BEDaisy|sen_service|sen_launcher|EasyAntiCheat\w*)'
$script:FpsDenyAlways = @(
    @{ rx = '(?is)fpsagent\.ps1"?\s+canary\b'; why = 'canário do hook: o hook de segurança está ATIVO (comportamento esperado).' }
    @{ rx = '(?is)\bbcdedit\b.*\b(hypervisorlaunchtype|testsigning|nointegritychecks|loadoptions|disableelamdrivers|bootdebug|debug)\b'; why = 'bcdedit mexe na inicialização/segurança do Windows (pode desligar a Integridade de Memória e tirar você da ranqueada).' }
    @{ rx = '(?is)(Set-ItemProperty|New-ItemProperty|Remove-ItemProperty|Remove-Item|Rename-Item|reg(\.exe)?\s+(add|delete|import|restore|load)|\[Microsoft\.Win32\.Registry\]::SetValue|\.SetValue\(|\.DeleteValue\(|CreateSubKey\(|DeleteSubKey).*(DeviceGuard|HypervisorEnforcedCodeIntegrity|EnableVirtualizationBasedSecurity|LsaCfgFlags|SecureBoot|Control\\CI\b|Control\\Lsa|Windows Defender|WindowsFirewall|FirewallPolicy|SharedAccess|\\FVE\b|FeatureSettingsOverride|Image File Execution Options)'; why = 'Alterar VBS/Integridade de Memória/Secure Boot/Defender/firewall/BitLocker é proibido (proteções exigidas pela ranqueada e pelo sistema).' }
    @{ rx = '(?is)\bregedit(\.exe)?\b.*\s/s\b'; why = 'Importar arquivo de registro em silêncio é proibido (o agente só altera o registro pelo FpsSafety).' }
    @{ rx = '(?is)\b(Set-MpPreference|Add-MpPreference)\b.*(-Disable|-Exclusion)|(Set-ItemProperty|New-ItemProperty|reg(\.exe)?\s+add).*(DisableAntiSpyware|DisableRealtimeMonitoring)'; why = 'Desativar ou criar exceções no Microsoft Defender é proibido.' }
    @{ rx = '(?is)\bnetsh\b.*\badvfirewall\b.*\b(off|disable)\b|Set-NetFirewallProfile\b.*-Enabled\s+(\$?false|0)|Disable-NetFirewallRule|Remove-NetFirewallRule'; why = 'Desligar o firewall é proibido.' }
    @{ rx = '(?is)\b(Disable-Tpm|Clear-Tpm|Initialize-Tpm|Disable-BitLocker|Suspend-BitLocker)\b|\bmanage-bde\b.*-(off|protectors\s+-(delete|disable))'; why = 'TPM/BitLocker são proteções do sistema — fora do escopo do FPS Agent.' }
    @{ rx = ('(?is)(Stop-Service|Set-Service|Remove-Service|Suspend-Service|Restart-Service|\bsc(\.exe)?\s+(stop|config|delete|pause|failure)|\btaskkill\b|Stop-Process|\bnet\s+stop|\bwmic\b).*\b' + $script:GameAc + '\b|\b' + $script:GameAc + '\b.*(Stop-Service|Set-Service|Remove-Service|Suspend-Service|Restart-Service|Stop-Process|\btaskkill\b)'); why = 'Serviços e processos do jogo/anti-cheat nunca são parados nem alterados.' }
    @{ rx = ('(?is)\b' + $script:GameAc + '\b.*(PriorityClass|ProcessorAffinity|\.MainModule|\.Modules\b|-Module\b|-FileVersionInfo|\.StartTime|StartTime\b|\.Path\b|Select(-Object)?\b[^|;]*\b(Path|CPU|Modules|Handles?|StartTime|MainModule)\b|\.CPU\b|\.Handle\b|\.Kill\(|Set-ProcessMitigation|Debug-Process|Win32_Process|CIM_Process|-IncludeUserName)|(PriorityClass|ProcessorAffinity|Set-ProcessMitigation|Debug-Process|Win32_Process|CIM_Process)\b.*\b' + $script:GameAc + '\b'); why = 'O agente nunca abre, lê por dentro, encerra nem altera o processo do jogo/anti-cheat (só nome e Id).' }
    @{ rx = '(?is)\b(OpenProcess|WriteProcessMemory|ReadProcessMemory|CreateRemoteThread|VirtualAllocEx|NtCreateThreadEx|SetWindowsHookEx|NtSuspendProcess|DebugActiveProcess)\b'; why = 'APIs de acesso a outros processos são proibidas (anti-cheat).' }
    @{ rx = '(?is)\b(RTSS|RivaTuner|MSIAfterburner|Cheat\s*Engine|cheatengine|ExtremeInjector|Xenos|ProcessHacker|SystemInformer|AutoHotkey|AHK)\b.*\.exe|Start-Process.*(RTSS|RivaTuner|Afterburner|cheatengine|Injector|AutoHotkey)'; why = 'O agente não executa overlays, injetores, macros nem ferramentas de memória.' }
    @{ rx = '(?is)(Remove-Item|\bdel\b|\berase\b|\brm\b|\brmdir\b|\brd\b|Clear-Content|Set-Content|Out-File|Move-Item|Rename-Item|>{1,2}).*FPSAgent([\\/]+)?(["''\s;|)]|$)|(Remove-Item|\bdel\b|\berase\b|\brm\b|\brmdir\b|\brd\b|Clear-Content|Set-Content|Out-File|Add-Content|Move-Item|Rename-Item|>{1,2}).*FPSAgent[\\/]+(ledger\.jsonl|journal\.jsonl|backups)'; why = 'O histórico de mudanças (ledger, journal, backups) não pode ser apagado nem editado: é o que permite desfazer.' }
    @{ rx = '(?is)\b(irm|iwr|Invoke-RestMethod|Invoke-WebRequest|curl|wget)\b.*\|\s*(iex|Invoke-Expression)\b|\b(iex|Invoke-Expression)\b\s*\(?\s*\(?\s*(irm|iwr|Invoke-RestMethod|Invoke-WebRequest|New-Object\s+Net\.WebClient)'; why = 'Baixar e executar script da internet direto (irm | iex) é proibido.' }
)
$script:FpsDenyWhileGameRunning = @(
    @{ rx = '(?is)(Set-ItemProperty|New-ItemProperty|Remove-ItemProperty|\breg(\.exe)?\s+(add|delete|import)|\bsc(\.exe)?\s+config|Set-Service|Stop-Service|powercfg(\.exe)?\s+[-/](setactive|s|change|x|setacvalueindex|setdcvalueindex|duplicatescheme|delete|import)\b)'; why = 'O jogo/anti-cheat está aberto: mudanças no sistema só com o jogo fechado.' }
    @{ rx = '(?is)fpsagent\.ps1"?\s+(apply|undo|setup)\b'; why = 'O jogo/anti-cheat está aberto: aplicar/desfazer/preparar só com o jogo fechado.' }
    @{ rx = '(?is)nvidiaProfileInspector|NvAppMcpServer|127\.0\.0\.1:1350\d|127\.0\.0\.1:1351\d|localhost:1350\d'; why = 'Ferramentas do driver/NVIDIA App só com o jogo fechado.' }
    @{ rx = '(?is)(Set-Content|Out-File|Add-Content|Copy-Item|Move-Item|Remove-Item)\s+[^|;]*GameSettings\.ini|>{1,2}\s*[^|;]*GameSettings\.ini'; why = 'O arquivo de configurações do jogo só é alterado com o jogo fechado (e sempre pelo fpsagent apply).' }
)

function Test-FpsGuardCommand([string]$Command, [bool]$GameRunning) {
    if (-not $Command) { return $null }
    foreach ($r in $script:FpsDenyAlways) { if ($Command -match $r.rx) { return $r.why } }
    if ($GameRunning) { foreach ($r in $script:FpsDenyWhileGameRunning) { if ($Command -match $r.rx) { return $r.why } } }
    return $null
}

function Test-FpsGuardFile([string]$Path) {
    # Edição direta de arquivos (ferramentas Write/Edit) que pularia backup, Guard e ledger.
    if (-not $Path) { return $null }
    if ($Path -match '(?i)GameSettings\.ini$') { return 'O GameSettings.ini só é alterado pelo "fpsagent.ps1 apply" (backup + Guard + verificação), nunca editado direto.' }
    if ($Path -match '(?i)FPSAgent[\\/]+(ledger\.jsonl|journal\.jsonl)$|FPSAgent[\\/]+backups[\\/]') { return 'O histórico de mudanças e os backups não podem ser editados: use os comandos note/undo do fpsagent.' }
    return $null
}

function Test-FpsGameOrAnticheatRunning {
    # Só nomes (sem handle). Mesmo conjunto bloqueante do perfil do jogo, mais enxuto para ser rápido.
    try {
        if (Get-Process -Name 'RainbowSix', 'RainbowSix_BE', 'RainbowSix_Vulkan', 'RainbowSixHelper', 'BEService', 'BEService_x64', 'sen_service', 'sen_launcher', 'EasyAntiCheat', 'EasyAntiCheat_EOS' -ErrorAction SilentlyContinue) { return $true }
        foreach ($s in 'BEService', 'sen_service', 'EasyAntiCheat_EOS') { $v = Get-Service -Name $s -ErrorAction SilentlyContinue; if ($v -and $v.Status -ne 'Stopped') { return $true } }
        return $false
    } catch { return $true }   # falha fechado
}
