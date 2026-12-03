#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$variable = 'WORKBENCH_INSTALLATION_STATE_DIRECTORY'
$original = [Environment]::GetEnvironmentVariable($variable)
$temporary = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ('acw-retention-' + [Guid]::NewGuid().ToString('N'))))
$alpha = Join-Path $temporary 'alpha'
$beta = Join-Path $temporary 'beta'
$inventory = Join-Path $PSScriptRoot 'Get-InstallationRetentionInventory.ps1'
$firstId = 'verification-11111111-1111-1111-1111-111111111111'
$secondId = 'verification-22222222-2222-2222-2222-222222222222'
$publicationId = '33333333-3333-3333-3333-333333333333'
$links = [Collections.Generic.List[string]]::new()

function Assert-Inventory([bool]$Condition, [string]$Failure) {
    if (-not $Condition) { throw $Failure }
}

function Read-Inventory([string]$State, [int]$ReviewAfterDays, [switch]$IncludeRelatedStores) {
    [Environment]::SetEnvironmentVariable($variable, $State)
    $inventoryArguments = @{ IncludeRelatedStores = $IncludeRelatedStores }
    if ($PSBoundParameters.ContainsKey('ReviewAfterDays')) {
        $inventoryArguments.ReviewAfterDays = $ReviewAfterDays
    }
    return (& $inventory @inventoryArguments | ConvertFrom-Json)
}

function Write-Fixture([string]$Path, [string]$Content, [datetime]$Modified) {
    [IO.File]::WriteAllText($Path, $Content)
    [IO.File]::SetLastWriteTimeUtc($Path, $Modified)
}

function New-FixtureLink([string]$Path, [string]$Target) {
    $kind = if ($IsWindows) { 'Junction' } else { 'SymbolicLink' }
    New-Item -ItemType $kind -Path $Path -Target $Target | Out-Null
    $links.Add($Path)
}

