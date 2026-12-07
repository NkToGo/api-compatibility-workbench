#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$variable = 'WORKBENCH_INSTALLATION_STATE_DIRECTORY'
$original = [Environment]::GetEnvironmentVariable($variable)
$fixtureRoot = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ('acw-publication-review-' + [Guid]::NewGuid().ToString('N'))))
$temporary = Join-Path $fixtureRoot 'original installation'
$inventory = Join-Path $PSScriptRoot 'Get-InstallationRetentionInventory.ps1'
$metricsCommand = Join-Path $PSScriptRoot 'Get-InstallationMetrics.ps1'
$alertsCommand = Join-Path $PSScriptRoot 'Get-InstallationAlerts.ps1'
. (Join-Path $PSScriptRoot 'InstallationAlertRules.ps1')
$selectedReview = Join-Path $PSScriptRoot 'Get-VerificationRetentionReview.ps1'
$cleanupPreview = Join-Path $PSScriptRoot 'Get-VerificationCleanupPreview.ps1'
$quarantine = Join-Path $PSScriptRoot 'Set-VerificationQuarantine.ps1'
$backupCommand = Join-Path $PSScriptRoot 'Backup-InstallationState.ps1'
$restoreCommand = Join-Path $PSScriptRoot 'Restore-InstallationState.ps1'
$referenced = 'verification-11111111-1111-1111-1111-111111111111'
$unreferenced = 'verification-22222222-2222-2222-2222-222222222222'
$recent = 'verification-33333333-3333-3333-3333-333333333333'
$interrupted = 'verification-44444444-4444-4444-4444-444444444444'
$missing = 'verification-55555555-5555-5555-5555-555555555555'
$firstOperation = '41111111-1111-1111-1111-111111111111'
$secondOperation = '42222222-2222-2222-2222-222222222222'
$legacyOperation = '43333333-3333-3333-3333-333333333333'

function Assert-Review([bool]$Condition, [string]$Failure) {
    if (-not $Condition) { throw $Failure }
}

function Read-Review {
    return (& $inventory -ReviewAfterDays 30 -CheckPublicationDependencies | ConvertFrom-Json)
}

function Read-Disposition($Report, [string]$VerificationId) {
    return ($Report.scopes[0].records | Where-Object id -CEQ $VerificationId).retentionReview.disposition
}

function Read-SelectedReview([string]$Id) {
    return (& $selectedReview -VerificationId $Id -ReviewAfterDays 30 | ConvertFrom-Json)
}

function Read-CleanupPreview([string]$Id, [int]$Days = 30) {
    return (& $cleanupPreview -VerificationId $Id -ReviewAfterDays $Days | ConvertFrom-Json)
}

function Write-Verification([string]$Id, [datetime]$Modified, [string]$Status = 'COMPLETED') {
    $directory = Join-Path $temporary "verifications/$Id"
    foreach ($name in @('inputs', 'jobs')) {
        [void][IO.Directory]::CreateDirectory((Join-Path $directory $name))
    }
    $spec = Join-Path $directory 'spec.json'
    $registration = [ordered]@{ formatVersion = 1; verificationId = $Id; candidateId = 'retention-fixture'; inputs = @{} }
    [IO.File]::WriteAllText($spec, ($registration | ConvertTo-Json -Compress))
    $receipt = [ordered]@{
        formatVersion = 1
        verificationId = $Id
        candidateId = 'retention-fixture'
        status = $Status
        authority = 'host-recorded-synthetic-service-behavior'
        finishedAt = $Modified.ToString('o')
        authorizationDecision = 'ALLOWED'
        specSha256 = (Get-FileHash -LiteralPath $spec).Hash.ToLowerInvariant()
        jobArtifacts = @{}
    }
    if ($Status -ceq 'COMPLETED') {
        $observations = Join-Path $directory 'observations.json'
        [IO.File]::WriteAllText($observations, '{"baseline":[],"target":[],"candidate":[]}')
        [IO.File]::SetLastWriteTimeUtc($observations, $Modified)
        $receipt.observationsSha256 = (Get-FileHash -LiteralPath $observations).Hash.ToLowerInvariant()
    }
    $resultFile = Join-Path $directory 'result.json'
    [IO.File]::WriteAllText($resultFile, ($receipt | ConvertTo-Json -Compress))
    [IO.File]::SetLastWriteTimeUtc($spec, $Modified)
    [IO.File]::SetLastWriteTimeUtc($resultFile, $Modified)
}

