#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
if ($null -eq [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')) {
    throw 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY before inventorying installation records.'
}
$state = Resolve-WorkbenchInstallationState -WorkbenchRoot $root
$script:remainingEntries = 100000
$limitMessage = 'Installation retention inventory exceeded its scan limits.'

function Use-ScanEntry {
    $script:remainingEntries--
    if ($script:remainingEntries -lt 0) { throw $limitMessage }
}

function Measure-RecordFiles([IO.DirectoryInfo]$Directory, [int]$Depth, [string[]]$MarkerNames, [hashtable]$Totals) {
    if ($Depth -gt 16) { throw $limitMessage }
    if ([IO.File]::GetAttributes($Directory.FullName) -band [IO.FileAttributes]::ReparsePoint) {
        $Totals.excludedLinkedEntries++
        return
    }
    foreach ($entry in $Directory.EnumerateFileSystemInfos()) {
        Use-ScanEntry
        $attributes = [IO.File]::GetAttributes($entry.FullName)
        if ($attributes -band [IO.FileAttributes]::ReparsePoint) {
            $Totals.excludedLinkedEntries++
        } elseif ($attributes -band [IO.FileAttributes]::Directory) {
            Measure-RecordFiles $entry ($Depth + 1) $MarkerNames $Totals
        } else {
            $entry.Refresh()
            $Totals.fileCount++
            $Totals.logicalBytes += $entry.Length
            if ($null -eq $Totals.latestWriteUtc -or $entry.LastWriteTimeUtc -gt $Totals.latestWriteUtc) {
                $Totals.latestWriteUtc = $entry.LastWriteTimeUtc
            }
            if ($Depth -eq 0 -and $MarkerNames -ccontains $entry.Name) { $Totals.presentMarkers.Add($entry.Name) }
        }
    }
}

function Read-RecordScope([string]$Name, [string]$IdPattern, [string[]]$MarkerNames) {
    $path = Join-Path $state $Name
    $scope = [ordered]@{store = $Name; coverage = 'SCANNED'; excludedTopLevelEntries = 0
        observedFileCount = 0L; observedLogicalBytes = 0L; records = @()}
    try {
        $attributes = [IO.File]::GetAttributes($path)
    } catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] {
        $scope.coverage = 'ABSENT'
        return $scope
    }
    if (($attributes -band [IO.FileAttributes]::ReparsePoint) -or -not ($attributes -band [IO.FileAttributes]::Directory)) {
        $scope.coverage = 'INVALID_STORE'
        return $scope
    }

    $records = [Collections.Generic.List[object]]::new()
    foreach ($entry in [IO.DirectoryInfo]::new($path).EnumerateFileSystemInfos()) {
        Use-ScanEntry
        if ($entry.Name -cnotmatch $IdPattern -or
            ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            -not ($entry.Attributes -band [IO.FileAttributes]::Directory)) {
            $scope.excludedTopLevelEntries++
            $scope.coverage = 'PARTIAL'
            continue
        }
        $totals = @{fileCount = 0; logicalBytes = 0L; latestWriteUtc = $null; excludedLinkedEntries = 0
            presentMarkers = [Collections.Generic.List[string]]::new()}
        Measure-RecordFiles $entry 0 $MarkerNames $totals
        if ($totals.excludedLinkedEntries) { $scope.coverage = 'PARTIAL' }
        $scope.observedFileCount += $totals.fileCount
        $scope.observedLogicalBytes += $totals.logicalBytes
        $records.Add([ordered]@{
            id = $entry.Name
            presentMarkers = @($MarkerNames | Where-Object { $totals.presentMarkers.Contains($_) })
            fileCount = $totals.fileCount
            logicalBytes = $totals.logicalBytes
            latestFileWriteUtc = if ($null -ne $totals.latestWriteUtc) { $totals.latestWriteUtc.ToString('o') }
            excludedLinkedEntries = $totals.excludedLinkedEntries
        })
    }
    $scope.records = @($records | Sort-Object { $_.id } -CaseSensitive)
    return $scope
}

$uuid = '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z'
try {
    $scopes = @(
        Read-RecordScope 'verifications' ('\Averification-' + $uuid) @('spec.json', 'started.json', 'result.json', 'cancel.request')
        Read-RecordScope 'repair-publications' ('\A' + $uuid) @('approval.json', 'approval.revoked', 'publication-started.json',
            'publication-response.json', 'publication-recovered.json')
    )
} catch {
    if ($_.Exception.Message -ceq $limitMessage) { throw $limitMessage }
    throw 'Installation retention inventory could not read filesystem metadata. Verify access and retry with writers idle.'
}

[ordered]@{
    formatVersion = 1
    scannedAtUtc = [DateTime]::UtcNow.ToString('o')
    scopes = $scopes
} | ConvertTo-Json -Depth 8
