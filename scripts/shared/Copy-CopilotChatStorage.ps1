param(
    [Parameter(Mandatory=$true)]
    [string]$SourceWorkspace,

    [Parameter(Mandatory=$true)]
    [string]$TargetWorkspace,

    [switch]$DryRun,

    [switch]$NoGlobalCopy
)

$appData = Join-Path $env:APPDATA 'Code\User'
$workspaceStorageRoot = Join-Path $appData 'workspaceStorage'
# Global storage is shared by all workspaces and is not copied by this script.

function Ensure-Directory {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}

function Get-WorkspaceUuidFromPath {
    param(
        [string]$WorkspacePath
    )

    # Accept raw UUID if provided
    if ($WorkspacePath -match '^[0-9a-f]{32}$') {
        return $WorkspacePath
    }

    $candidateFolders = Get-ChildItem -Path $workspaceStorageRoot -Directory
    foreach ($folder in $candidateFolders) {
        $workspaceFile = Join-Path $folder.FullName 'workspace.json'
        if (-not (Test-Path $workspaceFile)) { continue }

        try {
            $json = Get-Content -Raw -Path $workspaceFile | ConvertFrom-Json
        } catch {
            continue
        }

        if ($null -eq $json.workspace) { continue }

        $normalized = [System.Uri]::UnescapeDataString($json.workspace)
        $workspacePathNormalized = $WorkspacePath.Replace('\\','/').Replace('\','/')
        if ($normalized -like "*${workspacePathNormalized}*" -or $normalized -eq $workspacePathNormalized) {
            return $folder.Name
        }
    }

    throw "Impossible de trouver un UUID de workspace pour '$WorkspacePath'. Spécifie un chemin exact ou un UUID valide."
}

function Copy-StorageFolder {
    param(
        [string]$Source,
        [string]$Destination
    )

    if (-not (Test-Path $Source)) {
        Write-Warning "Source absente : $Source"
        return
    }

    if ($DryRun) {
        Write-Host "[DryRun] Would copy from $Source to $Destination"
        return
    }

    Ensure-Directory -Path $Destination
    Get-ChildItem -Path $Source -Force | ForEach-Object {
        $destPath = Join-Path $Destination $_.Name
        if ($_.PSIsContainer) {
            Copy-Item -Path $_.FullName -Destination $destPath -Recurse -Force
        } else {
            Copy-Item -Path $_.FullName -Destination $destPath -Force
        }
    }
}

function Backup-ExistingWorkspaceData {
    param(
        [string]$TargetStorageRoot
    )

    $backupRoot = Join-Path $TargetStorageRoot 'chat'
    Ensure-Directory -Path $backupRoot

    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backupPath = Join-Path $backupRoot $timestamp
    Ensure-Directory -Path $backupPath

    $itemsToBackup = @(
        @{ Name = 'chatSessions'; IsContainer = $true },
        @{ Name = 'chatEditingSessions'; IsContainer = $true },
        @{ Name = 'GitHub.copilot-chat'; IsContainer = $true },
        @{ Name = 'state.vscdb'; IsContainer = $false }
    )

    foreach ($item in $itemsToBackup) {
        $sourceItem = Join-Path $TargetStorageRoot $item.Name
        if (-not (Test-Path $sourceItem)) {
            continue
        }

        $destinationItem = Join-Path $backupPath $item.Name
        if ($item.IsContainer) {
            Copy-Item -Path $sourceItem -Destination $destinationItem -Recurse -Force
        } else {
            Copy-Item -Path $sourceItem -Destination $destinationItem -Force
        }
    }

    return $backupPath
}

$sourceUuid = Get-WorkspaceUuidFromPath -WorkspacePath $SourceWorkspace
$targetUuid = Get-WorkspaceUuidFromPath -WorkspacePath $TargetWorkspace

if ($sourceUuid -eq $targetUuid) {
    throw "Source et cible semblent être le même workspace UUID ($sourceUuid). Vérifie les chemins fournis."
}

$sourceWorkspaceStorage = Join-Path $workspaceStorageRoot $sourceUuid
$targetWorkspaceStorage = Join-Path $workspaceStorageRoot $targetUuid

Write-Host "Using source workspace UUID: $sourceUuid"
Write-Host "Using target workspace UUID: $targetUuid"

if (-not $DryRun) {
    $backupPath = Backup-ExistingWorkspaceData -TargetStorageRoot $targetWorkspaceStorage
    Write-Host "Backup created at $backupPath" -ForegroundColor Yellow
}

$foldersToCopy = @('chatSessions', 'chatEditingSessions', 'GitHub.copilot-chat')

foreach ($folder in $foldersToCopy) {
    $sourcePath = Join-Path $sourceWorkspaceStorage $folder
    $targetPath = Join-Path $targetWorkspaceStorage $folder
    Write-Host "Copying $folder from $sourceWorkspaceStorage to $targetWorkspaceStorage"
    Copy-StorageFolder -Source $sourcePath -Destination $targetPath
}

$stateFileName = 'state.vscdb'
$sourceStateFile = Join-Path $sourceWorkspaceStorage $stateFileName
$targetStateFile = Join-Path $targetWorkspaceStorage $stateFileName
if ($DryRun) {
    if (Test-Path $sourceStateFile) {
        Write-Host "[DryRun] Would copy $stateFileName from $sourceWorkspaceStorage to $targetWorkspaceStorage"
    } else {
        Write-Warning "Source $stateFileName absent : $sourceStateFile"
    }
} else {
    if (Test-Path $sourceStateFile) {
        Write-Host "Copying $stateFileName from $sourceWorkspaceStorage to $targetWorkspaceStorage"
        Copy-Item -Path $sourceStateFile -Destination $targetStateFile -Force
    } else {
        Write-Warning "Source $stateFileName absent : $sourceStateFile"
    }
}

Write-Host "Copy complete. Restart VS Code after running this script." -ForegroundColor Green