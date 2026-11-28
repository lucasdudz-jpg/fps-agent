# Funções comuns (dot-source). Sem efeitos colaterais ao carregar.
# Portabilidade: nada aqui depende do PC de quem escreveu o código (caminhos, idioma do Windows, marca da GPU).
Set-StrictMode -Version 2.0

$script:FpsRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path   # raiz do plugin

function Get-FpsRoot { $script:FpsRoot }

function Get-FpsDataDir([string]$Sub = '') {
    # Dados do usuário FORA do plugin: atualizar/desinstalar o plugin não pode apagar o histórico de reversão.
    if ($env:FPSAGENT_DATA) { $base = $env:FPSAGENT_DATA }
    else {
        $la = [Environment]::GetFolderPath('LocalApplicationData')
        if (-not $la) { throw 'Pasta LocalAppData não encontrada.' }
        $base = Join-Path $la 'FPSAgent'
    }
    $p = if ($Sub) { Join-Path $base $Sub } else { $base }
    if (-not (Test-Path -LiteralPath $p)) { New-Item -ItemType Directory -Force -Path $p | Out-Null }
    return $p
}

function Get-FpsTimestamp { (Get-Date).ToString('yyyyMMdd-HHmmss') }

function Test-FpsElevated {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-FpsDocumentsDir {
    # Pasta Documentos real (pode estar redirecionada para o OneDrive ou outro disco).
    $d = [Environment]::GetFolderPath('MyDocuments')
    if (-not $d) { $d = Join-Path $env:USERPROFILE 'Documents' }
    return $d
}

function Expand-FpsPath([string]$Path) {
    $p = $Path.Replace('{Documents}', (Get-FpsDocumentsDir))
    return [Environment]::ExpandEnvironmentVariables($p)
}

function Get-FpsGameProfile([Parameter(Mandatory)][string]$Game) {
    $f = Join-Path $script:FpsRoot "games\$Game.json"
    if (-not (Test-Path -LiteralPath $f)) { throw "Perfil de jogo não encontrado: $f" }
    Get-Content -LiteralPath $f -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-FpsSettingsFile($GameProfile) {
    # Retorna o .ini do perfil modificado mais recentemente (ou $null).
    $root = Expand-FpsPath $GameProfile.settings.root
    if (-not (Test-Path -LiteralPath $root)) { return $null }
    Get-ChildItem -LiteralPath $root -Recurse -Filter $GameProfile.settings.file -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

function Get-FpsBenchmarkDir($GameProfile) {
    if (-not $GameProfile.PSObject.Properties['benchmark'] -or -not $GameProfile.benchmark.results_dir) { return $null }
    return (Expand-FpsPath $GameProfile.benchmark.results_dir)
}

# ------------------------------------------------------------------ descoberta da instalação do jogo
function Read-FpsSteamLibraries {
    # Bibliotecas da Steam (libraryfolders.vdf). Somente leitura.
    $roots = New-Object System.Collections.ArrayList
    foreach ($k in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') {
        $p = Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue
        if (-not $p) { continue }
        foreach ($n in 'SteamPath', 'InstallPath') { if ($p.PSObject.Properties[$n] -and $p.$n) { [void]$roots.Add(($p.$n -replace '/', '\')) } }
    }
    $libs = New-Object System.Collections.ArrayList
    foreach ($r in @($roots | Select-Object -Unique)) {
        [void]$libs.Add($r)
        $vdf = Join-Path $r 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) { [void]$libs.Add(($m.Groups[1].Value -replace '\\\\', '\')) }
        }
    }
    return @($libs | ForEach-Object { $_.TrimEnd('\') } | Sort-Object -Unique)
}

function Find-FpsGameInstalls($GameProfile) {
    <# Procura a instalação pelas lojas (Steam, Ubisoft Connect) e pela lista de programas instalados.
       Retorna objetos { loja, caminho, exe } só para pastas que contêm o executável do jogo. #>
    $exeName = $GameProfile.capture_process
    $found = New-Object System.Collections.ArrayList
    $add = { param($store, $dir) if ($dir) { $d = ($dir -replace '/', '\').TrimEnd('\'); $e = Join-Path $d $exeName; if (Test-Path -LiteralPath $e) { [void]$found.Add([pscustomobject]@{ loja = $store; caminho = $d; exe = $e }) } } }
    $disc = $GameProfile.discovery
    if ($disc.PSObject.Properties['steam_appid']) {
        foreach ($lib in Read-FpsSteamLibraries) {
            $acf = Join-Path $lib "steamapps\appmanifest_$($disc.steam_appid).acf"
            if (Test-Path -LiteralPath $acf) {
                $m = [regex]::Match([IO.File]::ReadAllText($acf), '"installdir"\s+"([^"]+)"')
                if ($m.Success) { & $add 'Steam' (Join-Path $lib "steamapps\common\$($m.Groups[1].Value)") }
            }
        }
    }
    if ($disc.PSObject.Properties['ubisoft_install_ids']) {
        foreach ($id in @($disc.ubisoft_install_ids)) {
            foreach ($k in "HKLM:\SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs\$id", "HKLM:\SOFTWARE\Ubisoft\Launcher\Installs\$id") {
                $p = Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue
                if ($p -and $p.PSObject.Properties['InstallDir']) { & $add 'Ubisoft Connect' $p.InstallDir }
            }
        }
    }
    if ($disc.PSObject.Properties['uninstall_name_regex']) {
        $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
        foreach ($u in @(Get-ItemProperty $paths -ErrorAction SilentlyContinue | Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -match $disc.uninstall_name_regex })) {
            if ($u.PSObject.Properties['InstallLocation'] -and $u.InstallLocation) { & $add 'Programas instalados' $u.InstallLocation }
        }
    }
    # Mesma pasta achada por várias fontes => uma entrada só (a primeira loja que a encontrou).
    $seen = @{}; $out = @()
    foreach ($f in $found) { $k = $f.caminho.ToLowerInvariant(); if (-not $seen.ContainsKey($k)) { $seen[$k] = 1; $out += $f } }
    return $out   # desenrolado: chamadores usam @(...)
}

# ------------------------------------------------------------------ dependências
$script:PresentMonVersion = '2.6.0'
$script:PresentMonSha256 = 'B2A706BC6AD475749E3B7E3409263AA1E6906D45BDCF993F6DBC0F660188F1AF'
$script:PresentMonUrl = 'https://github.com/GameTechDev/PresentMon/releases/download/v2.6.0/PresentMon-2.6.0-x64.exe'

function Get-FpsPresentMonInfo { [pscustomobject]@{ Version = $script:PresentMonVersion; Sha256 = $script:PresentMonSha256; Url = $script:PresentMonUrl; Path = (Join-Path (Get-FpsDataDir 'bin') "PresentMon-$($script:PresentMonVersion)-x64.exe") } }

function Get-FpsPresentMonPath {
    # Retorna o caminho só se o binário existe E o hash confere; senão $null.
    $i = Get-FpsPresentMonInfo
    foreach ($p in @($i.Path, (Join-Path $script:FpsRoot "tools\bin\PresentMon-$($i.Version)-x64.exe"))) {
        if ((Test-Path -LiteralPath $p) -and (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -eq $i.Sha256) { return $p }
    }
    return $null
}

function Get-FpsPython {
    <# Python 3.9+ que realmente executa. WindowsApps\python.exe pode ser o Python da Microsoft Store (funciona) ou só o
       atalho que abre a loja (sai com erro 9009) — por isso cada candidato é EXECUTADO e a versão conferida.
       Retorna { Exe; Args; Version } ou $null. #>
    $cands = New-Object System.Collections.ArrayList
    $py = Get-Command py.exe -ErrorAction SilentlyContinue
    if ($py) { [void]$cands.Add(@{ Exe = $py.Source; Args = @('-3') }) }
    foreach ($c in @(Get-Command python.exe, python3.exe -All -ErrorAction SilentlyContinue)) { [void]$cands.Add(@{ Exe = $c.Source; Args = @() }) }
    foreach ($c in $cands) {
        try {
            # Sem aspas duplas no código Python: o PowerShell 5.1 as remove ao passar argumentos para .exe.
            $v = & $c.Exe @($c.Args + @('-c', "import sys; print('.'.join(map(str, sys.version_info[:3])))")) 2>$null
            if ($LASTEXITCODE -eq 0 -and "$v" -match '^(\d+)\.(\d+)\.(\d+)$' -and ([int]$Matches[1] -gt 3 -or ([int]$Matches[1] -eq 3 -and [int]$Matches[2] -ge 9))) {
                return [pscustomobject]@{ Exe = $c.Exe; Args = $c.Args; Version = "$v" }
            }
        } catch { }
    }
    return $null
}

function Test-FpsEtwAccess {
    $isAdmin = Test-FpsElevated
    $inPlu = @([Security.Principal.WindowsIdentity]::GetCurrent().Groups | ForEach-Object { $_.Value }) -contains 'S-1-5-32-559'
    return [pscustomobject]@{ Ok = ($isAdmin -or $inPlu); Admin = $isAdmin; PerformanceLogUsers = $inPlu }
}

# ------------------------------------------------------------------ arquivos
function Write-FpsJson($Object, [string]$Path) {
    $json = $Object | ConvertTo-Json -Depth 10
    [IO.File]::WriteAllText($Path, $json, (New-Object Text.UTF8Encoding($false)))
}

function Read-FpsIni([string]$Path) {
    # Leitura simples seção->chave->valor (somente leitura).
    $r = [ordered]@{}; $sec = ''
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        $t = $line.Trim()
        if ($t -match '^\[(.+)\]$') { $sec = $Matches[1]; if (-not $r.Contains($sec)) { $r[$sec] = [ordered]@{} }; continue }
        if ($t -eq '' -or $t.StartsWith(';')) { continue }
        $i = $t.IndexOf('=')
        if ($i -gt 0 -and $sec) { $r[$sec][$t.Substring(0, $i).Trim()] = $t.Substring($i + 1).Trim() }
    }
    return $r
}

function Get-FpsGameProcessRunning($GameProfile) {
    # Só nomes de processo (nunca abre handle para o jogo).
    $names = @($GameProfile.processes | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) })
    return (@(Get-Process -Name $names -ErrorAction SilentlyContinue).Count -gt 0)
}

function Test-FpsGameOrAnticheatActive($GameProfile) {
    <# Jogo OU anti-cheat ativo (processos e serviços bloqueantes do perfil). FALHA FECHADO: erro na checagem = "ativo".
       Usado para pular coletas que só podem rodar com tudo fechado (NVIDIA App, teste de boost) — revisão independente C2. #>
    try {
        $procs = @($GameProfile.processes) + @($GameProfile.anticheat.blocking_processes) | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) } | Select-Object -Unique
        if (@(Get-Process -Name $procs -ErrorAction SilentlyContinue).Count -gt 0) { return $true }
        foreach ($s in @($GameProfile.anticheat.blocking_services)) {
            $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
            if ($svc -and $svc.Status -ne 'Stopped') { return $true }
        }
        return $false
    } catch { return $true }
}
