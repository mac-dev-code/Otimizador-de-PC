<# :
@echo off
rem [SHACO] Otimizador de PC - esse script foi desenvolvido por SHACO
rem Pede permissao de Administrador (aviso do UAC) e roda o script embutido abaixo.
net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([ScriptBlock]::Create((Get-Content -LiteralPath '%~f0' -Raw -Encoding UTF8)))"
exit /b
#>
<#
    Otimizar-PC.ps1  -  [SHACO]
    Esse script foi desenvolvido por SHACO.

    Scan de otimização do Windows + limpeza opcional e segura.

    - Fase 1 (SCAN): só lê. Gera um relatório na Área de Trabalho.
    - Fase 2 (LIMPEZA): opcional. Pergunta Sim/Não antes de cada item.
      Só mexe em temporários e caches que o Windows/programas recriam sozinhos.
      NUNCA toca em Documentos, Área de Trabalho, Downloads, Imagens, Vídeos,
      Músicas, jogos, saves, senhas, favoritos ou perfis de navegador.

    Uso (PowerShell como Administrador para o scan completo):
        powershell -ExecutionPolicy Bypass -File .\Otimizar-PC.ps1
        powershell -ExecutionPolicy Bypass -File .\Otimizar-PC.ps1 -SomenteScan
#>

param([switch]$SomenteScan)

$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference    = 'SilentlyContinue'

# ---------------------------------------------------------------- estado
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$relatorio  = New-Object System.Collections.Generic.List[string]
$dicas      = New-Object System.Collections.Generic.List[string]
$interativo = -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected
$LARGURA    = 64
try { $Host.UI.RawUI.WindowTitle = '[SHACO] Otimizador de PC' } catch {}

# ================================================================ INTERFACE
function W([string]$t, [string]$c = 'Gray', [switch]$n) {
    if ($n) { Write-Host $t -ForegroundColor $c -NoNewline } else { Write-Host $t -ForegroundColor $c }
}

# Texto com cores embutidas:  '{Red}[SHACO]{White} texto'
function Escrever-Marcado([string]$s, [string]$corPadrao = 'Gray') {
    $cor = $corPadrao
    foreach ($parte in [regex]::Split($s, '(\{[A-Za-z]+\})')) {
        if ($parte -match '^\{([A-Za-z]+)\}$') { $cor = $Matches[1]; continue }
        if ($parte) { Write-Host $parte -ForegroundColor $cor -NoNewline }
    }
}

function Caixa([string[]]$linhas, [string]$corBorda = 'Red') {
    $interno = $LARGURA - 4
    W ('  ┌' + ('─' * ($LARGURA - 2)) + '┐') $corBorda
    foreach ($l in $linhas) {
        $visivel = ($l -replace '\{[A-Za-z]+\}', '').Length
        W '  │ ' $corBorda -n
        Escrever-Marcado $l
        W ((' ' * [math]::Max(0, $interno - $visivel)) + ' │') $corBorda
    }
    W ('  └' + ('─' * ($LARGURA - 2)) + '┘') $corBorda
}

function Show-Banner {
    $letras = @(
        @('███████╗', '██╔════╝', '███████╗', '╚════██║', '███████║', '╚══════╝'),   # S
        @('██╗  ██╗', '██║  ██║', '███████║', '██╔══██║', '██║  ██║', '╚═╝  ╚═╝'),   # H
        @(' █████╗ ', '██╔══██╗', '███████║', '██╔══██║', '██║  ██║', '╚═╝  ╚═╝'),   # A
        @(' ██████╗', '██╔════╝', '██║     ', '██║     ', '╚██████╗', ' ╚═════╝'),   # C
        @(' ██████╗ ', '██╔═══██╗', '██║   ██║', '██║   ██║', '╚██████╔╝', ' ╚═════╝ ')  # O
    )
    $gradiente = 'Red', 'Red', 'Red', 'Magenta', 'Magenta', 'DarkMagenta'
    Write-Host ''
    for ($i = 0; $i -lt 6; $i++) {
        $linha = '    ' + (($letras | ForEach-Object { $_[$i] }) -join ' ')
        foreach ($m in [regex]::Matches($linha, '█+|[^█]+')) {
            $c = if ($m.Value[0] -eq '█') { $gradiente[$i] } else { 'DarkGray' }
            Write-Host $m.Value -ForegroundColor $c -NoNewline
        }
        Write-Host ''
    }
    Write-Host ''
}

