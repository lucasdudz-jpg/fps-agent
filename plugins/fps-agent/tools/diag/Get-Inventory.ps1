<#
.SYNOPSIS  Inventário SOMENTE LEITURA do PC (AC-01, AC-02). Base do diagnóstico (tools/analyze/rules.py).
.DESCRIPTION
  Não altera nada no sistema. Grava apenas <dados>\snapshots\inventory-<ts>.json e .md.
  Campos que não puderam ser lidos aparecem como status 'nao_verificado' com motivo — nunca como valor inventado.
  Portátil: qualquer marca de CPU/GPU/placa, desktop ou notebook, Windows em qualquer idioma.
  -NoBoostProbe: pula o teste de 3 s que verifica se o processador sobe acima do clock base (é pulado sozinho com o jogo aberto).
  -NoNvidiaApp: não consulta o servidor local do NVIDIA App (status do driver).
#>
[CmdletBinding()]
param([string]$Game = 'r6siege', [switch]$NoBoostProbe, [switch]$NoNvidiaApp, [string]$OutDir)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\FpsCommon.ps1')
$sw = [Diagnostics.Stopwatch]::StartNew()
$elevated = Test-FpsElevated
$gp = Get-FpsGameProfile $Game
$gameRunning = Get-FpsGameProcessRunning $gp
$gameOrAc = Test-FpsGameOrAnticheatActive $gp   # falha fechado: em dúvida, trata como aberto

function Section([string]$Name, [scriptblock]$Body) {
    try { $v = & $Body; if ($null -eq $v) { $v = [ordered]@{ status = 'vazio' } }; return $v }
    catch { return [ordered]@{ status = 'nao_verificado'; motivo = $_.Exception.Message } }
}
function Get-NotVerified([string]$why) { [ordered]@{ status = 'nao_verificado'; motivo = $why } }
function RegVal([string]$Path, [string]$Name) {
    $p = Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction SilentlyContinue
    if ($null -eq $p) { return $null } ; return $p.$Name
}
function Get-Vendor([string]$s) { if ($s -match 'NVIDIA|GeForce|RTX|GTX') { 'NVIDIA' } elseif ($s -match 'AMD|Radeon|ATI') { 'AMD' } elseif ($s -match 'Intel') { 'Intel' } else { 'outro' } }
function Get-GpuKind([string]$name) {
    # Heurística por nome: integradas da AMD ("AMD Radeon(TM) Graphics", "Radeon 780M"...) e da Intel (UHD/Iris/Arc Graphics de notebook).
    if ($name -match 'NVIDIA|GeForce|Quadro|RTX|GTX') { return 'dedicada' }
    if ($name -match 'Radeon\s*(\(TM\)\s*)?(RX|Pro)\s|Radeon RX|Arc\s*\(TM\)\s*A\d|Arc A\d|Arc B\d') { return 'dedicada' }
    if ($name -match 'Radeon(\(TM\))?\s*Graphics|Radeon\s*\d{3}M|Vega\s*\d*\s*Graphics|UHD|Iris|HD Graphics|Intel\(R\) Graphics|Arc\(TM\) Graphics') { return 'integrada' }
    if ($name -match 'Basic Display|Microsoft|Remote|Virtual|Parsec|Meta') { return 'virtual' }
    return 'desconhecida'
}

$inv = [ordered]@{}
$inv.meta = [ordered]@{ ferramenta = 'FPS Agent Get-Inventory 2.0'; versao_schema = 2; gerado = (Get-Date).ToString('o'); elevado = $elevated; jogo_aberto = $gameRunning; jogo_ou_anticheat_ativo = $gameOrAc
    computador_hash = (Get-FileHash -InputStream ([IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($env:COMPUTERNAME))) -Algorithm SHA256).Hash.Substring(0, 12) }

