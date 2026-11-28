# Testes do núcleo de segurança — AC-03..AC-07. Isolados: dados em %TEMP%, registro em HKCU:\Software\FPSAgentTest-*.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'TestKit.ps1')
$root = Resolve-Path (Join-Path $PSScriptRoot '..\plugins\fps-agent')
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("fpsagent-test-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tmp | Out-Null
$env:FPSAGENT_DATA = Join-Path $tmp 'data'
Remove-Item Env:\FPSAGENT_TEST_EXTRA_PROCESSES -ErrorAction SilentlyContinue
Import-Module (Join-Path $root 'tools\safety\FpsSafety.psm1') -Force
$mod = Get-Module FpsSafety
$regTestName = "FPSAgentTest-" + [guid]::NewGuid().ToString('N').Substring(0, 8)
$K = "HKCU:\Software\$regTestName"
New-Item -Path $K | Out-Null
$A = 'teste automatizado'

function New-TestIni([string]$Name, [string]$Content, [switch]$Bom) {
    $p = Join-Path $tmp $Name
    $enc = New-Object Text.UTF8Encoding([bool]$Bom)
    [IO.File]::WriteAllText($p, $Content, $enc); return $p
}
function Hash($p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }
$iniText = "[GENERAL]`r`nVersion=2`r`n`r`n[DISPLAY]`r`n;comentario`r`nFPSLimit=0`r`nNVReflex=1`r`n`r`n[DISPLAY_SETTINGS]`r`nVSync=0`r`n"

$realGuard = Test-FpsGameClosed
if (-not $realGuard.Closed) { Write-Host "Jogo/anti-cheat aberto ($($realGuard.Blockers -join ', ')) — testes de aplicação serão SKIP." -ForegroundColor Yellow }
function Need-Closed { if (-not $realGuard.Closed) { Skip-Test 'jogo/anti-cheat aberto' } }

try {
    Write-Host "== AC-03 Guard"
    Test-Case 'AC-03 libera sem bloqueantes' { Assert-True (Test-FpsGameClosed -ProcessNames @('explorer.exe', 'chrome.exe') -RunningServices @('Spooler')).Closed }
    Test-Case 'AC-03 bloqueia processo do jogo' { $g = Test-FpsGameClosed -ProcessNames @('RainbowSix.exe') -RunningServices @(); Assert-True (-not $g.Closed); Assert-True ($g.Blockers -join ',' -like '*RainbowSix.exe*') }
    Test-Case 'AC-03 bloqueia (case-insensitive)' { Assert-True (-not (Test-FpsGameClosed -ProcessNames @('rainbowsix_be.EXE') -RunningServices @()).Closed) }
    Test-Case 'AC-03 bloqueia serviço BattlEye' { Assert-True (-not (Test-FpsGameClosed -ProcessNames @() -RunningServices @('BEService')).Closed) }
    Test-Case 'AC-03 bloqueia serviço Ubisoft Anti-Cheat' { Assert-True (-not (Test-FpsGameClosed -ProcessNames @() -RunningServices @('sen_service')).Closed) }
    Test-Case 'AC-03 Ubisoft Connect só avisa' { $g = Test-FpsGameClosed -ProcessNames @('upc.exe') -RunningServices @(); Assert-True $g.Closed; Assert-True ($g.Warnings.Count -eq 1) }
    Test-Case 'AC-03 falha fechado em erro' {
        $g = & $mod { function Get-FpsAllGameProfiles { throw 'perfis ilegíveis' }; Test-FpsGameClosed -ProcessNames @() -RunningServices @() }
        Assert-True (-not $g.Closed); Assert-True ($g.Error -like '*falhou fechado*')
    }
    Test-Case 'AC-03 Invoke-FpsChange bloqueado não toca nada' {
        Need-Closed
        $env:FPSAGENT_TEST_EXTRA_PROCESSES = 'RainbowSix.exe'
        try { Assert-Throws { Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Blk'; Kind = 'DWord'; Value = 1 } -ChangeSet t -Approval $A -Description d } '*BLOQUEADO*' }
        finally { Remove-Item Env:\FPSAGENT_TEST_EXTRA_PROCESSES }
        Assert-True ($null -eq (Get-ItemProperty $K -Name Blk -ErrorAction SilentlyContinue)) 'valor foi criado'
        Assert-Equal 0 (@(Read-FpsLedger | Where-Object { $_.spec.Name -eq 'Blk' }).Count)
    }
    Test-Case 'AC-03 Restore bloqueado' {
        $env:FPSAGENT_TEST_EXTRA_PROCESSES = 'BEService.exe'
        try { Assert-Throws { Restore-FpsChange -Id 'qualquer' } '*BLOQUEADO*' } finally { Remove-Item Env:\FPSAGENT_TEST_EXTRA_PROCESSES }
    }

    Write-Host "== AC-04 Aprovação, ledger e backup"
    Test-Case 'AC-04 sem aprovação não executa' {
        Assert-Throws { Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'NoAp'; Kind = 'DWord'; Value = 1 } -ChangeSet t -Approval '  ' -Description d } '*provação*'
        Assert-True ($null -eq (Get-ItemProperty $K -Name NoAp -ErrorAction SilentlyContinue))
    }
    Test-Case 'AC-04 ledger: prepare (com before) antes de apply' {
        Need-Closed
        Set-ItemProperty $K -Name Led -Value 5 -Type DWord
        $r = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Led'; Kind = 'DWord'; Value = 9 } -ChangeSet led -Approval $A -Description d
        $lines = @(Read-FpsLedger | Where-Object { $_.PSObject.Properties['id'] -and $_.id -eq $r.Id })
        Assert-Equal 'prepare' $lines[0].event; Assert-Equal 'apply' $lines[1].event
        Assert-Equal 5 $lines[0].before.Data; Assert-Equal $A $lines[0].approval
    }
    Test-Case 'AC-04 falha de backup impede aplicação (ini)' {
        Need-Closed
        $ini = New-TestIni 'bk.ini' $iniText; $h0 = Hash $ini
        $bad = Join-Path $tmp 'baddata'; New-Item -ItemType Directory $bad | Out-Null; Set-Content (Join-Path $bad 'backups') 'arquivo, não pasta'
        $saved = $env:FPSAGENT_DATA; $env:FPSAGENT_DATA = $bad
        try { Assert-Throws { Invoke-FpsChange -Type ini -Spec @{ File = $ini; Section = 'DISPLAY'; Key = 'NVReflex'; Value = '2' } -ChangeSet t -Approval $A -Description d } }
        finally { $env:FPSAGENT_DATA = $saved }
        Assert-Equal $h0 (Hash $ini) 'ini mudou apesar da falha de backup'
    }
    Test-Case 'AC-04 HKLM sem elevação é recusado' {
        Need-Closed
        if (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) { Skip-Test 'sessão elevada' }
        Assert-Throws { Invoke-FpsChange -Type registry -Spec @{ Path = 'HKLM:\SOFTWARE\FPSAgentTest'; Name = 'x'; Kind = 'DWord'; Value = 1 } -ChangeSet t -Approval $A -Description d } '*administrador*'
    }

    Write-Host "== AC-05 Aplicar -> restaurar -> verificar"
    $regCases = @(
        @{ N = 'DWord existente'; Setup = { Set-ItemProperty $K -Name V1 -Value 5 -Type DWord }; Spec = @{ Path = $K; Name = 'V1'; Kind = 'DWord'; Value = 7 } },
        @{ N = 'DWord alto (uint32)'; Setup = { Set-ItemProperty $K -Name V1b -Value ([int32]-1) -Type DWord }; Spec = @{ Path = $K; Name = 'V1b'; Kind = 'DWord'; Value = 0 } },
        @{ N = 'valor inexistente'; Setup = {}; Spec = @{ Path = $K; Name = 'V2'; Kind = 'String'; Value = 'novo' } },
        @{ N = 'binário existente'; Setup = { Set-ItemProperty $K -Name V3 -Value ([byte[]](2, 0, 0, 0, 9, 9)) -Type Binary }; Spec = @{ Path = $K; Name = 'V3'; Kind = 'Binary'; Value = [byte[]](3, 0, 0, 0, 1, 2, 3) } },
        @{ N = 'ExpandString não expandido'; Setup = { Set-ItemProperty $K -Name V4 -Value '%USERPROFILE%\x' -Type ExpandString }; Spec = @{ Path = $K; Name = 'V4'; Kind = 'String'; Value = 'plano' } },
        @{ N = 'MultiString'; Setup = { Set-ItemProperty $K -Name V5 -Value ([string[]]('a', 'b')) -Type MultiString }; Spec = @{ Path = $K; Name = 'V5'; Kind = 'MultiString'; Value = [string[]]('c') } },
        @{ N = 'chave nova (cadeia)'; Setup = {}; Spec = @{ Path = "$K\Nova\Funda"; Name = 'V6'; Kind = 'DWord'; Value = 1 } },
        @{ N = 'excluir valor existente'; Setup = { Set-ItemProperty $K -Name V7 -Value 'x' }; Spec = @{ Path = $K; Name = 'V7'; Delete = $true } }
    )
    foreach ($c in $regCases) {
        Test-Case "AC-05 registro: $($c.N)" {
            Need-Closed
            & $c.Setup
            $before = & $mod { param($s) Read-FpsRegistryState $s } $c.Spec
            $r = Invoke-FpsChange -Type registry -Spec $c.Spec -ChangeSet "reg-$($c.N)" -Approval $A -Description d
            Assert-Equal 'applied' $r.Status ($r.Diffs -join ';')
            $x = Restore-FpsChange -Id $r.Id
            Assert-Equal 'restored' $x.Status ($x.Diffs -join ';')
            $after = & $mod { param($s) Read-FpsRegistryState $s } $c.Spec
            Assert-Equal 0 (@(Compare-FpsState $after $before).Count) 'estado final difere do original'
            Assert-Equal 0 (@(Compare-FpsState $before $after).Count)
        }
    }
    Test-Case 'AC-05 chave nova removida e raiz preservada' { Need-Closed; Assert-True (-not (Test-Path "$K\Nova")); Assert-True (Test-Path $K) }
    Test-Case 'AC-05 ExpandString preserva %VAR% literal' { Need-Closed; $k = (Get-Item $K); Assert-Equal '%USERPROFILE%\x' $k.GetValue('V4', $null, 'DoNotExpandEnvironmentNames'); Assert-Equal 'ExpandString' $k.GetValueKind('V4') }

    $iniCases = @(
        @{ N = 'chave existente CRLF'; Text = $iniText; Bom = $false; Spec = @{ Section = 'DISPLAY'; Key = 'NVReflex'; Value = '2' } },
        @{ N = 'chave nova em seção existente'; Text = $iniText; Bom = $false; Spec = @{ Section = 'DISPLAY'; Key = 'Nova'; Value = '1' } },
        @{ N = 'seção nova'; Text = $iniText; Bom = $false; Spec = @{ Section = 'NOVA'; Key = 'K'; Value = 'v' } },
        @{ N = 'BOM + LF'; Text = ($iniText -replace "`r`n", "`n"); Bom = $true; Spec = @{ Section = 'DISPLAY_SETTINGS'; Key = 'VSync'; Value = '1' } },
        @{ N = 'sem newline final'; Text = $iniText.TrimEnd(); Bom = $false; Spec = @{ Section = 'DISPLAY_SETTINGS'; Key = 'VSync'; Value = '1' } }
    )
    $i = 0
    foreach ($c in $iniCases) {
        $i++
        Test-Case "AC-05 ini: $($c.N) (hash idêntico após restaurar)" {
            Need-Closed
            $f = New-TestIni "c$i.ini" $c.Text -Bom:$c.Bom; $h0 = Hash $f
            $spec = @{ File = $f } + $c.Spec
            $r = Invoke-FpsChange -Type ini -Spec $spec -ChangeSet "ini$i" -Approval $A -Description d
            Assert-Equal 'applied' $r.Status ($r.Diffs -join ';')
            Assert-True ((Hash $f) -ne $h0) 'arquivo não mudou'
            $ini = Get-Content $f -Raw; Assert-True ($ini -match ([regex]::Escape("$($c.Spec.Key)=$($c.Spec.Value)")))
            $x = Restore-FpsChange -Id $r.Id
            Assert-Equal 'restored' $x.Status ($x.Diffs -join ';')
            Assert-Equal $h0 (Hash $f) 'bytes do arquivo diferem do original'
            $rec = @(Read-FpsLedger | Where-Object { $_.event -eq 'prepare' -and $_.id -eq $r.Id })[0]
            Assert-True (Test-Path $rec.backup.path) 'backup ausente'; Assert-Equal $h0 $rec.backup.sha256
        }
    }
    Test-Case 'AC-05 ini somente leitura é recusado' {
        Need-Closed
        $f = New-TestIni 'ro.ini' $iniText; $h0 = Hash $f; Set-ItemProperty $f -Name IsReadOnly -Value $true
        try { Assert-Throws { Invoke-FpsChange -Type ini -Spec @{ File = $f; Section = 'DISPLAY'; Key = 'NVReflex'; Value = '2' } -ChangeSet t -Approval $A -Description d } '*somente leitura*' }
        finally { Set-ItemProperty $f -Name IsReadOnly -Value $false }
        Assert-Equal $h0 (Hash $f)
    }

    Write-Host "== AC-06 Conjuntos"
    Test-Case 'AC-06 conjunto restaura em ordem inversa' {
        Need-Closed
        Set-ItemProperty $K -Name Seq -Value 5 -Type DWord
        foreach ($v in 6, 7, 8) { $null = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Seq'; Kind = 'DWord'; Value = $v } -ChangeSet seq -Approval $A -Description d }
        Assert-Equal 8 (Get-ItemProperty $K).Seq
        $null = Restore-FpsChangeSet -ChangeSet seq
        Assert-Equal 5 (Get-ItemProperty $K).Seq 'ordem errada deixaria 7'
        Assert-Equal 0 (@(Get-FpsChange -ChangeSet seq | Where-Object { $_.Status -ne 'restored' }).Count)
    }
    Test-Case 'AC-06 restaurar duas vezes é no-op informado' {
        Need-Closed
        $r = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Twice'; Kind = 'DWord'; Value = 1 } -ChangeSet tw -Approval $A -Description d
        Assert-Equal 'restored' (Restore-FpsChange -Id $r.Id).Status
        Assert-Equal 'already_restored' (Restore-FpsChange -Id $r.Id).Status
    }
    Test-Case 'AC-06 id inexistente lança erro' { Need-Closed; Assert-Throws { Restore-FpsChange -Id 'nao-existe' } '*não encontrada*' }

    Write-Host "== Regressões da revisão independente"
    Test-Case 'REV-02 serviços de anti-cheat/segurança negados (sem override)' {
        Need-Closed
        foreach ($n in 'BEService', 'sen_service', 'EasyAntiCheat_EOS', 'WinDefend', 'vgk', 'BEService_x64') {
            Assert-Throws { Invoke-FpsChange -Type service -Spec @{ Name = $n; StartMode = 'Disabled' } -ChangeSet t -Approval $A -Description d } '*NEGADO*'
        }
    }
    Test-Case 'REV-02 chaves de segurança negadas (VBS, alias ControlSet001, serviço AC, Defender)' {
        Need-Closed
        $paths = @('HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard', 'HKLM:\SYSTEM\ControlSet001\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity',
                   'HKLM:\SYSTEM\CurrentControlSet\Services\BEService', 'HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows Defender', 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa')
        foreach ($p in $paths) { Assert-Throws { Invoke-FpsChange -Type registry -Spec @{ Path = $p; Name = 'Enabled'; Kind = 'DWord'; Value = 0 } -ChangeSet t -Approval $A -Description d } '*NEGADO*' }
    }
    Test-Case 'REV-C1 caminho malformado e chave fora da lista de permissão são negados (roda com o jogo aberto)' {
        # Chama a checagem direto (sem Guard), para valer mesmo com o jogo aberto. Barra dupla escapava da lista de bloqueio.
        $bs = [string][char]92
        $denied = @("HKLM:${bs}SYSTEM${bs}${bs}CurrentControlSet${bs}Control${bs}DeviceGuard", "HKLM:${bs}SYSTEM${bs}CurrentControlSet${bs}Services${bs}${bs}WinDefend",
            'HKCU:\Software/Microsoft\GameBar', 'HKCU:\Software\Microsoft\GameBar ', 'HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy',
            'HKLM:\SOFTWARE\Policies\Microsoft\FVE', 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management', 'HKCU:\Software\Microsoft\GameBarX', 'HKCU:\Environment')
        $allowedK = @('HKCU:\Software\Microsoft\GameBar', 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR',
            'HKCU:\System\GameConfigStore', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run', "HKCU:\Software\$regTestName")
        $mod = Get-Module FpsSafety
        foreach ($p in $denied) { $ok = & $mod { param($x) try { Assert-FpsTargetAllowed 'registry' @{ Path = $x; Name = 'v' }; $true } catch { $false } } $p; Assert-True (-not $ok) "permitiu: [$p]" }
        foreach ($p in $allowedK) { $ok = & $mod { param($x) try { Assert-FpsTargetAllowed 'registry' @{ Path = $x; Name = 'v' }; $true } catch { $false } } $p; Assert-True $ok "negou indevidamente: [$p]" }
    }
    Test-Case 'REV-02 grupo local diferente de Performance Log Users negado' {
        Need-Closed
        Assert-Throws { Invoke-FpsChange -Type localgroup -Spec @{ GroupSid = 'S-1-5-32-544'; Present = $true } -ChangeSet t -Approval $A -Description d } '*NEGADO*'
    }
    Test-Case 'REV-03 mesmo alvo em outro conjunto é recusado' {
        Need-Closed
        Set-ItemProperty $K -Name Ov -Value 1 -Type DWord
        $a1 = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Ov'; Kind = 'DWord'; Value = 2 } -ChangeSet ovA -Approval $A -Description d
        Assert-Throws { Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Ov'; Kind = 'DWord'; Value = 3 } -ChangeSet ovB -Approval $A -Description d } '*outro conjunto*'
        Assert-Equal 2 (Get-ItemProperty $K).Ov
        Assert-Equal 'restored' (Restore-FpsChange -Id $a1.Id).Status; Assert-Equal 1 (Get-ItemProperty $K).Ov
    }
    Test-Case 'REV-03 restauração individual fora de ordem é recusada' {
        Need-Closed
        Set-ItemProperty $K -Name Oo -Value 1 -Type DWord
        $c1 = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Oo'; Kind = 'DWord'; Value = 2 } -ChangeSet oo -Approval $A -Description d
        $null = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Oo'; Kind = 'DWord'; Value = 3 } -ChangeSet oo -Approval $A -Description d
        Assert-Throws { Restore-FpsChange -Id $c1.Id } '*posterior*'
        Assert-Equal 3 (Get-ItemProperty $K).Oo
        $null = Restore-FpsChangeSet -ChangeSet oo; Assert-Equal 1 (Get-ItemProperty $K).Oo
    }
    Test-Case 'REV-03 drift (alterado depois do apply) exige -Force' {
        Need-Closed
        Set-ItemProperty $K -Name Dr -Value 1 -Type DWord
        $c = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Dr'; Kind = 'DWord'; Value = 2 } -ChangeSet dr -Approval $A -Description d
        Set-ItemProperty $K -Name Dr -Value 5 -Type DWord      # alguém mudou depois
        Assert-Throws { Restore-FpsChange -Id $c.Id } '*difere*'
        Assert-Equal 5 (Get-ItemProperty $K).Dr
        $x = Restore-FpsChange -Id $c.Id -Force
        Assert-Equal 'restored' $x.Status; Assert-Equal 1 (Get-ItemProperty $K).Dr; Assert-True (@($x.Drift).Count -gt 0)
    }
    Test-Case 'REV-04 conjunto restaura estados incertos (rollback_failed e prepared_only)' {
        Need-Closed
        Set-ItemProperty $K -Name Fg1 -Value 7 -Type DWord; Set-ItemProperty $K -Name Fg2 -Value 8 -Type DWord
        & $mod { param($k)
            $b = [ordered]@{ KeyExists = $true; MissingKeyChain = @(); Exists = $true; Kind = 'DWord'; Data = 1 }
            Write-FpsLedger ([ordered]@{ event = 'prepare'; id = 'forge-1'; ts = (Get-Date).ToString('o'); changeSet = 'forge'; type = 'registry'; spec = @{ Path = $k; Name = 'Fg1' }; before = $b; desired = @{ Exists = $true; Kind = 'DWord'; Data = 9 }; approval = 'x'; description = 'forjado'; backup = $null })
            Write-FpsLedger ([ordered]@{ event = 'apply'; id = 'forge-1'; ts = (Get-Date).ToString('o'); changeSet = 'forge'; type = 'registry'; status = 'apply_failed_rollback_failed' })
            Write-FpsLedger ([ordered]@{ event = 'prepare'; id = 'forge-2'; ts = (Get-Date).ToString('o'); changeSet = 'forge'; type = 'registry'; spec = @{ Path = $k; Name = 'Fg2' }; before = $b; desired = @{ Exists = $true; Kind = 'DWord'; Data = 9 }; approval = 'x'; description = 'forjado'; backup = $null })
        } $K
        $null = Restore-FpsChangeSet -ChangeSet forge 3>$null
        Assert-Equal 1 (Get-ItemProperty $K).Fg1 'rollback_failed foi pulado'; Assert-Equal 1 (Get-ItemProperty $K).Fg2 'prepared_only foi pulado'
    }
    Test-Case 'REV-05 ini: quebras mistas, espaços e comentário inline preservados' {
        Need-Closed
        $f = Join-Path $tmp 'mixed.ini'; [IO.File]::WriteAllText($f, "[A]`r`nX = 1 ; c`nY=2`r`n[B]`nZ=3", (New-Object Text.UTF8Encoding($false))); $h0 = Hash $f
        $r = Invoke-FpsChange -Type ini -Spec @{ File = $f; Section = 'A'; Key = 'X'; Value = '5' } -ChangeSet mx -Approval $A -Description d
        Assert-Equal 'applied' $r.Status; Assert-True ((Get-Content $f -Raw) -match 'X = 5') 'espaço após = perdido'
        $r2 = Invoke-FpsChange -Type ini -Spec @{ File = $f; Section = 'B'; Key = 'W'; Value = '9' } -ChangeSet mx -Approval $A -Description d
        $null = Restore-FpsChangeSet -ChangeSet mx
        Assert-Equal $h0 (Hash $f) 'bytes diferentes após restaurar'
    }
    Test-Case 'REV-05 ini não-UTF-8 (ANSI) é recusado sem tocar no arquivo' {
        Need-Closed
        $f = Join-Path $tmp 'ansi.ini'; [IO.File]::WriteAllBytes($f, [byte[]](0x5B, 0x41, 0x5D, 0x0D, 0x0A, 0x4E, 0x3D, 0xE9, 0x0D, 0x0A)); $h0 = Hash $f
        Assert-Throws { Invoke-FpsChange -Type ini -Spec @{ File = $f; Section = 'A'; Key = 'N'; Value = 'x' } -ChangeSet t -Approval $A -Description d } '*UTF*'
        Assert-Equal $h0 (Hash $f)
    }
    Test-Case 'REV-05 ini com chave duplicada é recusado' {
        Need-Closed
        $f = New-TestIni 'dup.ini' "[A]`r`nK=1`r`nK=2`r`n"; $h0 = Hash $f
        Assert-Throws { Invoke-FpsChange -Type ini -Spec @{ File = $f; Section = 'A'; Key = 'K'; Value = '3' } -ChangeSet t -Approval $A -Description d } '*duplicada*'
        Assert-Equal $h0 (Hash $f)
    }
    Test-Case 'REV-05 ini reescrito pelo jogo após apply: restaura só a chave e preserva o resto' {
        Need-Closed
        $f = New-TestIni 'game.ini' $iniText
        $r = Invoke-FpsChange -Type ini -Spec @{ File = $f; Section = 'DISPLAY'; Key = 'NVReflex'; Value = '2' } -ChangeSet gm -Approval $A -Description d
        $t = [IO.File]::ReadAllText($f).Replace('FPSLimit=0', 'FPSLimit=240'); [IO.File]::WriteAllText($f, $t)   # "jogo" muda outra chave
        Assert-Equal 'restored' (Restore-FpsChange -Id $r.Id).Status
        $t2 = [IO.File]::ReadAllText($f); Assert-True ($t2 -match 'NVReflex=1') 'chave não restaurada'; Assert-True ($t2 -match 'FPSLimit=240') 'mudança do jogo perdida'
    }
    Test-Case 'REV-07 ledger com linha truncada não bloqueia e próxima escrita começa em linha nova' {
        Need-Closed
        [IO.File]::AppendAllText((Join-Path $env:FPSAGENT_DATA 'ledger.jsonl'), '{"event":"prepare","id":"trunc')
        $null = Get-FpsChange 3>$null
        $r = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'AfterTrunc'; Kind = 'DWord'; Value = 1 } -ChangeSet tr -Approval $A -Description d 3>$null
        Assert-Equal 1 @(Get-FpsChange -Id $r.Id 3>$null).Count 'registro após truncamento ilegível'
        Assert-Equal 'restored' (Restore-FpsChange -Id $r.Id 3>$null).Status
    }
    Test-Case 'REV-08 registry sem Value e powerplan com Scheme vazio são recusados' {
        Need-Closed
        Assert-Throws { Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'NoVal'; Kind = 'DWord'; Valeu = 1 } -ChangeSet t -Approval $A -Description d } '*requer Value*'
        Assert-True ($null -eq (Get-ItemProperty $K -Name NoVal -ErrorAction SilentlyContinue))
        Assert-Throws { Invoke-FpsChange -Type powerplan -Spec @{ Scheme = '' } -ChangeSet t -Approval $A -Description d } '*GUID*'
    }
    Test-Case 'REV-10 MultiString vazio: ida e volta exata' {
        Need-Closed
        $rk = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("Software\$regTestName", $true); $rk.SetValue('Ms0', [string[]]@(), 'MultiString'); $rk.Close()
        $r = Invoke-FpsChange -Type registry -Spec @{ Path = $K; Name = 'Ms0'; Kind = 'MultiString'; Value = [string[]]@('x') } -ChangeSet ms -Approval $A -Description d
        $x = Restore-FpsChange -Id $r.Id
        Assert-Equal 'restored' $x.Status ($x.Diffs -join ';')
        $v = (Get-Item $K).GetValue('Ms0'); Assert-Equal 0 @($v).Count
    }

    Write-Host "== AC-07 Handlers de sistema (leitura/validação)"
    Test-Case 'AC-07 powerplan lê o plano ativo' {
        $s = & $mod { Read-FpsPowerPlanState @{} }
        Assert-True ((powercfg /getactivescheme) -join ' ' -match $s.ActiveScheme)
    }
    Test-Case 'AC-07 powerplan GUID inexistente recusado' { Assert-Throws { & $mod { Get-FpsPowerPlanDesired @{ Scheme = '00000000-0000-0000-0000-000000000000' } } } '*inexistente*' }
    Test-Case 'AC-07 powerplan ciclo no-op (mesmo plano)' {
        Need-Closed
        $cur = (& $mod { Read-FpsPowerPlanState @{} }).ActiveScheme
        $r = Invoke-FpsChange -Type powerplan -Spec @{ Scheme = $cur } -ChangeSet pp -Approval $A -Description 'no-op de teste'
        Assert-Equal 'applied' $r.Status; Assert-Equal 'restored' (Restore-FpsChange -Id $r.Id).Status
        Assert-Equal $cur (& $mod { Read-FpsPowerPlanState @{} }).ActiveScheme
    }
    Test-Case 'AC-07 serviço: leitura' { $s = & $mod { Read-FpsServiceState @{ Name = 'Spooler' } }; Assert-True $s.Exists; Assert-True (@('Automatic', 'AutomaticDelayed', 'Manual', 'Disabled') -contains $s.StartMode) }
    Test-Case 'AC-07 serviço inexistente recusado' { Assert-Throws { & $mod { Get-FpsServiceDesired @{ Name = 'NaoExiste_FPSAgent'; StartMode = 'Manual' } } } '*inexistente*' }
    Test-Case 'AC-07 serviço sem elevação recusado' {
        Need-Closed
        if (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) { Skip-Test 'sessão elevada' }
        Assert-Throws { Invoke-FpsChange -Type service -Spec @{ Name = 'Spooler'; StartMode = 'Manual' } -ChangeSet t -Approval $A -Description d } '*administrador*'
    }
    Test-Case 'AC-07 grupo local: leitura Performance Log Users' { $s = & $mod { Read-FpsLocalGroupState @{ GroupSid = 'S-1-5-32-559'; MemberSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value } }; Assert-True ($s.Present -is [bool]) }
    Test-Case 'AC-07 inicialização inexistente recusada' { Assert-Throws { Disable-FpsStartupEntry -Name 'NaoExiste_FPSAgent' -Scope HKCU -ChangeSet t -Approval $A } '*não encontrado*' }
}
finally {
    Remove-Item -Path $K -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item Env:\FPSAGENT_DATA -ErrorAction SilentlyContinue
    Remove-Item Env:\FPSAGENT_TEST_EXTRA_PROCESSES -ErrorAction SilentlyContinue
}
$r = Complete-Tests 'Safety'; $r
exit $r.Fail