# ---- spinner (animado enquanto o trabalho chama Spinner-Tick)
$script:spin   = @{ Ativo = $false; Texto = ''; Frame = 0; Relogio = $null; Ultimo = 0 }
$script:frames = '·', '•', '●', '•'

function Spinner-Iniciar([string]$texto) {
    if (-not $interativo) { return }
    $script:spin.Ativo   = $true
    $script:spin.Texto   = $texto
    $script:spin.Relogio = [Diagnostics.Stopwatch]::StartNew()
    $script:spin.Ultimo  = -1000
    try { [Console]::CursorVisible = $false } catch {}
    Spinner-Tick
}
function Spinner-Tick {
    $s = $script:spin
    if (-not $s.Ativo) { return }
    $ms = $s.Relogio.ElapsedMilliseconds
    if (($ms - $s.Ultimo) -lt 120) { return }
    $s.Ultimo = $ms; $s.Frame++
    [Console]::Write("`r")
    W ('    ' + $script:frames[$s.Frame % $script:frames.Count] + ' ') 'Red' -n
    W ($s.Texto + '…') 'White' -n
    W ("  ({0}s · Ctrl+C para cancelar)" -f [int]($ms / 1000)) 'DarkGray' -n
}
function Spinner-Parar {
    if (-not $script:spin.Ativo) { return }
    $script:spin.Ativo = $false
    [Console]::Write("`r" + (' ' * ([Console]::WindowWidth - 1)) + "`r")
    try { [Console]::CursorVisible = $true } catch {}
}

# ---- menu com setas (estilo CLI)
function Escolher([string]$pergunta, [string[]]$opcoes, [int]$padrao = 0, [string]$detalhe = '') {
    $n = $opcoes.Count
    Write-Host ''
    W '  ? ' 'Red' -n; W $pergunta 'White'
    if ($detalhe) { W "    $detalhe" 'DarkGray' }

    if (-not $interativo) {
        for ($i = 0; $i -lt $n; $i++) { W "    $($i + 1). $($opcoes[$i])" }
        do { $r = Read-Host "    Opção (1-$n)" } while (-not ($r -as [int]) -or [int]$r -lt 1 -or [int]$r -gt $n)
        return ([int]$r - 1)
    }

    $iniciais = @($opcoes | ForEach-Object { $_.Substring(0, 1).ToUpper() })
    $usarLetras = (@($iniciais | Select-Object -Unique).Count -eq $n)
    $sel = $padrao
    $desenhar = {
        for ($i = 0; $i -lt $n; $i++) {
            $txt = "$($i + 1). $($opcoes[$i])"
            if ($i -eq $sel) { W '    › ' 'Red' -n; W $txt 'Red' }
            else             { W '      ' -n;      W $txt 'Gray' }
        }
        W '      ↑/↓ mover · Enter confirmar · Esc cancelar' 'DarkGray'
    }

    try { [Console]::CursorVisible = $false } catch {}
    & $desenhar
    $topo = [Console]::CursorTop - ($n + 1)
    $ok = $false
    while (-not $ok) {
        $k = [Console]::ReadKey($true)
        if     ($k.Key -eq 'UpArrow')   { $sel = ($sel - 1 + $n) % $n }
        elseif ($k.Key -eq 'DownArrow') { $sel = ($sel + 1) % $n }
        elseif ($k.Key -eq 'Enter')     { $ok = $true }
        elseif ($k.Key -eq 'Escape')    { $sel = $n - 1; $ok = $true }
        else {
            $c = "$($k.KeyChar)".ToUpper(); $num = 0
            if ([int]::TryParse($c, [ref]$num) -and $num -ge 1 -and $num -le $n) { $sel = $num - 1; $ok = $true }
            elseif ($usarLetras -and $c.Trim()) {
                for ($i = 0; $i -lt $n; $i++) { if ($iniciais[$i] -eq $c) { $sel = $i; $ok = $true; break } }
            }
        }
        [Console]::SetCursorPosition(0, $topo); & $desenhar
    }

    # recolhe o menu e deixa só a resposta, como num CLI
    [Console]::SetCursorPosition(0, $topo)
    for ($i = 0; $i -le $n; $i++) { [Console]::WriteLine(' ' * ([Console]::WindowWidth - 1)) }
    [Console]::SetCursorPosition(0, $topo)
    W '    √ ' 'Green' -n; W $opcoes[$sel] 'White'
    try { [Console]::CursorVisible = $true } catch {}
    return $sel
}

