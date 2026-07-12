param(
    [string]$LeftPath = 'C:\Program Files (x86)\Steam\steamapps\common',
    [string]$RightPath = 'D:\Jeux\SteamLibrary\steamapps\common'
)

. (Join-Path $PSScriptRoot '..\shared\Shared-DirectoryTools.ps1')

$result = Compare-DirectoryInventory -LeftPath $LeftPath -RightPath $RightPath

$reportDir = 'D:\Gaming\steam\reports'
if (-not (Test-Path $reportDir)) { New-Item -ItemType Directory -Path $reportDir -Force | Out-Null }

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportPath = Join-Path $reportDir "steam-comparison-$timestamp.txt"

$lines = @()
$lines += "=== Comparaison des dossiers de steamapps ==="
$lines += "Gauche : $($result.LeftPath)"
$lines += "Droite : $($result.RightPath)"
$lines += ""
$lines += "Nombre de dossiers gauche : $($result.LeftCount)"
$lines += "Nombre de dossiers droite : $($result.RightCount)"
$lines += ""
$lines += "Présents dans les deux :"
if ($result.InBoth.Count -gt 0) { $lines += $result.InBoth } else { $lines += '(aucun)' }
$lines += ""
$lines += "Uniquement dans le dossier gauche :"
if ($result.OnlyInLeft.Count -gt 0) { $lines += $result.OnlyInLeft } else { $lines += '(aucun)' }
$lines += ""
$lines += "Uniquement dans le dossier droit :"
if ($result.OnlyInRight.Count -gt 0) { $lines += $result.OnlyInRight } else { $lines += '(aucun)' }

$lines | Set-Content -Path $reportPath -Encoding UTF8

Write-Host "Rapport écrit : $reportPath" -ForegroundColor Green
$lines | ForEach-Object { Write-Host $_ }