try {
    [void][IO.Directory]::CreateDirectory($alpha)
    [void][IO.Directory]::CreateDirectory($beta)
    [Environment]::SetEnvironmentVariable($variable, [NullString]::Value)
    try { & $inventory | Out-Null; throw 'Inventory used an implicit installation.' }
    catch { Assert-Inventory ($_.Exception.Message -like 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY*') 'Missing configuration was accepted.' }
    $empty = Read-Inventory $alpha
    Assert-Inventory ($empty.scopes.Count -eq 2 -and @($empty.scopes | Where-Object coverage -ceq 'ABSENT').Count -eq 2) 'Empty store coverage differs.'
    Assert-Inventory ($null -eq $empty.PSObject.Properties['reviewAfterDays']) 'Default inventory applied a retention age.'
    Assert-Inventory ($null -eq $empty.PSObject.Properties['relatedStorage']) 'Default inventory scanned additional stores.'
    Assert-Inventory (@([IO.Directory]::EnumerateFileSystemEntries($alpha)).Count -eq 0) 'Inventory created store directories.'

    $older = [datetime]::new(2025, 1, 2, 3, 4, 5, [DateTimeKind]::Utc)
    $newer = $older.AddDays(1)
    $first = Join-Path $alpha "verifications/$firstId"
    $second = Join-Path $alpha "verifications/$secondId"
    $publication = Join-Path $alpha "repair-publications/$publicationId"
    $other = Join-Path $beta "verifications/$firstId"
    foreach ($directory in @((Join-Path $first 'inputs'), $second, $publication, $other)) {
        [void][IO.Directory]::CreateDirectory($directory)
    }
    Write-Fixture (Join-Path $first 'spec.json') 'abc' $older
    Write-Fixture (Join-Path $first 'result.json') 'defg' $older
    Write-Fixture (Join-Path $first 'inputs/SENSITIVE_FILENAME') 'SENSITIVE_CONTENT' $newer
    Write-Fixture (Join-Path $second 'spec.json') 'hi' $older
    Write-Fixture (Join-Path $second 'result.json.pending') 'retry' $older
    Write-Fixture (Join-Path $publication 'publication-response.json') 'record' $older
    Write-Fixture (Join-Path $other 'spec.json') 'different' $older
    [void][IO.Directory]::CreateDirectory((Join-Path $alpha 'verifications/SENSITIVE_UNRECOGNIZED_FOLDER'))
    New-FixtureLink (Join-Path $first 'linked-directory') $other
    New-FixtureLink (Join-Path $beta 'repair-publications') (Join-Path $alpha 'repair-publications')

    $alphaInventory = Read-Inventory $alpha
    $verifications = $alphaInventory.scopes[0]
    Assert-Inventory ($alphaInventory.formatVersion -eq 1 -and $verifications.store -ceq 'verifications' -and
        $verifications.coverage -ceq 'PARTIAL' -and $verifications.excludedTopLevelEntries -eq 1 -and
        $verifications.records.Count -eq 2 -and $verifications.observedFileCount -eq 5 -and
        $verifications.observedLogicalBytes -eq 31) 'Verification coverage differs.'
    $row = $verifications.records[0]
    Assert-Inventory ($row.id -ceq $firstId -and $row.fileCount -eq 3 -and $row.logicalBytes -eq 24 -and
        ([datetime]$row.latestFileWriteUtc).ToUniversalTime() -eq $newer -and $row.excludedLinkedEntries -eq 1 -and
        ($row.presentMarkers -join ',') -ceq 'spec.json,result.json') 'Verification footprint or markers differ.'
    Assert-Inventory ($null -eq $row.PSObject.Properties['retentionReview'] -and
        $null -eq $row.PSObject.Properties['pendingFileCount']) 'Default inventory format changed.'
    $row = $verifications.records[1]
    Assert-Inventory ($row.id -ceq $secondId -and $row.logicalBytes -eq 7 -and @($row.presentMarkers).Count -eq 1 -and
        $row.presentMarkers[0] -ceq 'spec.json') 'Partial write became a result marker.'
    $publicationScope = $alphaInventory.scopes[1]
    Assert-Inventory ($publicationScope.coverage -ceq 'SCANNED' -and $publicationScope.records[0].id -ceq $publicationId -and
        $publicationScope.records[0].presentMarkers[0] -ceq 'publication-response.json') 'Publication footprint differs.'
    Assert-Inventory (($alphaInventory | ConvertTo-Json -Depth 8) -cnotmatch 'SENSITIVE_|linked-directory') 'Inventory disclosed source artifacts or paths.'
    Assert-Inventory (([IO.File]::ReadAllText((Join-Path $first 'inputs/SENSITIVE_FILENAME'))) -ceq 'SENSITIVE_CONTENT') 'Inventory modified an artifact.'

    $betaInventory = Read-Inventory $beta
    Assert-Inventory ($betaInventory.scopes[0].coverage -ceq 'SCANNED' -and $betaInventory.scopes[0].records.Count -eq 1 -and
        $betaInventory.scopes[0].records[0].id -ceq $firstId -and $betaInventory.scopes[0].records[0].logicalBytes -eq 9 -and
        $betaInventory.scopes[1].coverage -ceq 'INVALID_STORE' -and $betaInventory.scopes[1].records.Count -eq 0) 'A second installation reused foreign data.'

    $reviewState = Join-Path $temporary 'review'
    $reviewCases = @(
        @{ Disposition = 'REVIEW_AGE_REACHED'; Age = 30; HasResult = $true }
        @{ Disposition = 'WITHIN_WINDOW'; Age = 29.5; HasResult = $true }
        @{ Disposition = 'HOLD_INCOMPLETE_VERIFICATION'; Age = 60; HasResult = $false }
        @{ Disposition = 'HOLD_PENDING_WRITE'; Age = 60; HasResult = $true; Pending = $true }
        @{ Disposition = 'HOLD_FUTURE_TIMESTAMP'; Age = -2; HasResult = $true }
    )
    $now = [datetime]::UtcNow
    for ($caseIndex = 0; $caseIndex -lt $reviewCases.Count; $caseIndex++) {
        $case = $reviewCases[$caseIndex]
        $case.id = 'verification-44444444-4444-4444-4444-{0:000000000000}' -f $caseIndex
        $recordDirectory = Join-Path $reviewState ('verifications/' + $case.id)
        [void][IO.Directory]::CreateDirectory($recordDirectory)
        $modified = $now.AddDays(-$case.Age)
        Write-Fixture (Join-Path $recordDirectory 'spec.json') '{}' $modified
        if ($case.HasResult) { Write-Fixture (Join-Path $recordDirectory 'result.json') '{}' $modified }
        if ($case.Pending) {
            $nested = Join-Path $recordDirectory 'jobs'
            [void][IO.Directory]::CreateDirectory($nested)
            Write-Fixture (Join-Path $nested 'record.json.pending') 'synthetic' $modified
        }
    }
    $history = Join-Path $reviewState "repair-publications/$publicationId"
    [void][IO.Directory]::CreateDirectory($history)
    $emptyId = 'verification-55555555-5555-5555-5555-555555555555'
    [void][IO.Directory]::CreateDirectory((Join-Path $reviewState "verifications/$emptyId"))
    Write-Fixture (Join-Path $history 'publication-started.json') '{}' $now.AddDays(-90)
    $reviewInventory = Read-Inventory $reviewState -ReviewAfterDays 30
    Assert-Inventory ($reviewInventory.reviewAfterDays -eq 30 -and $reviewInventory.scopes[0].coverage -ceq 'SCANNED') 'Retention review scope or cutoff differs.'
    foreach ($case in $reviewCases) {
        $row = $reviewInventory.scopes[0].records | Where-Object id -ceq $case.id
        Assert-Inventory ($row.retentionReview.disposition -ceq $case.Disposition) ('Wrong review disposition for ' + $case.Disposition)
    }
    Assert-Inventory ($reviewInventory.scopes[0].records[0].retentionReview.ageDays -eq 30 -and
        $reviewInventory.scopes[0].records[1].retentionReview.ageDays -eq 29 -and
        $null -eq $reviewInventory.scopes[0].records[4].retentionReview.ageDays -and
        $reviewInventory.scopes[0].records[3].pendingFileCount -eq 1) 'Age or pending-write observations differ.'
    $emptyRow = $reviewInventory.scopes[0].records | Where-Object id -ceq $emptyId
    Assert-Inventory ($emptyRow.retentionReview.disposition -ceq 'HOLD_INCOMPLETE_VERIFICATION' -and
        $null -eq $emptyRow.retentionReview.ageDays) 'An empty verification acquired an age or a review recommendation.'
    Assert-Inventory ($reviewInventory.scopes[1].records[0].retentionReview.disposition -ceq 'HOLD_PUBLICATION_HISTORY') 'Old publication history was surfaced for retention review.'
    [void][IO.Directory]::CreateDirectory((Join-Path $reviewState 'repair-publications/unknown-operation'))
    $partialReview = Read-Inventory $reviewState -ReviewAfterDays 30
    Assert-Inventory (@($partialReview.scopes[0].records | Where-Object { $_.retentionReview.disposition -cne 'HOLD_INVENTORY_GAP' }).Count -eq 0) 'An incomplete publication scan did not hold verification review.'
    try { & $inventory -ReviewAfterDays 0 | Out-Null; throw 'A zero-day cutoff was accepted.' }
    catch { Assert-Inventory ($_.FullyQualifiedErrorId -like 'ParameterArgumentValidationError*') 'Wrong error for a zero-day cutoff.' }

    $extendedState = Join-Path $temporary 'extended'
    $verification = Join-Path $extendedState "verifications/$firstId"
    $quarantine = Join-Path $extendedState "verification-quarantine/$secondId"
    $operation = Join-Path $quarantine ('a' * 64)
    $parked = Join-Path $operation 'workspace'
    $candidate = Join-Path $extendedState 'subscription-candidates/candidate-33333333-3333-3333-3333-333333333333'
    $evaluation = Join-Path $extendedState 'missing-evidence-evaluations/evaluation-55555555-5555-5555-5555-555555555555'
    foreach ($directory in @($verification, $parked, $candidate, $evaluation)) {
        [void][IO.Directory]::CreateDirectory($directory)
    }
    Write-Fixture (Join-Path $verification 'spec.json') '{}' $older
    Write-Fixture (Join-Path $verification 'result.json') '{}' $older
    Write-Fixture (Join-Path $operation 'intent.json') 'intent' $older
    Write-Fixture (Join-Path $parked 'SENSITIVE_PARKED_FILE') 'synthetic contents' $newer
    Write-Fixture (Join-Path $candidate 'registration.json') 'fixture' $older
    Write-Fixture (Join-Path $evaluation 'suite.json') 'fixture' $older
    $deepParked = $parked
    for ($depth = 0; $depth -lt 15; $depth++) { $deepParked = Join-Path $deepParked 'nested' }
    [void][IO.Directory]::CreateDirectory($deepParked)
    Write-Fixture (Join-Path $deepParked 'retained.txt') 'deep' $older
    $extended = Read-Inventory $extendedState -ReviewAfterDays 30 -IncludeRelatedStores
    $related = $extended.relatedStorage
    Assert-Inventory ($extended.scopes.Count -eq 2 -and $related.scopes.Count -eq 7 -and $related.complete -and
        $related.unclassifiedTopLevelEntries -eq 0) 'Related inventory coverage or scope differs.'
    $parkedRows = ($related.scopes | Where-Object store -ceq 'verification-quarantine').records
    Assert-Inventory ($parkedRows.Count -eq 1 -and $parkedRows[0].id -ceq $secondId -and $parkedRows[0].fileCount -eq 3 -and
        $parkedRows[0].logicalBytes -eq 28 -and $null -eq $parkedRows[0].PSObject.Properties['retentionReview']) 'Quarantine history footprint or review boundary differs.'
    Assert-Inventory (($related.scopes | Where-Object store -ceq 'subscription-candidates').observedLogicalBytes -eq 7 -and
        ($related.scopes | Where-Object store -ceq 'missing-evidence-evaluations').records[0].presentMarkers[0] -ceq 'suite.json') 'Workflow metadata was missed.'

    [void][IO.Directory]::CreateDirectory((Join-Path $extendedState 'SENSITIVE_UNCLASSIFIED_STORE'))
    New-FixtureLink (Join-Path $extendedState 'repair-evaluations') $other
    New-FixtureLink (Join-Path $parked 'SENSITIVE_LINKED_STORE') $other
    $extended = Read-Inventory $extendedState -ReviewAfterDays 30 -IncludeRelatedStores
    $related = $extended.relatedStorage
    $quarantineScope = $related.scopes | Where-Object store -ceq 'verification-quarantine'
    Assert-Inventory (-not $related.complete -and $related.unclassifiedTopLevelEntries -eq 1 -and
        $quarantineScope.coverage -ceq 'PARTIAL' -and $quarantineScope.observedLogicalBytes -eq 28 -and
        ($related.scopes | Where-Object store -ceq 'repair-evaluations').coverage -ceq 'INVALID_STORE') 'Coverage concealed unknown or linked entries.'
    Assert-Inventory ($extended.scopes[0].records[0].retentionReview.disposition -ceq 'REVIEW_AGE_REACHED') 'The related view changed verification age rules.'
    Assert-Inventory (($extended | ConvertTo-Json -Depth 8) -cnotmatch 'SENSITIVE_|synthetic contents') 'Related inventory disclosed names or contents.'

    $deep = $other
    for ($depth = 0; $depth -lt 17; $depth++) { $deep = Join-Path $deep 'nested' }
    [void][IO.Directory]::CreateDirectory($deep)
    try { Read-Inventory $beta | Out-Null; throw 'Over-depth inventory was accepted.' }
    catch { Assert-Inventory ($_.Exception.Message -ceq 'Installation retention inventory exceeded its scan limits.') 'Wrong scan-limit failure.' }
    Write-Output 'Installation retention inventory and age review checked with isolated stores and metadata-only output.'
} finally {
    if ($null -eq $original) { [Environment]::SetEnvironmentVariable($variable, [NullString]::Value) }
    else { [Environment]::SetEnvironmentVariable($variable, $original) }
    if (Test-Path -LiteralPath $temporary) {
        if ((Resolve-Path -LiteralPath $temporary).Path -cne $temporary -or
            (Get-Item -LiteralPath $temporary).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Unexpected test directory identity.'
        }
        foreach ($link in $links) { [IO.Directory]::Delete($link) }
        Remove-Item -LiteralPath $temporary -Recurse -Force
    }
}
