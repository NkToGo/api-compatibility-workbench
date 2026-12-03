#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateRange(1, 2147483647)][int]$ReviewAfterDays,
    [switch]$CheckPublicationDependencies,
    [switch]$IncludeRelatedStores
)

$ErrorActionPreference = 'Stop'
$reviewRequested = $PSBoundParameters.ContainsKey('ReviewAfterDays')
if ($CheckPublicationDependencies -and -not $reviewRequested) {
    throw 'Checking publication dependencies requires ReviewAfterDays.'
}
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

function Measure-RecordFiles([IO.DirectoryInfo]$Directory, [int]$Depth, [int]$MaxDepth, [string[]]$MarkerNames, [hashtable]$Totals) {
    if ($Depth -gt $MaxDepth) { throw $limitMessage }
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
            Measure-RecordFiles $entry ($Depth + 1) $MaxDepth $MarkerNames $Totals
        } else {
            $entry.Refresh()
            $Totals.fileCount++
            $Totals.logicalBytes += $entry.Length
            if ($null -eq $Totals.latestWriteUtc -or $entry.LastWriteTimeUtc -gt $Totals.latestWriteUtc) {
                $Totals.latestWriteUtc = $entry.LastWriteTimeUtc
            }
            if ($Depth -eq 0 -and $MarkerNames -ccontains $entry.Name) { $Totals.presentMarkers.Add($entry.Name) }
            if ($reviewRequested -and $entry.Name.EndsWith('.pending', [StringComparison]::OrdinalIgnoreCase)) {
                $Totals.pendingFileCount++
            }
        }
    }
}

function Read-RecordScope([string]$Name, [string]$IdPattern, [string[]]$MarkerNames, [int]$MaxDepth = 16) {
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
        $totals = @{fileCount = 0; logicalBytes = 0L; latestWriteUtc = $null; excludedLinkedEntries = 0; pendingFileCount = 0
            presentMarkers = [Collections.Generic.List[string]]::new()}
        Measure-RecordFiles $entry 0 $MaxDepth $MarkerNames $totals
        if ($totals.excludedLinkedEntries) { $scope.coverage = 'PARTIAL' }
        $scope.observedFileCount += $totals.fileCount
        $scope.observedLogicalBytes += $totals.logicalBytes
        $record = [ordered]@{
            id = $entry.Name
            presentMarkers = @($MarkerNames | Where-Object { $totals.presentMarkers.Contains($_) })
            fileCount = $totals.fileCount
            logicalBytes = $totals.logicalBytes
            latestFileWriteUtc = if ($null -ne $totals.latestWriteUtc) { $totals.latestWriteUtc.ToString('o') }
            excludedLinkedEntries = $totals.excludedLinkedEntries
        }
        if ($reviewRequested) { $record.pendingFileCount = $totals.pendingFileCount }
        $records.Add($record)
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
    if ($IncludeRelatedStores) {
        $evaluationId = '\Aevaluation-' + $uuid
        $related = @(
            # The preview digest and workspace add two levels to a quarantined verification.
            Read-RecordScope 'verification-quarantine' ('\Averification-' + $uuid) @('owner.lock') 18
            Read-RecordScope 'subscription-investigations' ('\Asubscription-investigation-' + $uuid) @('registration.json')
            Read-RecordScope 'subscription-candidates' ('\Acandidate-' + $uuid) @('registration.json', 'result.json')
            Read-RecordScope 'customer-repair-evaluations' $evaluationId @('suite.json', 'started.json', 'result.json')
            Read-RecordScope 'repair-evaluations' $evaluationId @('suite.json', 'started.json', 'result.json')
            Read-RecordScope 'subscription-investigation-repair-evaluations' $evaluationId @('suite.json', 'started.json', 'result.json')
            Read-RecordScope 'missing-evidence-evaluations' $evaluationId @('suite.json', 'started.json', 'result.json')
        )
        $coveredNames = ($scopes + $related).store
        $unclassified = 0
        foreach ($entry in [IO.DirectoryInfo]::new($state).EnumerateFileSystemInfos()) {
            Use-ScanEntry
            if ($coveredNames -cnotcontains $entry.Name) { $unclassified++ }
        }
    }
} catch {
    if ($_.Exception.Message -ceq $limitMessage) { throw $limitMessage }
    throw 'Installation retention inventory could not read filesystem metadata. Verify access and retry with writers idle.'
}

