<#
.SYNOPSIS  FPS Agent — ponto de entrada único das ferramentas (usado pelas skills do plugin).
.DESCRIPTION
  Somente leitura / medição:
    setup-check                         o que falta preparar (Python, PresentMon, permissão de medição, jogo)
    diagnose [-Bench <summary.json>]    inventário + regras → diagnóstico (JSON + resumo)
    bench -Config <nome> [-Runs 2] [-NoWarmup] [-Notes ""]   série com o benchmark do jogo (rodar em segundo plano)
    analyze -Run <pasta>                analisa uma captura (alinhada ao benchmark do jogo)
    compare -A <pastas> -B <pastas> [-NameA x -NameB y] [-Out nome]   compara configurações (estatística)
    status                              mudanças feitas (com status) + registros manuais
    guard                               jogo/anti-cheat fechados?
    report [-Compare <json>] [-Extra <md>]   relatório final visual (HTML)
  Alteram o sistema (sempre com aprovação do usuário; o Guard bloqueia com o jogo aberto):
    setup -Download                     baixa o PresentMon oficial (GitHub da Intel) e confere o SHA-256
    setup -GrantEtw -Approval "<texto>" permissão de medição sem admin (1 UAC; vale após sair e entrar no Windows)
    setup -InstallPython                instala o Python oficial (winget, só para o usuário)
    apply -Plan <arquivo.json>          aplica um lote aprovado (HKCU/.ini direto; HKLM/serviços com 1 UAC)
    undo -Id <id> | -ChangeSet <nome> | -All [-Force]   desfaz (ordem inversa, verificado)
    note -NoteId <id> -Title ... [-Before ...] [-After ...] [-Status ...] [-Revert ...] [-Finding ...]   registra mudança manual
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, Mandatory)][ValidateSet('setup-check', 'setup', 'diagnose', 'bench', 'analyze', 'compare', 'status', 'guard', 'report', 'apply', 'undo', 'note', 'path', 'canary')][string]$Command,
    [string]$Game = 'r6siege',
    [string]$Bench, [string]$Config, [ValidateRange(1, 10)][int]$Runs = 2, [switch]$NoWarmup, [string]$Notes = '',
    [string]$Run, [string[]]$A, [string[]]$B, [string]$NameA = 'Antes', [string]$NameB = 'Depois', [string]$Out,
    [string]$Plan, [string]$Id, [string]$ChangeSet, [switch]$All, [switch]$Force,
    [switch]$Download, [switch]$GrantEtw, [switch]$InstallPython, [string]$Approval,
    [string]$NoteId, [string]$Title, [string]$Before, [string]$After, [string]$Status = 'feito', [string]$Revert, [string]$Finding,
    [string]$Compare, [string]$Extra
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
. (Join-Path $here 'lib\FpsCommon.ps1')
Import-Module (Join-Path $here 'safety\FpsSafety.psm1') -Force
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$env:PYTHONIOENCODING = 'utf-8'

function Invoke-FpsPy([string]$Script, [string[]]$PyArgs) {
    $py = Get-FpsPython
    if (-not $py) { throw 'Python 3.9+ não encontrado. Rode: fpsagent.ps1 setup -InstallPython (com aprovação do usuário).' }
    & $py.Exe @($py.Args + @((Join-Path $here "analyze\$Script")) + $PyArgs)
    if ($LASTEXITCODE -ne 0) { throw "$Script terminou com código $LASTEXITCODE" }
}

