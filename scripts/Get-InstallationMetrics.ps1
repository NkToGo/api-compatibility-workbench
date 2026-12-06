#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$inventory = & (Join-Path $PSScriptRoot 'Get-InstallationRetentionInventory.ps1') | ConvertFrom-Json
$publications = & (Join-Path $PSScriptRoot 'Get-PublicationActions.ps1') | ConvertFrom-Json
$verificationScopes = @($inventory.scopes | Where-Object store -ceq 'verifications')
$coverageStates = @('SCANNED', 'ABSENT', 'PARTIAL', 'INVALID_STORE')
if ($inventory.formatVersion -ne 1 -or $publications.formatVersion -ne 1 -or
    $verificationScopes.Count -ne 1 -or $verificationScopes[0].coverage -cnotin $coverageStates -or
    $publications.coverage -cnotin $coverageStates) {
    throw 'Unsupported installation metrics source report.'
}

$verification = $verificationScopes[0]
$verificationMarkers = [ordered]@{
    WITH_RESULT_MARKER = 0
    STARTED_WITHOUT_RESULT_MARKER = 0
    REGISTERED_WITHOUT_START_OR_RESULT_MARKER = 0
    REGISTRATION_MARKER_MISSING = 0
}
$cancellationMarkers = 0
foreach ($record in $verification.records) {
    $markers = $record.presentMarkers
    if ($markers -ccontains 'cancel.request') { $cancellationMarkers++ }
    $disposition = if ($markers -cnotcontains 'spec.json') { 'REGISTRATION_MARKER_MISSING' }
        elseif ($markers -ccontains 'result.json') { 'WITH_RESULT_MARKER' }
        elseif ($markers -ccontains 'started.json') { 'STARTED_WITHOUT_RESULT_MARKER' }
        else { 'REGISTERED_WITHOUT_START_OR_RESULT_MARKER' }
    $verificationMarkers[$disposition]++
}

$journalStatuses = [ordered]@{ READABLE = 0; PENDING_WRITE = 0; APPROVAL_UNAVAILABLE = 0; INVALID_JOURNAL = 0 }
$publicationOutcomes = [ordered]@{ NOT_STARTED = 0; NOT_SENT = 0; UNKNOWN = 0; CREATED = 0; RECONCILED = 0 }
$uncertainCreateResponses = 0
$attemptsWithoutCreateResponse = 0
$revocationMarkers = 0
foreach ($operation in $publications.operations) {
    if ($operation.journalStatus -cnotin $journalStatuses.Keys) { throw 'Unsupported publication journal status.' }
    $journalStatuses[$operation.journalStatus]++
    if ($operation.approval.revocationMarkerObserved) { $revocationMarkers++ }
    if ($operation.journalStatus -cne 'READABLE') { continue }
    if ($operation.recordedOutcome -cnotin $publicationOutcomes.Keys) { throw 'Unsupported recorded publication outcome.' }
    $publicationOutcomes[$operation.recordedOutcome]++
    if ($operation.createResponse.outcome -ceq 'UNKNOWN') { $uncertainCreateResponses++ }
    if ($operation.attemptRecordedAt -and $null -eq $operation.createResponse) { $attemptsWithoutCreateResponse++ }
}

[ordered]@{
    formatVersion = 1
    verificationStorage = [ordered]@{
        scannedAtUtc = $inventory.scannedAtUtc
        coverage = $verification.coverage
        observedWorkspaces = $verification.records.Count
        excludedTopLevelEntries = $verification.excludedTopLevelEntries
        observedFiles = $verification.observedFileCount
        observedLogicalBytes = $verification.observedLogicalBytes
        workspaceMarkerCounts = $verificationMarkers
        cancellationMarkers = $cancellationMarkers
    }
    publicationHistory = [ordered]@{
        scannedAtUtc = $publications.scannedAtUtc
        coverage = $publications.coverage
        observedOperations = $publications.operations.Count
        excludedEntries = $publications.excludedEntries
        journalStatusCounts = $journalStatuses
        recordedOutcomeCounts = $publicationOutcomes
        uncertainCreateResponses = $uncertainCreateResponses
        attemptsWithoutCreateResponse = $attemptsWithoutCreateResponse
        approvalRevocationMarkers = $revocationMarkers
    }
} | ConvertTo-Json -Depth 5