function Perguntar([string]$pergunta, [bool]$padraoSim = $true, [string]$detalhe = '') {
    $p = if ($padraoSim) { 0 } else { 1 }
    return ((Escolher $pergunta @('Sim', 'Não') $p $detalhe) -eq 0)
}

# ---- saída: tela + relatório
function Rel([string]$t = '') { $relatorio.Add($t) }
function Out-Rel([string]$texto = '', [string]$cor = 'Gray') {
    W ('    ' + $texto) $cor
    $relatorio.Add($texto)
}
function Secao([string]$t) { Write-Host ''; W '  ● ' 'Red' -n; W $t 'White' }
function Titulo([string]$t) { Secao $t; Rel ''; Rel ('=' * 64); Rel "  $t"; Rel ('=' * 64) }

# ================================================================ UTILIDADES
function Format-Tam([double]$bytes) {
    if ($bytes -ge 1GB) { '{0:N2} GB' -f ($bytes / 1GB) }
    elseif ($bytes -ge 1MB) { '{0:N1} MB' -f ($bytes / 1MB) }
    elseif ($bytes -ge 1KB) { '{0:N0} KB' -f ($bytes / 1KB) }
    else { '{0:N0} B' -f $bytes }
}

function Get-TamPasta([string[]]$caminhos) {
    $total = 0
    foreach ($c in $caminhos) {
        foreach ($p in (Resolve-Path -Path $c -ErrorAction SilentlyContinue)) {
            $item = Get-Item -LiteralPath $p.ProviderPath -Force
            if ($item -and -not $item.PSIsContainer) { $total += $item.Length; continue }
            Get-ChildItem -LiteralPath $p.ProviderPath -Recurse -Force -File -ErrorAction SilentlyContinue |
                ForEach-Object { $total += $_.Length; Spinner-Tick }
        }
    }
    return [double]$total
}

# Apaga o CONTEÚDO de uma pasta (nunca a pasta em si). Arquivos em uso são pulados.
function Limpar-Conteudo([string[]]$caminhos, [int]$diasMinimos = 0) {
    $liberado = 0
    $limite = (Get-Date).AddDays(-$diasMinimos)
    foreach ($c in $caminhos) {
        foreach ($p in (Resolve-Path -Path $c -ErrorAction SilentlyContinue)) {
            Get-ChildItem -LiteralPath $p.ProviderPath -Recurse -Force -File -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -lt $limite } |
                ForEach-Object {
                    $t = $_.Length
                    Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue
                    if (-not (Test-Path -LiteralPath $_.FullName)) { $liberado += $t }
                    Spinner-Tick
                }
            # remove subpastas que ficaram vazias (de baixo para cima)
            Get-ChildItem -LiteralPath $p.ProviderPath -Recurse -Force -Directory -ErrorAction SilentlyContinue |
                Sort-Object { $_.FullName.Length } -Descending |
                Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue) } |
                ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue; Spinner-Tick }
        }
    }
    return [double]$liberado
}

