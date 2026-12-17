# [SHACO] Gera o Otimizar-PC.bat a partir do Otimizar-PC.ps1.
# O .bat pede administrador sozinho e traz o script inteiro dentro dele.

$pasta = Split-Path -Parent $MyInvocation.MyCommand.Path
$src   = Join-Path $pasta 'Otimizar-PC.ps1'
$dst   = Join-Path $pasta 'Otimizar-PC.bat'

$cabecalho = @'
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
'@

$corpo = [IO.File]::ReadAllText($src, [Text.Encoding]::UTF8)
$tudo  = (($cabecalho + "`n" + $corpo) -replace "`r?`n", "`r`n")

# O .bat precisa ser UTF-8 SEM BOM (o BOM quebra a primeira linha no cmd)
[IO.File]::WriteAllText($dst, $tudo, (New-Object Text.UTF8Encoding($false)))
Write-Host "Gerado: $dst" -ForegroundColor Green