function Invoke-FpsTaskFile($TaskObject, [switch]$Elevated) {
    $tdir = Get-FpsDataDir 'tasks'; $ts = "$(Get-FpsTimestamp)-$([guid]::NewGuid().ToString('N').Substring(0, 4))"
    $tf = Join-Path $tdir "task-$ts.json"; $rf = Join-Path $tdir "result-$ts.json"
    Write-FpsJson $TaskObject $tf
    $script = Join-Path $here 'safety\Invoke-FpsTask.ps1'
    if ($Elevated -and -not (Test-FpsElevated)) {
        Write-Host '>>> Vai aparecer uma janela do Windows pedindo permissão de administrador (UAC). Clique em "Sim".'
        try {
            $p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$script`"", '-TaskFile', "`"$tf`"", '-ResultFile', "`"$rf`"", '-DataDir', "`"$(Get-FpsDataDir)`"")
        } catch { throw 'Permissão de administrador recusada ou cancelada — nada foi alterado nesta parte.' }
    } else {
        & $script -TaskFile $tf -ResultFile $rf -DataDir (Get-FpsDataDir)
    }
    if (-not (Test-Path -LiteralPath $rf)) { throw "O executor não gravou resultado ($rf). Nada confirmado." }
    return (Get-Content -LiteralPath $rf -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Write-FpsResults($res) {
    if ($res.erro) { Write-Host "ERRO: $($res.erro)" }
    if ($res.restorePoint) { Write-Host "Ponto de restauração: criado=$($res.restorePoint.Created) $($res.restorePoint.Note)" }
    # Resultados de apply e de restore têm campos diferentes (restore não tem description): ler com segurança (StrictMode).
    foreach ($r in @($res.resultados)) {
        $v = @{}; foreach ($k in 'status', 'id', 'description', 'error') { $v[$k] = if ($r.PSObject.Properties[$k]) { $r.$k } else { $null } }
        Write-Host ("[{0}] {1} {2} {3}" -f $v.status, $v.id, $v.description, $(if ($v.error) { "— $($v.error)" } else { '' }))
    }
}

switch ($Command) {
    'path' { Get-FpsDataDir }
    # Se este texto aparecer, o hook de segurança da skill NÃO interceptou o comando (ele deveria bloquear "canary").
    'canary' { Write-Host 'HOOK INATIVO: o hook de segurança do FPS Agent não bloqueou o canário. Siga só com leitura/medição e avise o usuário.' }
    'guard' {
        $g = Test-FpsGameClosed
        if ($g.Closed) { Write-Host 'OK: jogo e anti-cheat fechados.' } else { Write-Host "BLOQUEADO: $($g.Blockers -join ', ') $($g.Error)" }
        if ($g.Warnings) { Write-Host "Aviso (não bloqueia): $($g.Warnings -join ', ')" }
    }
    'setup-check' {
        $gp = Get-FpsGameProfile $Game
        $py = Get-FpsPython; $pm = Get-FpsPresentMonPath; $etw = Test-FpsEtwAccess; $inst = @(Find-FpsGameInstalls $gp)
        $items = [ordered]@{
            'Python 3.9+' = if ($py) { "OK ($($py.Version))" } else { 'FALTA → setup -InstallPython' }
            'PresentMon (medidor de FPS da Intel)' = if ($pm) { 'OK' } else { 'FALTA → setup -Download' }
            'Permissão de medição' = if ($etw.Ok) { 'OK' } else { 'FALTA → setup -GrantEtw (1 UAC + sair e entrar no Windows)' }
            'Rainbow Six Siege' = if ($inst.Count) { "OK ($(($inst | ForEach-Object { $_.loja }) -join ', '))" } else { 'NÃO ENCONTRADO' }
            'Pasta de dados' = (Get-FpsDataDir)
        }
        $items.GetEnumerator() | ForEach-Object { Write-Host ("{0,-38} {1}" -f $_.Key, $_.Value) }
        Write-Host ("PRONTO: {0}" -f $(if ($py -and $pm -and $etw.Ok -and $inst.Count) { 'sim' } else { 'não' }))
    }
    'setup' {
        if ($Download) {
            $i = Get-FpsPresentMonInfo
            if (Get-FpsPresentMonPath) { Write-Host 'PresentMon já instalado e conferido.' }
            else {
                $tmp = "$($i.Path).download"
                Write-Host "Baixando $($i.Url) ..."
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                Invoke-WebRequest -UseBasicParsing -Uri $i.Url -OutFile $tmp
                $h = (Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash
                $sig = Get-AuthenticodeSignature -LiteralPath $tmp
                if ($h -ne $i.Sha256) { Remove-Item -LiteralPath $tmp -Force; throw "Hash diferente do oficial ($h) — arquivo apagado, nada instalado." }
                if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Intel Corporation') { Remove-Item -LiteralPath $tmp -Force; throw "Assinatura digital inválida ($($sig.Status)) — arquivo apagado." }
                Move-Item -LiteralPath $tmp -Destination $i.Path -Force
                Write-Host "OK: PresentMon $($i.Version) instalado em $($i.Path) (hash e assinatura da Intel conferidos). Remover = apagar o arquivo."
            }
        }
        if ($InstallPython) {
            if (Get-FpsPython) { Write-Host "Python já instalado ($((Get-FpsPython).Version))." }
            else {
                $wg = Get-Command winget -ErrorAction SilentlyContinue
                if (-not $wg) { throw 'winget não disponível. Instale o Python 3.13 pelo site oficial python.org (marque "Add python.exe to PATH").' }
                & winget install --id Python.Python.3.13 -e --scope user --accept-package-agreements --accept-source-agreements --silent
                Write-Host 'Feche e abra o Claude Code de novo para o Python ser encontrado, depois rode setup-check.'
            }
        }
        if ($GrantEtw) {
            if ((Test-FpsEtwAccess).Ok) { Write-Host 'Permissão de medição já ativa.' }
            else {
                if (-not $Approval) { throw 'Informe -Approval com as palavras do usuário.' }
                $res = Invoke-FpsTaskFile ([ordered]@{ task = 'apply'; changeSet = 'setup-etw-access'; approval = $Approval; restorePoint = $false
                    changes = @([ordered]@{ type = 'localgroup'; spec = [ordered]@{ GroupSid = 'S-1-5-32-559'; Present = $true }; description = 'Permitir medição de FPS (PresentMon) sem admin: usuário em Performance Log Users' }) }) -Elevated
                Write-FpsResults $res
                Write-Host 'Vale depois de SAIR e ENTRAR de novo no Windows (ou reiniciar).'
            }
        }
        if (-not ($Download -or $InstallPython -or $GrantEtw)) { Write-Host 'Use -Download, -InstallPython e/ou -GrantEtw.' }
    }
    'diagnose' {
        $r = & (Join-Path $here 'diag\Get-Inventory.ps1') -Game $Game | Select-Object -Last 1
        $pa = @($r.Json); if ($Bench) { $pa += @('--bench', $Bench) }
        Invoke-FpsPy 'rules.py' $pa
    }
    'bench' {
        if (-not $Config) { throw 'Informe -Config <nome> (ex.: antes, depois).' }
        $series = & (Join-Path $here 'bench\Invoke-CaptureSeries.ps1') -Game $Game -Config $Config -BuiltinBenchmark -Runs $Runs -NoWarmup:$NoWarmup -Notes $Notes
        $ok = @($series | Where-Object { $_.Status -eq 'ok' -and $_.Label -notmatch 'aquecimento' })
        foreach ($s in $ok) { try { Invoke-FpsPy 'analyze.py' @('run', $s.Dir, '--bench') } catch { Write-Host "AVISO: análise de $($s.Label) falhou: $($_.Exception.Message)" } }
        Write-Host ('PASTAS: ' + (($ok | ForEach-Object { $_.Dir }) -join ' | '))
    }
    'analyze' { if (-not $Run) { throw 'Informe -Run <pasta>.' }; Invoke-FpsPy 'analyze.py' @('run', $Run, '--bench') }
    'compare' {
        if (-not $A -or -not $B) { throw 'Informe -A e -B (pastas das capturas).' }
        $name = if ($Out) { $Out } else { "comparacao-$(Get-FpsTimestamp)" }
        $html = Join-Path (Get-FpsDataDir 'reports') "$name.html"
        Invoke-FpsPy 'analyze.py' (@('compare', '--a') + $A + @('--b') + $B + @('--name-a', $NameA, '--name-b', $NameB, '--out', $html, '--bench', '--min-runs', '2'))
    }
    'status' {
        $ch = @(Get-FpsChange)
        if ($ch.Count -eq 0) { Write-Host 'Nenhuma mudança automática registrada.' }
        else { $ch | Sort-Object Seq | Format-Table @{ n = 'Id'; e = { $_.Id } }, ChangeSet, Type, Status, Description -AutoSize -Wrap | Out-String -Width 200 | Write-Host }
        $jf = Join-Path (Get-FpsDataDir) 'journal.jsonl'
        if (Test-Path -LiteralPath $jf) {
            Write-Host 'Registros manuais:'
            foreach ($l in [IO.File]::ReadAllLines($jf)) { if ($l.Trim()) { $n = $l | ConvertFrom-Json; Write-Host ("  {0} [{1}] {2} — antes: {3} · depois: {4}" -f $n.id, $n.status, $n.titulo, $n.antes, $n.depois) } }
        }
    }
    'apply' {
        if (-not $Plan -or -not (Test-Path -LiteralPath $Plan)) { throw 'Informe -Plan <arquivo.json> existente.' }
        $p = Get-Content -LiteralPath $Plan -Raw -Encoding UTF8 | ConvertFrom-Json
        # Campos lidos com segurança (StrictMode): ausente = padrão, nunca erro obscuro.
        $pf = { param($o, $n, $d) if ($o -and $o.PSObject.Properties[$n]) { $o.$n } else { $d } }
        $approvalTxt = [string](& $pf $p 'approval' '')
        if ($approvalTxt.Trim().Length -lt 3) { throw 'O plano precisa de "approval" com as palavras do usuário.' }
        $g = Test-FpsGameClosed; if (-not $g.Closed) { throw "Feche o jogo primeiro (ativos: $($g.Blockers -join ', '))." }
        $userC = @(); $adminC = @()
        foreach ($c in @(& $pf $p 'changes' @())) {
            foreach ($req in 'type', 'spec') { if (-not (& $pf $c $req $null)) { throw "Mudança sem '$req' no plano." } }
            $item = [ordered]@{ type = $c.type; spec = $c.spec; description = [string](& $pf $c 'description' "($($c.type))"); finding = (& $pf $c 'finding' $null) }
            if (Test-FpsChangeNeedsAdmin $c.type $c.spec) { $adminC += $item } else { $userC += $item }
        }
        $cs = [string](& $pf $p 'changeSet' ''); if (-not $cs) { $cs = "otimizacao-$(Get-FpsTimestamp)" }
        if ($userC.Count) { Write-FpsResults (Invoke-FpsTaskFile ([ordered]@{ task = 'apply'; changeSet = $cs; approval = $approvalTxt; restorePoint = $false; changes = $userC })) }
        $rp = [bool](& $pf $p 'restorePoint' $false)   # campo opcional no plano
        if ($adminC.Count) { Write-FpsResults (Invoke-FpsTaskFile ([ordered]@{ task = 'apply'; changeSet = $cs; approval = $approvalTxt; restorePoint = $rp; changes = $adminC }) -Elevated) }
        Write-Host "Conjunto: $cs (desfazer tudo: fpsagent.ps1 undo -ChangeSet $cs)"
    }
    'undo' {
        $active = @('applied', 'verify_failed', 'apply_failed_rollback_failed', 'apply_failed_rollback_unverified', 'prepared_only', 'restore_failed', 'restore_verify_failed')
        $sel = @(Get-FpsChange | Where-Object { $active -contains $_.Status })
        if ($Id) { $sel = @($sel | Where-Object { $_.Id -eq $Id }) } elseif ($ChangeSet) { $sel = @($sel | Where-Object { $_.ChangeSet -eq $ChangeSet }) } elseif (-not $All) { throw 'Informe -Id, -ChangeSet ou -All.' }
        if ($sel.Count -eq 0) { Write-Host 'Nada ativo para desfazer.'; break }
        $sel = @($sel | Sort-Object Seq -Descending)
        $userIds = @(); $adminIds = @()
        foreach ($c in $sel) { if (Test-FpsChangeNeedsAdmin $c.Type $c.Record.spec) { $adminIds += $c.Id } else { $userIds += $c.Id } }
        if ($userIds.Count) { Write-FpsResults (Invoke-FpsTaskFile ([ordered]@{ task = 'restore'; ids = $userIds; force = [bool]$Force })) }
        if ($adminIds.Count) { Write-FpsResults (Invoke-FpsTaskFile ([ordered]@{ task = 'restore'; ids = $adminIds; force = [bool]$Force }) -Elevated) }
    }
    'note' {
        if (-not $NoteId -or -not $Title) { throw 'Informe -NoteId e -Title.' }
        $rec = [ordered]@{ ts = (Get-Date).ToString('o'); id = $NoteId; tipo = 'manual'; titulo = $Title; antes = $Before; depois = $After; status = $Status; reverter = $Revert; achado = $Finding }
        $jf = Join-Path (Get-FpsDataDir) 'journal.jsonl'
        [IO.File]::AppendAllText($jf, (($rec | ConvertTo-Json -Compress) + "`n"), (New-Object Text.UTF8Encoding($false)))
        Write-Host "Registrado: $NoteId — $Title [$Status]"
    }
    'report' {
        $pa = @('--data', (Get-FpsDataDir)); if ($Compare) { $pa += @('--compare', $Compare) }; if ($Extra) { $pa += @('--extra', $Extra) }
        Invoke-FpsPy 'report.py' $pa
    }
}