# ================================================================ PROGRAMA
try {

Clear-Host
Show-Banner
$linhaAdmin = if ($isAdmin) { '{Green}sim' } else { '{Yellow}NÃO' }
$boasVindas = @(
    '{Red}[SHACO]{White} Bem-vindo ao Otimizador de PC!'
    ''
    '{Gray}Esse script foi desenvolvido por {Red}SHACO'
    ''
    "{DarkGray}PC: {Gray}$env:COMPUTERNAME{DarkGray}  ·  usuário: {Gray}$env:USERNAME{DarkGray}  ·  admin: $linhaAdmin"
)
if (-not $isAdmin) { $boasVindas += '{Yellow}! Sem Administrador: algumas verificações ficam de fora.' }
Caixa $boasVindas

Rel "RELATÓRIO DE OTIMIZAÇÃO DO PC  -  $(Get-Date -Format 'dd/MM/yyyy HH:mm')"
Rel '[SHACO] Esse script foi desenvolvido por SHACO'
Rel "Computador: $env:COMPUTERNAME   Usuário: $env:USERNAME   Admin: $(if($isAdmin){'sim'}else{'NÃO'})"
if (-not $isAdmin) { Rel 'Aviso: sem permissão de Administrador, algumas verificações e limpezas ficam de fora.' }

$modo = if ($SomenteScan) { 1 } else {
    Escolher 'O que você quer fazer?' @(
        'Scan + limpeza guiada   (você aprova cada item)',
        'Só scan                 (não altera nada)',
        'Sair')
}
if ($modo -eq 2) { return }

# ---------------------------------------------------------------- 1. sistema
Titulo '1. SISTEMA'
Spinner-Iniciar 'Lendo informações do sistema'
$os  = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$rebootPendente = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
                  (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
Spinner-Parar
$ramTotal = [double]$os.TotalVisibleMemorySize * 1KB
$ramLivre = [double]$os.FreePhysicalMemory * 1KB
$ramUso   = [math]::Round((1 - $ramLivre / $ramTotal) * 100)
$uptime   = (Get-Date) - $os.LastBootUpTime

Out-Rel "Windows:      $($os.Caption) (build $($os.BuildNumber))"
Out-Rel "Processador:  $($cpu.Name.Trim())  -  uso atual $($cpu.LoadPercentage)%"
Out-Rel "Memória RAM:  $(Format-Tam $ramTotal) total, $ramUso% em uso" $(if ($ramUso -ge 85) { 'Yellow' } else { 'Gray' })
Out-Rel "Ligado há:    $([int]$uptime.TotalDays) dia(s) e $($uptime.Hours) hora(s)"

if ($uptime.TotalDays -ge 7) { $dicas.Add("O PC está ligado há $([int]$uptime.TotalDays) dias sem reiniciar. Reiniciar libera memória e conclui atualizações.") }
if ($ramUso -ge 85)          { $dicas.Add("A RAM está em $ramUso% de uso. Feche programas pesados (veja a seção 5).") }
if ($rebootPendente) {
    Out-Rel 'Reinicialização pendente: SIM (atualizações aguardando)' 'Yellow'
    $dicas.Add('Há uma reinicialização pendente do Windows Update.')
}

# ---------------------------------------------------------------- 2. discos
Titulo '2. DISCOS'
Spinner-Iniciar 'Verificando discos'
$logicos = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')
$fisicos = @(Get-PhysicalDisk)
$trim    = (fsutil behavior query DisableDeleteNotify 2>$null) -join ' '
Spinner-Parar

foreach ($d in $logicos) {
    $pctLivre = if ($d.Size) { [math]::Round($d.FreeSpace / $d.Size * 100) } else { 0 }
    $cor = if ($pctLivre -lt 10) { 'Red' } elseif ($pctLivre -lt 20) { 'Yellow' } else { 'Green' }
    Out-Rel ("{0}  {1,10} livres de {2,10}  ({3}% livre)" -f $d.DeviceID, (Format-Tam $d.FreeSpace), (Format-Tam $d.Size), $pctLivre) $cor
    if ($pctLivre -lt 15) { $dicas.Add("A unidade $($d.DeviceID) está com só $pctLivre% livre. O ideal é manter pelo menos 15%.") }
}
Out-Rel ''
foreach ($f in $fisicos) {
    $cor = if ($f.HealthStatus -eq 'Healthy') { 'Green' } else { 'Red' }
    $saude = switch ("$($f.HealthStatus)") { 'Healthy' {'Saudável'} 'Warning' {'ATENÇÃO'} 'Unhealthy' {'COM PROBLEMA'} default {"$_"} }
    Out-Rel ("Disco físico: {0} ({1}, {2}) - {3}" -f $f.FriendlyName, $f.MediaType, (Format-Tam $f.Size), $saude) $cor
    if ($f.HealthStatus -ne 'Healthy') { $dicas.Add("O disco '$($f.FriendlyName)' reporta problema de saúde. FAÇA BACKUP dos seus arquivos.") }
}
if ($trim -match 'NTFS DisableDeleteNotify = 1') {
    Out-Rel 'TRIM para SSD: DESATIVADO' 'Yellow'
    $dicas.Add('O TRIM está desativado. Se você usa SSD, ative com:  fsutil behavior set DisableDeleteNotify 0')
} elseif ($trim -match 'DisableDeleteNotify = 0') {
    Out-Rel 'TRIM para SSD: ativado' 'Green'
}

# ---------------------------------------------------------------- 3. espaço recuperável
Titulo '3. ESPAÇO QUE PODE SER LIBERADO COM SEGURANÇA'

$navegadores = @(
    @{ Proc='chrome';  Base="$env:LOCALAPPDATA\Google\Chrome\User Data" },
    @{ Proc='msedge';  Base="$env:LOCALAPPDATA\Microsoft\Edge\User Data" },
    @{ Proc='brave';   Base="$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data" },
    @{ Proc='opera';   Base="$env:APPDATA\Opera Software\Opera Stable" }
)
$cacheNav = @()
foreach ($nav in $navegadores) {
    foreach ($sub in 'Cache','Code Cache','GPUCache') {
        $cacheNav += "$($nav.Base)\*\$sub"
        $cacheNav += "$($nav.Base)\$sub"
    }
}
$cacheNav += "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles\*\cache2"

# Cada item: Nome, Caminhos, precisa de Admin, quantos dias de idade mínima, Observação
$categorias = @(
    [pscustomobject]@{ Id='tempUser'; Nome='Temporários do usuário';      Caminhos=@($env:TEMP);                                       Admin=$false; Dias=1; Obs='Arquivos com menos de 1 dia e em uso são mantidos.' }
    [pscustomobject]@{ Id='tempWin';  Nome='Temporários do Windows';      Caminhos=@("$env:windir\Temp");                              Admin=$true;  Dias=1; Obs='' }
    [pscustomobject]@{ Id='thumb';    Nome='Cache de miniaturas';         Caminhos=@("$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db","$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache_*.db"); Admin=$false; Dias=0; Obs='O Windows recria sozinho.' }
    [pscustomobject]@{ Id='wer';      Nome='Relatórios de erro do Windows'; Caminhos=@("$env:ProgramData\Microsoft\Windows\WER\ReportArchive","$env:ProgramData\Microsoft\Windows\WER\ReportQueue","$env:LOCALAPPDATA\CrashDumps"); Admin=$true; Dias=0; Obs='' }
    [pscustomobject]@{ Id='wu';       Nome='Downloads do Windows Update'; Caminhos=@("$env:windir\SoftwareDistribution\Download");     Admin=$true;  Dias=0; Obs='Atualizações já instaladas. O serviço é pausado durante a limpeza.' }
    [pscustomobject]@{ Id='do';       Nome='Cache de Otimização de Entrega'; Caminhos=@("$env:windir\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache"); Admin=$true; Dias=0; Obs='' }
    [pscustomobject]@{ Id='nav';      Nome='Cache dos navegadores';       Caminhos=$cacheNav;                                          Admin=$false; Dias=0; Obs='Só cache. Senhas, histórico, favoritos e logins NÃO são apagados.' }
    [pscustomobject]@{ Id='dx';       Nome='Cache de shaders (DirectX/GPU)'; Caminhos=@("$env:LOCALAPPDATA\D3DSCache","$env:LOCALAPPDATA\NVIDIA\DXCache","$env:LOCALAPPDATA\NVIDIA\GLCache","$env:LOCALAPPDATA\AMD\DxCache","$env:LOCALAPPDATA\AMD\DxcCache"); Admin=$false; Dias=0; Obs='Recriado ao abrir os jogos (o 1º carregamento pode demorar um pouco mais).' }
)

$totalRecuperavel = 0
foreach ($cat in $categorias) {
    Spinner-Iniciar "Medindo $($cat.Nome.ToLower())"
    $tam = Get-TamPasta $cat.Caminhos
    Spinner-Parar
    $cat | Add-Member -NotePropertyName Tamanho -NotePropertyValue $tam -Force
    $totalRecuperavel += $tam
    $marca = if ($cat.Admin -and -not $isAdmin) { ' (requer Admin)' } else { '' }
    $cor = if ($tam -ge 1GB) { 'Yellow' } elseif ($tam -ge 1MB) { 'Gray' } else { 'DarkGray' }
    Out-Rel ("{0,-34} {1,12}{2}" -f $cat.Nome, (Format-Tam $tam), $marca) $cor
}

# Lixeira: mostrada à parte, porque pode conter algo que você ainda queira
Spinner-Iniciar 'Olhando a Lixeira'
$shell   = New-Object -ComObject Shell.Application
$lixeira = $shell.Namespace(10)
$tamLixeira = 0; $qtdLixeira = 0
if ($lixeira) { foreach ($i in $lixeira.Items()) { $tamLixeira += [double]$i.Size; $qtdLixeira++; Spinner-Tick } }
Spinner-Parar
Out-Rel ("{0,-34} {1,12}  ({2} itens - confira antes de esvaziar)" -f 'Lixeira', (Format-Tam $tamLixeira), $qtdLixeira) 'Yellow'

Out-Rel ''
Out-Rel ("TOTAL recuperável (sem contar a Lixeira): {0}" -f (Format-Tam $totalRecuperavel)) 'White'
if ($totalRecuperavel -ge 2GB) { $dicas.Add("Dá para liberar $(Format-Tam $totalRecuperavel) só com temporários e caches (fase de limpeza).") }

# ---------------------------------------------------------------- 4. inicialização
Titulo '4. PROGRAMAS QUE ABREM COM O WINDOWS'
Spinner-Iniciar 'Lendo programas de inicialização'
$aprovados = @{}
foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run',
              'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run',
              'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder') {
    $props = Get-ItemProperty $k
    if ($props) { $props.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object {
        $aprovados[$_.Name] = ($_.Value[0] -band 1) -eq 0 } }
}
$inicio = Get-CimInstance Win32_StartupCommand | Sort-Object Name -Unique
Spinner-Parar
$ativos = 0
foreach ($s in $inicio) {
    $nomeChave = $s.Name; if ($s.Location -match 'Startup$') { $nomeChave = "$($s.Name).lnk" }
    $on = if ($aprovados.ContainsKey($nomeChave)) { $aprovados[$nomeChave] } else { $true }
    if ($on) { $ativos++ }
    Out-Rel ("[{0}] {1}" -f $(if($on){'ATIVO   '}else{'desativ.'}), $s.Name) $(if($on){'Gray'}else{'DarkGray'})
}
Out-Rel ''
Out-Rel "$ativos programa(s) ativo(s) na inicialização." 'White'
if ($ativos -ge 8) { $dicas.Add("$ativos programas abrem junto com o Windows. Desative os que não usa sempre em Gerenciador de Tarefas > Aplicativos de inicialização.") }

# ---------------------------------------------------------------- 5. processos
Titulo '5. O QUE MAIS ESTÁ USANDO MEMÓRIA AGORA'
Get-Process | Group-Object ProcessName | ForEach-Object {
    [pscustomobject]@{ Nome = $_.Name; RAM = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum; Qtd = $_.Count }
} | Sort-Object RAM -Descending | Select-Object -First 10 | ForEach-Object {
    Out-Rel ("{0,-30} {1,10}   ({2} processo(s))" -f $_.Nome, (Format-Tam $_.RAM), $_.Qtd)
}

# ---------------------------------------------------------------- 6. maiores pastas
Titulo '6. MAIORES PASTAS NO SEU PERFIL (só informativo, nada é apagado)'
Spinner-Iniciar 'Medindo as pastas do seu perfil'
$pastas = @(Get-ChildItem -LiteralPath $env:USERPROFILE -Directory -Force |
    Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) } |
    ForEach-Object { [pscustomobject]@{ Pasta = $_.Name; Tam = Get-TamPasta @($_.FullName) } })
