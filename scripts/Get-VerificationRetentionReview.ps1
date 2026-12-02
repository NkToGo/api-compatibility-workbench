#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ $_ -cmatch '^verification-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z' })]
    [string]$VerificationId,
    [Parameter(Mandatory)]
    [ValidateRange(1, 2147483647)]
    [int]$ReviewAfterDays
)

$ErrorActionPreference = 'Stop'
$inventory = & (Join-Path $PSScriptRoot 'Get-InstallationRetentionInventory.ps1') `
    -ReviewAfterDays $ReviewAfterDays -CheckPublicationDependencies | ConvertFrom-Json
$record = & (Join-Path $PSScriptRoot 'Get-VerificationRetentionRecord.ps1') -VerificationId $VerificationId | ConvertFrom-Json
$workflow = & (Join-Path $PSScriptRoot 'Get-VerificationWorkflowDependencies.ps1') -VerificationId $VerificationId | ConvertFrom-Json
if ($inventory.formatVersion -ne 1 -or $record.formatVersion -ne 1 -or $record.verificationId -cne $VerificationId -or
    $workflow.formatVersion -ne 1 -or $workflow.verificationId -cne $VerificationId) {
    throw 'The verification retention reports could not be combined.'
}

$scope = $inventory.scopes | Where-Object store -CEQ 'verifications'
$selected = $scope.records | Where-Object id -CEQ $VerificationId
$ageReview = $selected.retentionReview
$disposition = if ($null -eq $selected) {
    if ($scope.coverage -cin @('SCANNED', 'ABSENT') -and $record.integrity -ceq 'MISSING') { 'MISSING' }
    else { 'HOLD_INVENTORY_GAP' }
} elseif ($record.integrity -ceq 'MISSING') {
    'HOLD_INVENTORY_GAP'
} elseif ($ageReview.disposition -cne 'REVIEW_AGE_REACHED') {
    $ageReview.disposition
} elseif (-not $inventory.publicationDependencyReview.complete) {
    'HOLD_PUBLICATION_DEPENDENCY_GAP'
} elseif ($record.integrity -cne 'MATCHED') {
    'HOLD_VERIFICATION_INTEGRITY'
} elseif ($record.outcome.status -cne 'COMPLETED' -or $record.outcome.authorizationDecision -cne 'ALLOWED') {
    'HOLD_RECORDED_OUTCOME'
} elseif ($workflow.references.Count -gt 0) {
    'HOLD_WORKFLOW_REFERENCE'
} elseif (-not $workflow.complete) {
    'HOLD_WORKFLOW_DEPENDENCY_GAP'
} else {
    'REVIEW_REMAINING_DEPENDENCIES'
}

[ordered]@{
    formatVersion = 1
    verificationId = $VerificationId
    reviewAfterDays = $ReviewAfterDays
    inventoryScannedAtUtc = $inventory.scannedAtUtc
    inventoryCoverage = $scope.coverage
    publicationDependenciesComplete = $inventory.publicationDependencyReview.complete
    ageReview = $ageReview
    record = $record
    workflowDependencies = $workflow
    disposition = $disposition
} | ConvertTo-Json -Depth 8
