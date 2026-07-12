function Get-DirectoryInventory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        throw "Dossier introuvable : $Path"
    }

    return @(Get-ChildItem -LiteralPath $Path -Directory | Sort-Object Name)
}

function Compare-DirectoryInventory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$LeftPath,

        [Parameter(Mandatory)]
        [string]$RightPath
    )

    $leftFolders = @(Get-DirectoryInventory -Path $LeftPath)
    $rightFolders = @(Get-DirectoryInventory -Path $RightPath)

    $leftNames = @($leftFolders | ForEach-Object { $_.Name })
    $rightNames = @($rightFolders | ForEach-Object { $_.Name })

    $leftSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $leftNames) {
        [void]$leftSet.Add($name)
    }

    $rightSet = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $rightNames) {
        [void]$rightSet.Add($name)
    }

    $inBoth = @($leftNames | Where-Object { $rightSet.Contains($_) } | Select-Object -Unique | Sort-Object)
    $onlyInLeft = @($leftNames | Where-Object { -not $rightSet.Contains($_) } | Select-Object -Unique | Sort-Object)
    $onlyInRight = @($rightNames | Where-Object { -not $leftSet.Contains($_) } | Select-Object -Unique | Sort-Object)

    [PSCustomObject]@{
        LeftPath = $LeftPath
        RightPath = $RightPath
        LeftCount = $leftNames.Count
        RightCount = $rightNames.Count
        InBoth = $inBoth
        OnlyInLeft = $onlyInLeft
        OnlyInRight = $onlyInRight
    }
}