$dl = ($pastas | Where-Object { $_.Pasta -eq 'Downloads' }).Tam
if ($null -eq $dl) { $dl = Get-TamPasta @("$env:USERPROFILE\Downloads") }
Spinner-Parar
$pastas | Sort-Object Tam -Descending | Select-Object -First 8 | ForEach-Object {
    Out-Rel ("{0,-30} {1,12}" -f $_.Pasta, (Format-Tam $_.Tam))
}
if ($dl -ge 5GB) { $dicas.Add("A pasta Downloads tem $(Format-Tam $dl). Vale revisar manualmente instaladores antigos (o script não apaga nada dela).") }

# ---------------------------------------------------------------- 7. segurança e energia
Titulo '7. SEGURANÇA E ENERGIA'
Spinner-Iniciar 'Consultando o Windows Defender'
$mp    = Get-MpComputerStatus
$plano = (powercfg /getactivescheme 2>$null) -join ' '
Spinner-Parar
if ($mp) {
    Out-Rel ("Windows Defender: proteção em tempo real {0}" -f $(if($mp.RealTimeProtectionEnabled){'ATIVA'}else{'DESATIVADA'})) $(if($mp.RealTimeProtectionEnabled){'Green'}else{'Red'})
    $idadeAssin = [int]((Get-Date) - $mp.AntivirusSignatureLastUpdated).TotalDays
    Out-Rel "Definições de vírus atualizadas há $idadeAssin dia(s)"
    $ultScan = $mp.FullScanEndTime
    Out-Rel ("Última verificação completa: {0}" -f $(if($ultScan){$ultScan.ToString('dd/MM/yyyy')}else{'nunca'}))
    if (-not $mp.RealTimeProtectionEnabled) { $dicas.Add('A proteção em tempo real do Defender está desativada (a menos que você use outro antivírus, reative).') }
    if ($idadeAssin -gt 7) { $dicas.Add('As definições do antivírus estão desatualizadas. Rode o Windows Update.') }
    if (-not $ultScan -or ((Get-Date) - $ultScan).TotalDays -gt 30) { $dicas.Add('Faz mais de 30 dias (ou nunca) sem uma verificação completa do Defender.') }
} else {
    Out-Rel 'Windows Defender: não disponível (outro antivírus pode estar em uso).'
}
if ($plano -match '\((.+)\)') { Out-Rel "Plano de energia: $($Matches[1])" }