function Write-Approval([string]$Operation, [int]$Version, [string]$ReceiptDigest) {
    $issued = [datetime]::UtcNow.AddDays(-2)
    $base = @{ ref = 'refs/heads/main'; commitSha = 'a' * 40; observedAt = $issued.ToString('o') }
    $head = @{ ref = "refs/heads/workbench/repair-$Operation"; commitSha = 'b' * 40; observedAt = $issued.ToString('o') }
    $approval = @{
        formatVersion = $Version
        permission = 'create-draft-repair-pull-request'
        operationId = $Operation
        bindingIdentity = 'c' * 64
        reviewedBranches = @{ base = $base; head = $head; baseRecheck = $base }
        issuedAt = $issued.ToString('o')
        expiresAt = $issued.AddMinutes(30).ToString('o')
    }
    if ($Version -eq 2) { $approval.verification = @{ verificationId = $referenced; receiptSha256 = $ReceiptDigest } }
    $directory = Join-Path $temporary "repair-publications/$Operation"
    [void][IO.Directory]::CreateDirectory($directory)
    [IO.File]::WriteAllText((Join-Path $directory 'approval.json'), ($approval | ConvertTo-Json -Depth 5))
}

try {
    $old = [datetime]::UtcNow.AddDays(-60)
    Write-Verification $referenced $old
    Write-Verification $unreferenced $old
    Write-Verification $recent ([datetime]::UtcNow.AddDays(-1))
    Write-Verification $interrupted $old 'INTERRUPTED'
    [Environment]::SetEnvironmentVariable($variable, $temporary)
    $rejected = $false
    try { & $inventory -CheckPublicationDependencies | Out-Null }
    catch { $rejected = $_.Exception.Message -ceq 'Checking publication dependencies requires ReviewAfterDays.' }
    Assert-Review $rejected 'Dependencies were checked without a retention age.'

    $report = Read-Review
    Assert-Review ($report.publicationDependencyReview.complete -and
        $report.publicationDependencyReview.scan.coverage -ceq 'ABSENT' -and
        (Read-Disposition $report $unreferenced) -ceq 'REVIEW_AGE_REACHED') 'An absent publication store changed the age review.'
    $metrics = & $metricsCommand | ConvertFrom-Json
    Assert-Review ($metrics.publicationHistory.coverage -ceq 'ABSENT' -and $metrics.publicationHistory.observedOperations -eq 0 -and
        $metrics.verificationStorage.workspaceMarkerCounts.WITH_RESULT_MARKER -eq 4) 'An absent store or interrupted result was miscounted.'
    $clearAlerts = & $alertsCommand | ConvertFrom-Json
    Assert-Review ($LASTEXITCODE -eq 0 -and $clearAlerts.status -ceq 'CLEAR' -and
        $clearAlerts.alertCodes.Count -eq 0) 'An idle installation with an absent publication store raised an alert.'

    $receipt = Join-Path $temporary "verifications/$referenced/result.json"
    $digest = (Get-FileHash -LiteralPath $receipt -Algorithm SHA256).Hash.ToLowerInvariant()
    Write-Approval $firstOperation 2 $digest
    Write-Approval $secondOperation 2 $digest
    $before = Get-ChildItem -LiteralPath $temporary -Recurse -File | Sort-Object FullName | Get-FileHash
    $report = Read-Review
    $referenceReview = ($report.scopes[0].records | Where-Object id -CEQ $referenced).retentionReview
    Assert-Review ($report.publicationDependencyReview.complete -and
        ($referenceReview.publicationOperationIds -join ',') -ceq "$firstOperation,$secondOperation" -and
        $referenceReview.disposition -ceq 'HOLD_PUBLICATION_REFERENCE') 'Exact publication references did not protect the verification.'
    Assert-Review ((Read-Disposition $report $unreferenced) -ceq 'REVIEW_AGE_REACHED' -and
        (Read-Disposition $report $recent) -ceq 'WITHIN_WINDOW') 'An unrelated verification changed disposition.'
    $selected = Read-SelectedReview $unreferenced
    $selectedDigest = (Get-FileHash -LiteralPath (Join-Path $temporary "verifications/$unreferenced/result.json")).Hash.ToLowerInvariant()
    Assert-Review ($selected.disposition -ceq 'REVIEW_REMAINING_DEPENDENCIES' -and
        $selected.ageReview.disposition -ceq 'REVIEW_AGE_REACHED' -and
        $selected.publicationDependenciesComplete -and $selected.record.integrity -ceq 'MATCHED' -and
        $selected.record.receiptSha256 -ceq $selectedDigest) 'The selected review did not identify the exact receipt.'
    Assert-Review ((Read-SelectedReview $referenced).disposition -ceq 'HOLD_PUBLICATION_REFERENCE' -and
        (Read-SelectedReview $recent).disposition -ceq 'WITHIN_WINDOW' -and
        (Read-SelectedReview $missing).disposition -ceq 'MISSING') 'The selected review lost an age, publication or missing-record state.'
    $stopped = Read-SelectedReview $interrupted
    Assert-Review ($stopped.disposition -ceq 'HOLD_RECORDED_OUTCOME' -and $stopped.record.integrity -ceq 'MATCHED' -and
        $stopped.record.outcome.status -ceq 'INTERRUPTED') 'The selected review lost an intact interrupted outcome.'
    $after = Get-ChildItem -LiteralPath $temporary -Recurse -File | Sort-Object FullName | Get-FileHash
    Assert-Review (-not (Compare-Object $before $after -Property Hash,Path)) 'Review changed a retained record.'
    $ageOnly = & $inventory -ReviewAfterDays 30 | ConvertFrom-Json
    Assert-Review ($null -eq $ageOnly.PSObject.Properties['publicationDependencyReview'] -and
        (Read-Disposition $ageOnly $referenced) -ceq 'REVIEW_AGE_REACHED') 'The opt-in changed the age-only report.'

    $preview = Read-CleanupPreview $unreferenced
    Assert-Review ($null -eq $preview.blocker -and $preview.preview.previewSha256 -cmatch '^[0-9a-f]{64}$' -and
        $preview.preview.binding.receiptSha256 -ceq $selectedDigest -and $preview.preview.fileCount -eq 3) 'Expected a receipt-bound cleanup preview.'

    $backupPath = Join-Path $fixtureRoot 'backup'
    $restorePath = Join-Path $fixtureRoot 'restore'
    $backupReceipt = & $backupCommand -BackupDirectory $backupPath | ConvertFrom-Json
    $restored = & $restoreCommand -BackupDirectory $backupPath -RestoreDirectory $restorePath -ManifestSha256 $backupReceipt.manifestSha256 | ConvertFrom-Json
    Assert-Review ($restored.status -ceq 'RESTORED' -and $restored.manifestSha256 -ceq $backupReceipt.manifestSha256 -and
        [Environment]::GetEnvironmentVariable($variable) -ceq $temporary) 'Restore did not retain the verified backup or altered the selected installation.'
    [Environment]::SetEnvironmentVariable($variable, (Join-Path $restorePath 'state'))
    try {
        $restoredReview = Read-SelectedReview $referenced
        $restoredInterrupted = Read-SelectedReview $interrupted
        $restoredPreview = Read-CleanupPreview $unreferenced
        $restoredMetrics = & $metricsCommand | ConvertFrom-Json
        Assert-Review ($restoredReview.disposition -ceq 'HOLD_PUBLICATION_REFERENCE' -and
            $restoredReview.record.receiptSha256 -ceq $digest -and $restoredReview.record.integrity -ceq 'MATCHED' -and
            $restoredReview.publicationDependenciesComplete -and
            ($restoredReview.ageReview.publicationOperationIds -join ',') -ceq "$firstOperation,$secondOperation") 'Restored publication evidence lost its hold or receipt.'
        Assert-Review ($restoredInterrupted.record.outcome.status -ceq 'INTERRUPTED' -and
            $restoredInterrupted.disposition -ceq 'HOLD_RECORDED_OUTCOME' -and
            $restoredMetrics.publicationHistory.recordedOutcomeCounts.NOT_STARTED -eq 2) 'The restore exercise changed a recorded outcome.'
        Assert-Review ($null -eq $restoredPreview.blocker -and
            $restoredPreview.preview.binding.workspaceSha256 -ceq $preview.preview.binding.workspaceSha256 -and
            $restoredPreview.preview.binding.installationSha256 -cne $preview.preview.binding.installationSha256) 'Restore did not preserve the workspace with a new installation identity.'
    } finally { [Environment]::SetEnvironmentVariable($variable, $temporary) }

    Assert-Review ((Read-CleanupPreview $unreferenced).preview.previewSha256 -ceq $preview.preview.previewSha256 -and
        (Read-CleanupPreview $unreferenced 31).preview.previewSha256 -cne $preview.preview.previewSha256) 'Preview identity was unstable or ignored the cutoff.'
    $auxiliary = Join-Path $temporary "verifications/$unreferenced/auxiliary.txt"
    [IO.File]::WriteAllText($auxiliary, 'synthetic additional artifact')
    [IO.File]::SetLastWriteTimeUtc($auxiliary, $old)
    $changedPreview = Read-CleanupPreview $unreferenced
    Assert-Review ($changedPreview.preview.previewSha256 -cne $preview.preview.previewSha256 -and
        $changedPreview.preview.binding.receiptSha256 -ceq $selectedDigest -and $changedPreview.preview.fileCount -eq 4) 'An added artifact did not invalidate the earlier preview.'
    $heldPreview = Read-CleanupPreview $referenced
    Assert-Review ($heldPreview.blocker -ceq 'HOLD_PUBLICATION_REFERENCE' -and $null -eq $heldPreview.preview) 'A referenced record received a cleanup preview.'

    $quarantineArguments = @{
        VerificationId = $unreferenced
        PreviewSha256 = $changedPreview.preview.previewSha256
    }
    $activeWorkspace = Join-Path $temporary "verifications/$unreferenced"
    $beforeMove = Get-ChildItem -LiteralPath $activeWorkspace -Recurse -File | Sort-Object Name | Get-FileHash
    & $quarantine @quarantineArguments -Quarantine -ReviewAfterDays 30 -ReviewedExternalDependencies -WhatIf | Out-Null
    Assert-Review (-not (Test-Path -LiteralPath (Join-Path $temporary 'verification-quarantine'))) 'WhatIf created quarantine state.'
    $stale = & $quarantine -VerificationId $unreferenced -PreviewSha256 $preview.preview.previewSha256 `
        -Quarantine -ReviewAfterDays 30 -ReviewedExternalDependencies | ConvertFrom-Json
    Assert-Review ($stale.status -ceq 'STALE_PREVIEW' -and (Test-Path -LiteralPath $activeWorkspace)) 'A stale preview moved the workspace.'
    $parked = & $quarantine @quarantineArguments -Quarantine -ReviewAfterDays 30 -ReviewedExternalDependencies | ConvertFrom-Json
    Assert-Review ($parked.status -ceq 'QUARANTINED' -and -not (Test-Path -LiteralPath $activeWorkspace)) 'Quarantine did not move the reviewed workspace.'
    Assert-Review ((& $quarantine @quarantineArguments | ConvertFrom-Json).status -ceq 'QUARANTINED') 'The recorded quarantine could not be reopened.'
    $restored = & $quarantine @quarantineArguments -Restore | ConvertFrom-Json
    Assert-Review ($restored.status -ceq 'RESTORED') 'The reviewed workspace could not be restored.'
    $afterMove = Get-ChildItem -LiteralPath $activeWorkspace -Recurse -File | Sort-Object Name | Get-FileHash
    Assert-Review (-not (Compare-Object $beforeMove $afterMove -Property Hash,Path)) 'Quarantine and restore changed the retained files.'

    $purgeId = 'verification-77777777-7777-7777-7777-777777777777'
    Write-Verification $purgeId $old
    $purgePreview = Read-CleanupPreview $purgeId
    $purgeArguments = @{ VerificationId = $purgeId; PreviewSha256 = $purgePreview.preview.previewSha256 }
    $parkedForPurge = & $quarantine @purgeArguments -Quarantine -ReviewAfterDays 30 -ReviewedExternalDependencies | ConvertFrom-Json
    Assert-Review ($parkedForPurge.status -ceq 'QUARANTINED') 'The purge fixture was not quarantined.'
    $denied = $false
    try { & $quarantine @purgeArguments -Purge -ReviewedExternalDependencies -ConfirmPermanentDeletion:$false | Out-Null }
    catch { $denied = $_.Exception.Message -like 'Permanent deletion requires*' }
    Assert-Review $denied 'Permanent deletion accepted a false confirmation.'
    $whatIf = & $quarantine @purgeArguments -Purge -ReviewedExternalDependencies -ConfirmPermanentDeletion -WhatIf | ConvertFrom-Json
    Assert-Review ($whatIf.status -ceq 'QUARANTINED') 'WhatIf started deleting the workspace.'
    $purged = & $quarantine @purgeArguments -Purge -ReviewedExternalDependencies -ConfirmPermanentDeletion | ConvertFrom-Json
    $outcome = & $quarantine @purgeArguments | ConvertFrom-Json
    Assert-Review ($purged.status -ceq 'PURGED' -and $outcome.status -ceq 'PURGED') 'The purge or its retained outcome could not be confirmed.'

    $observationFile = Join-Path $temporary "verifications/$unreferenced/observations.json"
    [IO.File]::AppendAllText($observationFile, ' ')
    [IO.File]::SetLastWriteTimeUtc($observationFile, $old)
    $damaged = Read-SelectedReview $unreferenced
    Assert-Review ($damaged.ageReview.disposition -ceq 'REVIEW_AGE_REACHED' -and
        $damaged.disposition -ceq 'HOLD_VERIFICATION_INTEGRITY' -and $damaged.record.integrity -ceq 'UNCONFIRMED') 'Damaged evidence passed review.'
    Write-Verification $unreferenced $old

    $candidateId = 'candidate-66666666-6666-6666-6666-666666666666'
    $candidate = Join-Path $temporary "subscription-candidates/$candidateId"
    [void][IO.Directory]::CreateDirectory($candidate)
    $registration = Join-Path $candidate 'registration.json'
    [IO.File]::WriteAllText($registration, (ConvertTo-Json @{ candidateId = $candidateId; verificationId = $unreferenced }))
    $linked = Read-SelectedReview $unreferenced
    Assert-Review ($linked.disposition -ceq 'HOLD_WORKFLOW_REFERENCE' -and
        $linked.workflowDependencies.references[0].recordId -ceq $candidateId) 'The selected review ignored a linked repair candidate.'
    $heldMove = & $quarantine @quarantineArguments -Quarantine -ReviewAfterDays 30 -ReviewedExternalDependencies | ConvertFrom-Json
    Assert-Review ($heldMove.status -ceq 'STALE_PREVIEW' -and $heldMove.blocker -ceq 'HOLD_WORKFLOW_REFERENCE') 'Quarantine ignored a newly recorded workflow reference.'
    [IO.File]::WriteAllText($registration, '{}')
    $gap = Read-SelectedReview $unreferenced
    Assert-Review ($gap.disposition -ceq 'HOLD_WORKFLOW_DEPENDENCY_GAP' -and -not $gap.workflowDependencies.complete) 'The selected review ignored malformed workflow metadata.'

    [IO.File]::AppendAllText($receipt, ' ')
    $report = Read-Review
    Assert-Review (-not $report.publicationDependencyReview.complete -and
        $report.publicationDependencyReview.scan.dependencies[0].resolution -ceq 'VERIFICATION_RECEIPT_MISMATCH' -and
        (Read-Disposition $report $referenced) -ceq 'HOLD_PUBLICATION_REFERENCE' -and
        (Read-Disposition $report $unreferenced) -ceq 'HOLD_PUBLICATION_DEPENDENCY_GAP') 'An unconfirmed receipt lost its hold.'
    Write-Verification $referenced $old

    Write-Approval $legacyOperation 1
    $report = Read-Review
    Assert-Review (-not $report.publicationDependencyReview.complete -and
        $report.publicationDependencyReview.scan.dependencies[2].resolution -ceq 'LEGACY_APPROVAL' -and
        (Read-Disposition $report $unreferenced) -ceq 'HOLD_PUBLICATION_DEPENDENCY_GAP') 'An unknown legacy reference lost its hold.'
    Assert-Review ((Read-SelectedReview $unreferenced).disposition -ceq 'HOLD_PUBLICATION_DEPENDENCY_GAP') 'The selected review ignored an unresolved publication.'

    [void][IO.Directory]::CreateDirectory((Join-Path $temporary 'repair-publications/unknown-entry'))
    $report = Read-Review
    Assert-Review (-not $report.publicationDependencyReview.complete -and
        $report.publicationDependencyReview.scan.coverage -ceq 'PARTIAL' -and
        (Read-Disposition $report $unreferenced) -ceq 'HOLD_INVENTORY_GAP') 'A partial inventory produced a review candidate.'
    Assert-Review ((Read-SelectedReview $unreferenced).disposition -ceq 'HOLD_INVENTORY_GAP') 'The selected review ignored inventory coverage.'

    $startedWorkspace = Join-Path $temporary "verifications/$missing"
    $waitingWorkspace = Join-Path $temporary 'verifications/verification-88888888-8888-8888-8888-888888888888'
    $missingRegistration = Join-Path $temporary 'verifications/verification-99999999-9999-9999-9999-999999999999'
    foreach ($workspace in @($startedWorkspace, $waitingWorkspace, $missingRegistration)) {
        [void][IO.Directory]::CreateDirectory($workspace)
    }
    [IO.File]::WriteAllText((Join-Path $startedWorkspace 'spec.json'), '{}')
    [IO.File]::WriteAllText((Join-Path $startedWorkspace 'started.json'), '{}')
    [IO.File]::WriteAllText((Join-Path $startedWorkspace 'cancel.request'), '')
    [IO.File]::WriteAllText((Join-Path $waitingWorkspace 'spec.json'), '{}')
    [IO.File]::WriteAllText((Join-Path $missingRegistration 'result.json'), '{}')
    [void][IO.Directory]::CreateDirectory((Join-Path $temporary 'verifications/PRIVATE_UNKNOWN_ENTRY'))
    [IO.File]::WriteAllText((Join-Path $temporary "repair-publications/$firstOperation/publication-started.json.pending"), '{}')
    [IO.File]::WriteAllText((Join-Path $temporary "repair-publications/$secondOperation/publication-response.json"), 'PRIVATE_INVALID_RESPONSE')
    [IO.File]::WriteAllText((Join-Path $temporary "repair-publications/$legacyOperation/approval.revoked"), '')

    $beforeMetrics = Get-ChildItem -LiteralPath $temporary -Recurse -File | Sort-Object FullName | Get-FileHash
    $metricsJson = & $metricsCommand
    $metrics = $metricsJson | ConvertFrom-Json
    $storage = $metrics.verificationStorage
    $counts = $storage.workspaceMarkerCounts
    Assert-Review ($metrics.formatVersion -eq 1 -and $storage.coverage -ceq 'PARTIAL' -and $storage.observedWorkspaces -eq 7 -and
        $storage.excludedTopLevelEntries -eq 1 -and $storage.observedLogicalBytes -gt 0 -and $storage.cancellationMarkers -eq 1 -and
        $counts.WITH_RESULT_MARKER -eq 4 -and $counts.STARTED_WITHOUT_RESULT_MARKER -eq 1 -and
        $counts.REGISTERED_WITHOUT_START_OR_RESULT_MARKER -eq 1 -and $counts.REGISTRATION_MARKER_MISSING -eq 1) 'Verification metrics lost a marker or coverage gap.'
    $history = $metrics.publicationHistory
    Assert-Review ($history.coverage -ceq 'PARTIAL' -and $history.excludedEntries -eq 1 -and $history.observedOperations -eq 3 -and
        $history.journalStatusCounts.READABLE -eq 1 -and $history.journalStatusCounts.PENDING_WRITE -eq 1 -and
        $history.journalStatusCounts.INVALID_JOURNAL -eq 1 -and $history.recordedOutcomeCounts.NOT_STARTED -eq 1 -and
        $history.recordedOutcomeCounts.UNKNOWN -eq 0 -and $history.approvalRevocationMarkers -eq 1) 'Publication metrics conflated unreadable journals and recorded outcomes.'
    Assert-Review ($metricsJson -cnotmatch "PRIVATE_|$firstOperation|$referenced") 'Metrics disclosed a record ID or content.'

    $limits = @{ VerificationStorageLimitBytes = $storage.observedLogicalBytes; StartedWithoutResultLimit = 1 }
    $alertsJson = & $alertsCommand @limits
    $alertExitCode = $LASTEXITCODE
    $alerts = $alertsJson | ConvertFrom-Json
    $expectedCodes = @('VERIFICATION_SCAN_INCOMPLETE', 'PUBLICATION_SCAN_INCOMPLETE', 'VERIFICATION_REGISTRATION_MISSING',
        'PUBLICATION_JOURNAL_NEEDS_REVIEW', 'VERIFICATION_STORAGE_LIMIT_REACHED', 'VERIFICATION_STARTED_WITHOUT_RESULT_LIMIT_REACHED')
    Assert-Review ($alertExitCode -eq 3 -and $alerts.formatVersion -eq 1 -and $alerts.status -ceq 'ATTENTION_REQUIRED' -and
        ($alerts.alertCodes -join ',') -ceq ($expectedCodes -join ',') -and
        $alerts.metrics.publicationHistory.coverage -ceq 'PARTIAL') 'Alerts lost incomplete scans, journal issues or an inclusive threshold.'
    Assert-Review ($alertsJson -cnotmatch "PRIVATE_|$firstOperation|$referenced") 'Alerts disclosed a record ID or content.'

    $history.uncertainCreateResponses = 1
    $history.recordedOutcomeCounts.NOT_STARTED = 0
    $history.recordedOutcomeCounts.RECONCILED = 1
    $codes = @(Get-InstallationAlertCodes -Metrics $metrics)
    Assert-Review (($codes -join ',') -ceq ($expectedCodes[0..3] -join ',')) 'A reconciled response or an omitted threshold raised an alert.'
    $history.recordedOutcomeCounts.RECONCILED = 0
    $history.recordedOutcomeCounts.UNKNOWN = 1
    $codes = @(Get-InstallationAlertCodes -Metrics $metrics -VerificationStorageLimitBytes ($storage.observedLogicalBytes + 1) -StartedWithoutResultLimit 2)
    Assert-Review (($codes -join ',') -ceq (($expectedCodes[0..3] + 'PUBLICATION_OUTCOME_UNKNOWN') -join ',')) 'An unknown final outcome or an unmet threshold was misclassified.'

    [Environment]::SetEnvironmentVariable($variable, [NullString]::Value)
    $failedAlerts = & $alertsCommand | ConvertFrom-Json
    Assert-Review ($LASTEXITCODE -eq 2 -and $failedAlerts.status -ceq 'SCAN_FAILED' -and
        $failedAlerts.alertCodes.Count -eq 1 -and $failedAlerts.alertCodes[0] -ceq 'METRICS_SCAN_FAILED' -and
        $null -eq $failedAlerts.PSObject.Properties['metrics']) 'An unavailable metrics scan was treated as a measured state.'
    [Environment]::SetEnvironmentVariable($variable, $temporary)
    $afterMetrics = Get-ChildItem -LiteralPath $temporary -Recurse -File | Sort-Object FullName | Get-FileHash
    Assert-Review (-not (Compare-Object $beforeMetrics $afterMetrics -Property Hash,Path)) 'Metrics changed a retained record.'
} finally {
    if ($null -eq $original) { [Environment]::SetEnvironmentVariable($variable, [NullString]::Value) }
    else { [Environment]::SetEnvironmentVariable($variable, $original) }
    if (Test-Path -LiteralPath $fixtureRoot) {
        if ((Resolve-Path -LiteralPath $fixtureRoot).Path -cne $fixtureRoot -or
            (Get-Item -LiteralPath $fixtureRoot).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Unexpected test directory identity.'
        }
        Remove-Item -LiteralPath $fixtureRoot -Recurse -Force
    }
}
'Publication-aware retention, installation restore, metrics and alerts verified against isolated local records.'
# The final probe intentionally returns 2. Report the assertions' outcome to the caller.
exit 0
