function Get-InstallationAlertCodes {
    param(
        [Parameter(Mandatory)]$Metrics,
        [long]$VerificationStorageLimitBytes,
        [int]$StartedWithoutResultLimit
    )

    $storage = $Metrics.verificationStorage
    $history = $Metrics.publicationHistory
    if ($storage.coverage -cnotin @('SCANNED', 'ABSENT')) { 'VERIFICATION_SCAN_INCOMPLETE' }
    if ($history.coverage -cnotin @('SCANNED', 'ABSENT')) { 'PUBLICATION_SCAN_INCOMPLETE' }
    if ($storage.workspaceMarkerCounts.REGISTRATION_MARKER_MISSING -gt 0) { 'VERIFICATION_REGISTRATION_MISSING' }
    if ($history.observedOperations -gt $history.journalStatusCounts.READABLE) { 'PUBLICATION_JOURNAL_NEEDS_REVIEW' }
    if ($history.recordedOutcomeCounts.UNKNOWN -gt 0) { 'PUBLICATION_OUTCOME_UNKNOWN' }
    if ($VerificationStorageLimitBytes -gt 0 -and $storage.observedLogicalBytes -ge $VerificationStorageLimitBytes) {
        'VERIFICATION_STORAGE_LIMIT_REACHED'
    }
    if ($StartedWithoutResultLimit -gt 0 -and
        $storage.workspaceMarkerCounts.STARTED_WITHOUT_RESULT_MARKER -ge $StartedWithoutResultLimit) {
        'VERIFICATION_STARTED_WITHOUT_RESULT_LIMIT_REACHED'
    }
}