# ---------------------------------------------------------------- recomendações
Titulo 'RECOMENDAÇÕES'
if ($dicas.Count -eq 0) { Out-Rel 'Nada preocupante encontrado. O PC está em boa forma!' 'Green' }
else { $num = 1; foreach ($d in $dicas) { Out-Rel "$num. $d" 'Yellow'; $num++ } }

$desk   = [Environment]::GetFolderPath('Desktop')
$nomeRel = "Relatorio-Otimizacao-{0}.txt" -f (Get-Date -Format 'yyyy-MM-dd_HHmm')
$arqRel = Join-Path $desk $nomeRel
$relatorio | Out-File -FilePath $arqRel -Encoding UTF8

Write-Host ''
Caixa @(
    '{Green}√ {White}Scan concluído'
    "{DarkGray}Relatório salvo na Área de Trabalho:"
    "{Gray}$nomeRel"
) 'DarkGray'

if ($modo -eq 1) { return }

# ================================================================ FASE 2: LIMPEZA
Secao 'LIMPEZA OPCIONAL  (só temporários e caches; você aprova cada item)'

$totalLiberado = 0
foreach ($cat in $categorias) {
    if ($cat.Tamanho -lt 1MB) { continue }
    if ($cat.Admin -and -not $isAdmin) { W "    – Pulando '$($cat.Nome)' (requer Administrador)." 'DarkGray'; continue }

    if (-not (Perguntar "Limpar $($cat.Nome.ToLower()) ($(Format-Tam $cat.Tamanho))?" $true $cat.Obs)) { continue }

    if ($cat.Id -eq 'nav') {
        $abertos = $navegadores.Proc + 'firefox' | Where-Object { Get-Process -Name $_ -ErrorAction SilentlyContinue }
        if ($abertos) {
            if (-not (Perguntar "Feche estes navegadores antes: $($abertos -join ', '). Já fechou?" $true)) { continue }
        }
    }

    Spinner-Iniciar "Limpando $($cat.Nome.ToLower())"
    switch ($cat.Id) {
        'wu' {
            Stop-Service wuauserv, bits -Force
            $lib = Limpar-Conteudo $cat.Caminhos $cat.Dias
            Start-Service bits, wuauserv
        }
        'do' {
            if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) {
                Delete-DeliveryOptimizationCache -Force; $lib = $cat.Tamanho
            } else { $lib = Limpar-Conteudo $cat.Caminhos $cat.Dias }
        }
        'thumb' {
            # arquivos soltos: apaga direto (os bloqueados pelo Explorer ficam)
            $lib = 0
            foreach ($f in (Resolve-Path $cat.Caminhos -ErrorAction SilentlyContinue)) {
                $t = (Get-Item -LiteralPath $f.ProviderPath -Force).Length
                Remove-Item -LiteralPath $f.ProviderPath -Force -ErrorAction SilentlyContinue
                if (-not (Test-Path -LiteralPath $f.ProviderPath)) { $lib += $t }
                Spinner-Tick
            }
        }
        default { $lib = Limpar-Conteudo $cat.Caminhos $cat.Dias }
    }
    Spinner-Parar
    $totalLiberado += $lib
    W '    √ ' 'Green' -n; W "Liberado: $(Format-Tam $lib)" 'Gray'
}