$inv.os = Section 'os' {
    $os = Get-CimInstance Win32_OperatingSystem; $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $dv = if ($cv.PSObject.Properties['DisplayVersion']) { $cv.DisplayVersion } else { $null }
    [ordered]@{ nome = $os.Caption; versao = $dv; build = [int]$os.BuildNumber; ubr = $cv.UBR; idioma = (Get-UICulture).Name
        ultimo_boot = $os.LastBootUpTime.ToString('o')
        reinicio_pendente = ((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')) }
}
$inv.equipamento = Section 'equipamento' {
    $cs = Get-CimInstance Win32_ComputerSystem; $enc = @((Get-CimInstance Win32_SystemEnclosure).ChassisTypes)
    $bat = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
    $laptopTypes = 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32
    [ordered]@{ fabricante = $cs.Manufacturer; modelo = $cs.Model; chassis = $enc
        # Bateria sozinha não basta: um nobreak USB aparece como Win32_Battery num desktop. Chassi de desktop vence.
        notebook = ((@($enc | Where-Object { $laptopTypes -contains [int]$_ }).Count -gt 0) -or ($bat.Count -gt 0 -and @($enc | Where-Object { @(3, 4, 5, 6, 7, 13, 15, 16, 17, 23, 24, 35, 36) -contains [int]$_ }).Count -eq 0))
        bateria = if ($bat.Count) { [ordered]@{ presente = $true; na_tomada = (@($bat | Where-Object { $_.BatteryStatus -eq 1 }).Count -eq 0); carga_pct = $bat[0].EstimatedChargeRemaining } } else { [ordered]@{ presente = $false } } }
}
$inv.placa = Section 'placa' {
    $bb = Get-CimInstance Win32_BaseBoard; $b = Get-CimInstance Win32_BIOS
    $d = $b.ReleaseDate
    [ordered]@{ fabricante = $bb.Manufacturer; modelo = $bb.Product; bios = $b.SMBIOSBIOSVersion; bios_data = $d.ToString('yyyy-MM-dd')
        bios_idade_meses = [math]::Round(((Get-Date) - $d).TotalDays / 30.44, 1) }
}
$inv.cpu = Section 'cpu' {
    $c = Get-CimInstance Win32_Processor | Select-Object -First 1
    $n = $c.Name.Trim()
    [ordered]@{ nome = $n; fabricante = (Get-Vendor $c.Manufacturer); nucleos = $c.NumberOfCores; threads = $c.NumberOfLogicalProcessors; clock_base_mhz = $c.MaxClockSpeed
        x3d = ($n -match 'X3D'); x3d_dois_ccds = ($n -match '(7900X3D|7950X3D|9900X3D|9950X3D)\b' -and $n -notmatch 'X3D2')
        temperatura = (Get-NotVerified 'sem sensor nativo confiável; usar HWiNFO com o jogo fechado') }
}
$inv.boost = Section 'boost' {
    if ($NoBoostProbe) { return (Get-NotVerified 'teste pulado (-NoBoostProbe)') }
    if ($gameOrAc) { return (Get-NotVerified 'teste pulado: jogo ou anti-cheat aberto') }
    if ($inv.equipamento -is [System.Collections.IDictionary] -and $inv.equipamento.Contains('bateria') -and $inv.equipamento.bateria.Contains('na_tomada') -and -not $inv.equipamento.bateria.na_tomada) { return (Get-NotVerified 'teste pulado: notebook na bateria (o Windows limita o boost)') }
    # 3 s de carga em 2 threads (runspaces próprios) e leitura do desempenho relativo ao clock base (WMI, independe do idioma).
    $rs = @(); $ps = @()
    $deadline = [DateTime]::UtcNow.AddSeconds(3.5).Ticks
    for ($i = 0; $i -lt 2; $i++) { $p = [powershell]::Create(); [void]$p.AddScript("`$e=$deadline; `$x=0; while ([DateTime]::UtcNow.Ticks -lt `$e) { `$x++ }"); $ps += $p; $rs += $p.BeginInvoke() }
    $samples = @()
    try {
        Start-Sleep -Milliseconds 800
        for ($k = 0; $k -lt 3; $k++) { $samples += [double](Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'").PercentProcessorPerformance; Start-Sleep -Milliseconds 700 }
    } finally { for ($i = 0; $i -lt $ps.Count; $i++) { try { [void]$ps[$i].EndInvoke($rs[$i]) } catch { }; $ps[$i].Dispose() } }
    $mx = ($samples | Measure-Object -Maximum).Maximum
    [ordered]@{ desempenho_max_pct_do_base = $mx; amostras = $samples; boost_ativo_provavel = ($mx -gt 102)
        nota = '100% = clock base. Acima de ~102% sob carga = o processador está usando o boost.' }
}
$inv.memoria = Section 'memoria' {
    $m = @(Get-CimInstance Win32_PhysicalMemory)
    $types = @{ 20 = 'DDR'; 21 = 'DDR2'; 24 = 'DDR3'; 26 = 'DDR4'; 34 = 'DDR5'; 35 = 'LPDDR5' }
    # Canal = controlador + canal. Intel 12ª+ rotula "Controller0-ChannelA" e "Controller1-ChannelA" (2 canais com a mesma letra).
    # Sem rótulo reconhecível => $null (não verificado), nunca "1 canal".
    $banks = @($m | ForEach-Object {
        $s = "$($_.BankLabel) $($_.DeviceLocator)"
        $ctrl = if ($s -match '(?i)Controller\s*(\d+)') { "C$($Matches[1])" } elseif ($s -match '(?i)\bP(\d+)\b') { "P$($Matches[1])" } else { '' }
        if ($s -match '(?i)CHANNEL\s*([A-H])') { "$ctrl-$($Matches[1].ToUpper())" } elseif ($_.DeviceLocator -match '(?i)DIMM[_ ]?([A-H])\d') { "$ctrl-$($Matches[1].ToUpper())" }
    } | Select-Object -Unique)
    [ordered]@{
        total_gb = [math]::Round(((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB), 1)
        quantidade_modulos = $m.Count
        canais_identificados = if (@($banks).Count -gt 0) { @($banks).Count } else { $null }
        canais_rotulos = @($banks)
        tipo = if ($m.Count -and $types.ContainsKey([int]$m[0].SMBIOSMemoryType)) { $types[[int]$m[0].SMBIOSMemoryType] } else { 'desconhecido' }
        modulos = @($m | ForEach-Object { [ordered]@{ slot = "$($_.BankLabel) $($_.DeviceLocator)".Trim(); fabricante = $_.Manufacturer; modelo = "$($_.PartNumber)".Trim(); gb = $_.Capacity / 1GB; jedec_mts = $_.Speed; configurado_mts = $_.ConfiguredClockSpeed } })
    }
}
$inv.gpus = Section 'gpus' {
    $vcs = @(Get-CimInstance Win32_VideoController)
    @($vcs | ForEach-Object {
        $kind = Get-GpuKind $_.Name
        [ordered]@{ nome = $_.Name; fabricante = (Get-Vendor $_.Name); tipo = $kind; driver = $_.DriverVersion
            driver_data = if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } else { $null }
            ligada_a_monitor = [bool]$_.CurrentRefreshRate
            resolucao = if ($_.CurrentHorizontalResolution) { "$($_.CurrentHorizontalResolution)x$($_.CurrentVerticalResolution)" } else { $null }
            hz_atual = $_.CurrentRefreshRate; hz_max = $_.MaxRefreshRate }
    })
}
$inv.nvidia = Section 'nvidia' {
    $smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
    if (-not $smi) { return [ordered]@{ presente = $false } }
    $f = 'name,driver_version,pcie.link.gen.current,pcie.link.gen.max,pcie.link.width.current,pcie.link.width.max,temperature.gpu,power.limit,power.default_limit,clocks.max.gr,memory.total,clocks_event_reasons.active'
    $vals = ((& nvidia-smi "--query-gpu=$f" --format=csv,noheader,nounits) | Select-Object -First 1) -split ',\s*'
    $o = [ordered]@{ presente = $true }; $names = $f -split ','
    for ($i = 0; $i -lt $names.Count; $i++) { $o[$names[$i]] = if ($i -lt $vals.Count) { $vals[$i] } else { $null } }
    $bar = (& nvidia-smi -q -d MEMORY) | Select-String -Pattern 'BAR1 Memory Usage' -Context 0, 1 | Select-Object -First 1
    $o.bar1_total_mib = if ($bar -and ($bar.Context.PostContext[0] -match '(\d+)\s*MiB')) { [int]$Matches[1] } else { $null }
    $o.nota_bar1 = 'BAR1 bem maior que 256 MiB = Resizable BAR ligado'
    $o
}
$inv.nvidia_app = Section 'nvidia_app' {
    if ($NoNvidiaApp) { return (Get-NotVerified 'consulta pulada (-NoNvidiaApp)') }
    # Servidor local do NVIDIA App: SÓ com jogo e anti-cheat fechados (P-009; revisão independente C2).
    if ($gameOrAc) { return (Get-NotVerified 'consulta pulada: jogo ou anti-cheat aberto') }
    $sj = Join-Path $env:LOCALAPPDATA 'NVIDIA Corporation\NvAppMcpServer\server.json'
    $u = 'http://127.0.0.1:13508/mcp'   # porta padrão documentada pela NVIDIA; server.json (quando existe) tem a porta real
    if (Test-Path -LiteralPath $sj) { $cfg = Get-Content -LiteralPath $sj -Raw | ConvertFrom-Json; if ($cfg.PSObject.Properties['http'] -and $cfg.http) { $u = [string]$cfg.http } }
    elseif (-not (Get-Process -Name 'NVIDIA app', 'NVIDIA Overlay', 'NvAppMcpServer' -ErrorAction SilentlyContinue)) { return [ordered]@{ servidor_agentes = 'indisponível (NVIDIA App fechado, ausente ou opção "Allow Agents" desligada)' } }
    if ($u -notmatch '^http://(127\.0\.0\.1|localhost)(:\d+)?/') { throw "endereço inesperado no server.json ($u) — não consultado" }
    $h = @{ Accept = 'application/json, text/event-stream' }
    $r = Invoke-WebRequest -UseBasicParsing -Uri $u -Method Post -ContentType 'application/json' -Headers $h -TimeoutSec 4 -Body '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"fps-agent","version":"2"}}}'
    if ($r.Headers['Mcp-Session-Id']) { $h['Mcp-Session-Id'] = $r.Headers['Mcp-Session-Id'] }
    $null = Invoke-WebRequest -UseBasicParsing -Uri $u -Method Post -ContentType 'application/json' -Headers $h -TimeoutSec 4 -Body '{"jsonrpc":"2.0","method":"notifications/initialized"}'
    # Somente leitura: status do driver. Nenhuma ferramenta de overlay/captura/otimização é chamada.
    $t = Invoke-WebRequest -UseBasicParsing -Uri $u -Method Post -ContentType 'application/json' -Headers $h -TimeoutSec 15 -Body '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"nvapp_client_get_driver_status","arguments":{}}}'
    $j = $t.Content | ConvertFrom-Json
    $sc = $j.result.structuredContent
    [ordered]@{ servidor_agentes = 'disponível'; driver_instalado = $sc.installedDriver.version; canal = $sc.installedDriver.channel
        drivers_recomendados = @($sc.recommendedDrivers | ForEach-Object { if ($_.PSObject.Properties['version']) { $_.version } else { "$_" } })
        atualizacao_disponivel = (@($sc.recommendedDrivers).Count -gt 0) }
}
$inv.monitores = Section 'monitores' {
    $ids = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -ErrorAction Stop)
    $con = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorConnectionParams -ErrorAction SilentlyContinue)
    $tech = @{ 0 = 'VGA'; 4 = 'DVI'; 5 = 'HDMI'; 10 = 'DisplayPort'; 11 = 'DisplayPort interno'; 15 = 'USB-C/DisplayPort'; -2147483648 = 'tela interna' }
    @(for ($i = 0; $i -lt $ids.Count; $i++) {
        $n = (($ids[$i].UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ }) -join '')
        $t = if ($i -lt $con.Count) { $con[$i].VideoOutputTechnology } else { $null }
        [ordered]@{ nome = $n; conexao = if ($null -ne $t -and $tech.ContainsKey([int]$t)) { $tech[[int]$t] } else { "$t" } } })
}
$inv.energia = Section 'energia' {
    $a = (powercfg /getactivescheme) -join ' '
    $guid = if ($a -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') { $Matches[1].ToLowerInvariant() } else { $null }
    $known = @{ '381b4222-f694-41f0-9685-ff5bb260df2e' = 'Equilibrado'; '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' = 'Alto desempenho'; 'e9a42b02-d5df-448d-aa00-03f14749eb61' = 'Desempenho máximo (Ultimate)'; 'a1841308-3541-4fab-bc81-f71556f20b4a' = 'Economia de energia' }
    $tipo = if ($guid -and $known.ContainsKey($guid)) { $known[$guid] } elseif ($a -match 'Ultimate|Desempenho M') { 'Desempenho máximo (Ultimate)' } elseif ($a -match 'High performance|Alto desempenho') { 'Alto desempenho' } elseif ($a -match 'Balanced|Equilibrado') { 'Equilibrado' } else { 'personalizado/fabricante' }
    [ordered]@{ plano_guid = $guid; plano_tipo = $tipo; plano_texto = $a.Trim()
        planos = @((powercfg /list) | Where-Object { $_ -match 'GUID' } | ForEach-Object { $_.Trim() }) }
}
$inv.windows_jogos = Section 'windows_jogos' {
    [ordered]@{
        game_mode = RegVal 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled'
        game_dvr_gravacao = RegVal 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled'
        captura_segundo_plano = RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'HistoricalCaptureEnabled'
        app_capture = RegVal 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled'
        hags = RegVal 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
        nota = 'null = valor ausente (padrão do Windows). HAGS: 2 = ligado, 1 = desligado.'
    }
}
$inv.seguranca = Section 'seguranca' {
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard
    $s = [ordered]@{ vbs_status = [int]$dg.VirtualizationBasedSecurityStatus; hvci_rodando = (@($dg.SecurityServicesRunning) -contains 2)
        secure_boot = RegVal 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' 'UEFISecureBootEnabled' }
    $s.tpm = Section 'tpm' { if (-not $elevated) { throw 'requer administrador' }; $t = Get-Tpm; [ordered]@{ presente = $t.TpmPresent; pronto = $t.TpmReady } }
    $s.bitlocker_c = Section 'bl' { if (-not $elevated) { throw 'requer administrador' }; $v = Get-BitLockerVolume -MountPoint 'C:'; [ordered]@{ protecao = "$($v.ProtectionStatus)"; status = "$($v.VolumeStatus)" } }
    $s.nota = 'Manter Secure Boot, TPM e Integridade de Memória (HVCI): exigidos pela ranqueada do Siege (Legend Division).'
    $s
}
$inv.armazenamento = Section 'armazenamento' {
    $disks = @(Get-PhysicalDisk)
    $vols = @(Get-Volume | Where-Object DriveLetter)
    $drive2disk = @{}
    # Unidade → disco físico pela associação WMI (funciona sem admin; Get-Partition sem admin omite discos que não são o do sistema).
    foreach ($ld in @(Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue)) {
        $part = @(Get-CimAssociatedInstance -InputObject $ld -ResultClassName Win32_DiskPartition -ErrorAction SilentlyContinue) | Select-Object -First 1
        if ($part) { $drive2disk[$ld.DeviceID.TrimEnd(':')] = "$($part.DiskIndex)" }
    }
    [ordered]@{
        discos = @($disks | ForEach-Object { [ordered]@{ id = "$($_.DeviceId)"; nome = $_.FriendlyName; tipo = "$($_.MediaType)"; bus = "$($_.BusType)"; gb = [math]::Round($_.Size / 1GB); saude = "$($_.HealthStatus)" } })
        volumes = @($vols | ForEach-Object { [ordered]@{ letra = "$($_.DriveLetter)"; disco = $drive2disk["$($_.DriveLetter)"]; gb = [math]::Round($_.Size / 1GB); livre_gb = [math]::Round($_.SizeRemaining / 1GB) } })
    }
}
$inv.drivers_plataforma = Section 'drivers_plataforma' {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $chip = @(Get-ItemProperty $paths -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -match '^AMD Chipset Software' }) | Select-Object -First 1
    $vc = Get-CimInstance Win32_Service -Filter "Name='amd3dvcacheSvc'" -ErrorAction SilentlyContinue
    [ordered]@{ amd_chipset = if ($chip) { $chip.DisplayVersion } else { $null }; amd_3dvcache_servico = if ($vc) { [ordered]@{ estado = $vc.State; inicio = $vc.StartMode } } else { $null } }
}
$inv.inicializacao = Section 'inicializacao' {
    $sa = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
    $src = @(
        @{ Scope = 'HKCU'; Run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKCU:\$sa\Run" },   # policy-allow:run-read
        @{ Scope = 'HKLM'; Run = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKLM:\$sa\Run" },   # policy-allow:run-read
        @{ Scope = 'HKLM32'; Run = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'; Appr = "HKLM:\$sa\Run32" })   # policy-allow:run-read
    $items = New-Object System.Collections.ArrayList
    foreach ($s in $src) {
        $p = Get-ItemProperty -LiteralPath $s.Run -ErrorAction SilentlyContinue; if (-not $p) { continue }
        foreach ($prop in $p.PSObject.Properties) {
            if ($prop.Name -like 'PS*') { continue }
            $a = RegVal $s.Appr $prop.Name
            $on = if ($null -eq $a) { $true } else { (([byte[]]$a)[0] -band 1) -eq 0 }
            [void]$items.Add([ordered]@{ nome = $prop.Name; escopo = $s.Scope; ativo = $on })
        }
    }
    foreach ($f in @(@{ Scope = 'UserFolder'; Dir = [Environment]::GetFolderPath('Startup'); Appr = "HKCU:\$sa\StartupFolder" }, @{ Scope = 'CommonFolder'; Dir = [Environment]::GetFolderPath('CommonStartup'); Appr = "HKLM:\$sa\StartupFolder" })) {
        foreach ($lnk in @(Get-ChildItem -LiteralPath $f.Dir -File -ErrorAction SilentlyContinue | Where-Object Name -ne 'desktop.ini')) {
            $a = RegVal $f.Appr $lnk.Name; $on = if ($null -eq $a) { $true } else { (([byte[]]$a)[0] -band 1) -eq 0 }
            [void]$items.Add([ordered]@{ nome = $lnk.Name; escopo = $f.Scope; ativo = $on })
        }
    }
    @($items)
}
$inv.servicos_terceiros = Section 'servicos' {
    @(Get-CimInstance Win32_Service | Where-Object { $_.PathName -and $_.PathName -notmatch '\\Windows\\' -and ($_.State -eq 'Running' -or $_.StartMode -eq 'Auto') } |
        Sort-Object Name | ForEach-Object { [ordered]@{ nome = $_.Name; exibicao = $_.DisplayName; estado = $_.State; inicio = $_.StartMode } })
}
$inv.processos = Section 'processos' {
    $all = @(Get-Process)
    [ordered]@{
        quantidade = $all.Count
        nomes = @($all | ForEach-Object { $_.ProcessName } | Sort-Object -Unique)
        top_memoria = @($all | Group-Object ProcessName | ForEach-Object { [ordered]@{ nome = $_.Name; instancias = $_.Count; mb = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB) } } | Sort-Object { $_.mb } -Descending | Select-Object -First 20)
    }
}
$inv.software = Section 'software' {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $rx = 'NVIDIA (App|Driver|FrameView)|AMD Software|Intel.*Graphics|Arc Control|Ubisoft|Steam|Rainbow|Siege|Anti-Cheat|PresentMon|HWiNFO|Afterburner|RivaTuner|CapFrameX|ARMOURY|Aura|Razer|Logitech G|Corsair|iCUE|SteelSeries|NZXT|Lian Li|MSI Center|Dragon Center|Gigabyte Control|Overwolf|Wallpaper|Discord|Vanguard|Riot|FACEIT|Gamers Club|FxSound|AnyDesk|McAfee|Norton|Avast|AVG|Medal|OBS'   # policy-allow:overlay-detect (só DETECTA software instalado)
    @(Get-ItemProperty $paths -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -match $rx } |
        ForEach-Object { [ordered]@{ nome = $_.DisplayName; versao = if ($_.PSObject.Properties['DisplayVersion']) { $_.DisplayVersion } else { $null } } } |
        Sort-Object { $_.nome } -Unique)
}
$inv.jogo = Section 'jogo' {
    $j = [ordered]@{ id = $gp.id; nome = $gp.name; aberto = $gameRunning }
    $inst = @(Find-FpsGameInstalls $gp)
    $j.instalacoes = @($inst | ForEach-Object {
        $i = Get-Item -LiteralPath $_.exe
        [ordered]@{ loja = $_.loja; caminho = $_.caminho; unidade = $_.caminho.Substring(0, 1); exe_versao = $i.VersionInfo.FileVersion; exe_modificado = $i.LastWriteTime.ToString('yyyy-MM-dd') } })
    # Todos os executáveis que podem rodar o jogo (o Siege também usa cópias em "multiexe"): preferência de GPU precisa cobrir todos.
    $exeCands = @($inst | ForEach-Object { $_.exe; Join-Path $_.caminho "multiexe\$($gp.capture_process)" }) + @(Join-Path $env:LOCALAPPDATA "ubisoft\r6s\multiexe\$($gp.capture_process)")
    $j.executaveis = @($exeCands | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique)
    $sf = Get-FpsSettingsFile $gp
    if ($sf) {
        $ini = Read-FpsIni $sf.FullName
        $pick = [ordered]@{}
        foreach ($sec in 'DISPLAY', 'DISPLAY_SETTINGS', 'CUSTOM_QUALITY', 'INPUT') { if ($ini.Contains($sec)) { foreach ($k in $ini[$sec].Keys) { if ($k -notmatch '^GPU') { $pick["$sec.$k"] = $ini[$sec][$k] } } } }
        $j.configuracoes = [ordered]@{ arquivo = $sf.FullName; modificado = $sf.LastWriteTime.ToString('o'); sha256 = (Get-FileHash -LiteralPath $sf.FullName -Algorithm SHA256).Hash; valores = $pick }
    } else { $j.configuracoes = Get-NotVerified 'GameSettings.ini não encontrado (o jogo já foi aberto alguma vez nesta conta do Windows?)' }
    $bd = Get-FpsBenchmarkDir $gp
    $last = if ($bd -and (Test-Path -LiteralPath $bd)) { Get-ChildItem -LiteralPath $bd -Filter $gp.benchmark.results_glob -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1 } else { $null }
    $j.benchmark_jogo = [ordered]@{ pasta = $bd; ultimo = if ($last) { $last.Name } else { $null } }
    $gprefs = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' -ErrorAction SilentlyContinue
    $j.preferencia_gpu = @(if ($gprefs) { $gprefs.PSObject.Properties | Where-Object { $_.Name -match '\\RainbowSix\.exe$' } | ForEach-Object { [ordered]@{ exe = $_.Name; valor = "$($_.Value)" } } })
    $svcs = @($gp.anticheat.blocking_services)
    $j.anticheat_servicos = @(Get-CimInstance Win32_Service | Where-Object { $svcs -contains $_.Name } | ForEach-Object { [ordered]@{ nome = $_.Name; estado = $_.State; inicio = $_.StartMode } })
    $j
}
$inv.ferramentas = Section 'ferramentas' {
    $py = Get-FpsPython; $etw = Test-FpsEtwAccess
    [ordered]@{ presentmon_ok = [bool](Get-FpsPresentMonPath); python = if ($py) { $py.Version } else { $null }; permissao_medicao = $etw.Ok; pasta_dados = (Get-FpsDataDir) }
}
$inv.meta.duracao_s = [math]::Round($sw.Elapsed.TotalSeconds, 1)

# ---------- saída
$dir = if ($OutDir) { $OutDir } else { Get-FpsDataDir 'snapshots' }
$ts = Get-FpsTimestamp
$json = Join-Path $dir "inventory-$ts.json"; Write-FpsJson $inv $json

function V($x) { if ($x -is [System.Collections.IDictionary] -and $x.Contains('status') -and $x.status -eq 'nao_verificado') { return "⚠ não verificado ($($x.motivo))" } ; return "$x" }
$md = New-Object System.Collections.ArrayList
[void]$md.Add("# Inventário — $($inv.meta.gerado)"); [void]$md.Add(""); [void]$md.Add("Elevado: $elevated · Jogo aberto: $gameRunning · Duração: $($inv.meta.duracao_s) s"); [void]$md.Add("")
[void]$md.Add("| Área | Estado |"); [void]$md.Add("|---|---|")
if ($inv.os.Contains('nome')) { [void]$md.Add("| Windows | $($inv.os.nome) $($inv.os.versao) build $($inv.os.build).$($inv.os.ubr) ($($inv.os.idioma)) |") }
if ($inv.equipamento.Contains('notebook')) { [void]$md.Add("| Equipamento | $(if ($inv.equipamento.notebook) { 'Notebook' } else { 'Desktop' }) · $($inv.equipamento.fabricante) $($inv.equipamento.modelo) |") }
if ($inv.placa.Contains('modelo')) { [void]$md.Add("| Placa / BIOS | $($inv.placa.fabricante) $($inv.placa.modelo) · BIOS $($inv.placa.bios) ($($inv.placa.bios_data), $($inv.placa.bios_idade_meses) meses) |") }
if ($inv.cpu.Contains('nome')) { [void]$md.Add("| CPU | $($inv.cpu.nome) ($($inv.cpu.nucleos)C/$($inv.cpu.threads)T) · boost: $(if ($inv.boost.Contains('boost_ativo_provavel')) { "$($inv.boost.boost_ativo_provavel) ($($inv.boost.desempenho_max_pct_do_base)% do base)" } else { "não verificado ($($inv.boost.motivo))" }) |") }
if ($inv.memoria.Contains('total_gb')) { [void]$md.Add("| RAM | $($inv.memoria.total_gb) GB $($inv.memoria.tipo) · $($inv.memoria.quantidade_modulos) pente(s) · " + (($inv.memoria.modulos | ForEach-Object { "$($_.configurado_mts) MT/s" }) -join ' + ') + " |") }
if ($inv.gpus -is [array]) { foreach ($g in $inv.gpus) { [void]$md.Add("| GPU | $($g.nome) ($($g.tipo)) · driver $($g.driver) · monitor: $(if ($g.ligada_a_monitor) { "$($g.resolucao) @ $($g.hz_atual) Hz (máx. $($g.hz_max))" } else { 'não' }) |") } }
if ($inv.energia.Contains('plano_tipo')) { [void]$md.Add("| Energia | $($inv.energia.plano_tipo) |") }
if ($inv.seguranca.Contains('vbs_status')) { [void]$md.Add("| Segurança | VBS: $($inv.seguranca.vbs_status) · HVCI: $($inv.seguranca.hvci_rodando) · Secure Boot: $($inv.seguranca.secure_boot) · TPM: $(V $inv.seguranca.tpm) |") }
if ($inv.jogo.Contains('instalacoes')) { [void]$md.Add("| Jogo | " + ((@($inv.jogo.instalacoes) | ForEach-Object { "$($_.loja): $($_.caminho)" }) -join '; ') + " |") }
if ($inv.ferramentas.Contains('python')) { [void]$md.Add("| Ferramentas | PresentMon: $($inv.ferramentas.presentmon_ok) · Python: $($inv.ferramentas.python) · medição: $($inv.ferramentas.permissao_medicao) |") }
$mdPath = Join-Path $dir "inventory-$ts.md"
[IO.File]::WriteAllText($mdPath, ($md -join "`r`n"), (New-Object Text.UTF8Encoding($false)))
Write-Host "Inventário: $json"; Write-Host "Resumo:     $mdPath"; Write-Host "Duração:    $($inv.meta.duracao_s) s"
[pscustomobject]@{ Json = $json; Markdown = $mdPath; Seconds = $inv.meta.duracao_s }