$scannedAt = [DateTime]::UtcNow
$report = [ordered]@{
    formatVersion = 1
    scannedAtUtc = $scannedAt.ToString('o')
    scopes = $scopes
}
if ($IncludeRelatedStores) {
    $report.relatedStorage = [ordered]@{
        unclassifiedTopLevelEntries = $unclassified
        complete = $unclassified -eq 0 -and @($scopes + $related | Where-Object { $_.coverage -cin @('PARTIAL', 'INVALID_STORE') }).Count -eq 0
        scopes = $related
    }
}
if ($reviewRequested) {
    $report.reviewAfterDays = $ReviewAfterDays
    $scanHasGaps = @($scopes | Where-Object { $_.coverage -cin @('PARTIAL', 'INVALID_STORE') }).Count -gt 0
    $dependencyGap = $false
    $references = @{}
    if ($CheckPublicationDependencies) {
        $scan = & (Join-Path $PSScriptRoot 'Get-PublicationRetentionDependencies.ps1') | ConvertFrom-Json
        if ($scan.formatVersion -ne 1) { throw 'Unsupported publication dependency report format.' }
        $verificationScope, $publicationScope = $scopes
        $inventoryMatches = $publicationScope.coverage -ceq $scan.coverage -and
            ($publicationScope.records.id -join ',') -ceq ($scan.dependencies.operationId -join ',')
        $observedReceipts = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach ($record in $verificationScope.records) {
            if ($record.presentMarkers -ccontains 'result.json') { [void]$observedReceipts.Add($record.id) }
        }
        $dependencyGap = -not $inventoryMatches -or $scan.coverage -cnotin @('SCANNED', 'ABSENT')
        foreach ($dependency in $scan.dependencies) {
            if ($dependency.resolution -cne 'REFERENCED' -or -not $observedReceipts.Contains($dependency.verificationId)) {
                $dependencyGap = $true
            }
            if ($null -ne $dependency.verificationId) {
                if (-not $references.ContainsKey($dependency.verificationId)) {
                    $references[$dependency.verificationId] = [Collections.Generic.List[string]]::new()
                }
                $references[$dependency.verificationId].Add($dependency.operationId)
            }
        }
        $report.publicationDependencyReview = [ordered]@{
            inventoryMatches = $inventoryMatches
            complete = -not ($scanHasGaps -or $dependencyGap)
            scan = $scan
        }
    }
    foreach ($scope in $scopes) {
        foreach ($record in $scope.records) {
            $ageDays = if ($null -ne $record.latestFileWriteUtc) {
                $lastWrite = [DateTime]::ParseExact($record.latestFileWriteUtc, 'o',
                    [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind)
                [int][Math]::Floor(($scannedAt - $lastWrite).TotalDays)
            }
            $disposition = if ($scope.store -ceq 'repair-publications') { 'HOLD_PUBLICATION_HISTORY' }
            elseif ($scanHasGaps) { 'HOLD_INVENTORY_GAP' }
            elseif ($references.ContainsKey($record.id)) { 'HOLD_PUBLICATION_REFERENCE' }
            elseif ($dependencyGap) { 'HOLD_PUBLICATION_DEPENDENCY_GAP' }
            elseif ($record.pendingFileCount -gt 0) { 'HOLD_PENDING_WRITE' }
            elseif ($record.presentMarkers -cnotcontains 'spec.json' -or $record.presentMarkers -cnotcontains 'result.json') {
                'HOLD_INCOMPLETE_VERIFICATION'
            } elseif ($ageDays -lt 0) { 'HOLD_FUTURE_TIMESTAMP' }
            elseif ($ageDays -ge $ReviewAfterDays) { 'REVIEW_AGE_REACHED' }
            else { 'WITHIN_WINDOW' }
            $record.retentionReview = [ordered]@{
                ageDays = if ($null -ne $ageDays -and $ageDays -ge 0) { $ageDays }
                disposition = $disposition
            }
            if ($CheckPublicationDependencies -and $scope.store -ceq 'verifications') {
                $record.retentionReview.publicationOperationIds = @($references[$record.id] | Where-Object { $null -ne $_ })
            }
        }
    }
}
$report | ConvertTo-Json -Depth 8