# Lixeira: confirmação dupla
if ($qtdLixeira -gt 0) {
    $det = 'ATENÇÃO: o que está na Lixeira some de vez. Abra e confira antes, se tiver dúvida.'
    if (Perguntar "Esvaziar a Lixeira ($qtdLixeira itens, $(Format-Tam $tamLixeira))?" $false $det) {
        if (Perguntar 'Tem certeza? Não dá para desfazer.' $false) {
            Spinner-Iniciar 'Esvaziando a Lixeira'
            Clear-RecycleBin -Force -ErrorAction SilentlyContinue
            Spinner-Parar
            $totalLiberado += $tamLixeira
            W '    √ ' 'Green' -n; W 'Lixeira esvaziada.' 'Gray'
        }
    }
}

# Extras que não apagam dados
if (Perguntar 'Limpar o cache de DNS?' $true 'Ajuda quando algum site não carrega. Não apaga nenhum dado.') {
    Clear-DnsClientCache
    W '    √ ' 'Green' -n; W 'Cache de DNS limpo.' 'Gray'
}
if ($isAdmin -and (Perguntar 'Limpar componentes antigos do Windows (DISM)?' $false 'Pode levar de 10 a 20 minutos. Não feche a janela.')) {
    Spinner-Iniciar 'Limpando componentes do Windows (DISM)'
    $proc = Start-Process Dism.exe -ArgumentList '/Online', '/Cleanup-Image', '/StartComponentCleanup', '/Quiet', '/NoRestart' -WindowStyle Hidden -PassThru
    while ($proc -and -not $proc.HasExited) { Spinner-Tick; Start-Sleep -Milliseconds 100 }
    Spinner-Parar
    W '    √ ' 'Green' -n; W 'Componentes antigos removidos.' 'Gray'
}

Add-Content -Path $arqRel -Value "`r`nLIMPEZA: $(Format-Tam $totalLiberado) liberados em $(Get-Date -Format 'dd/MM/yyyy HH:mm')" -Encoding UTF8

Write-Host ''
Caixa @(
    '{Green}√ {White}Limpeza concluída'
    "{Gray}Espaço liberado nesta execução: {Green}$(Format-Tam $totalLiberado)"
    '{DarkGray}Reinicie o PC para terminar de apagar o que estava em uso.'
) 'Green'

} finally {
    Spinner-Parar
    try { [Console]::CursorVisible = $true } catch {}
    Write-Host ''
    W '  [SHACO]' 'Red' -n; W ' · esse script foi desenvolvido por SHACO' 'DarkGray'
    if ($interativo) {
        W '  Pressione qualquer tecla para sair…' 'DarkGray'
        [void][Console]::ReadKey($true)
    }
}
