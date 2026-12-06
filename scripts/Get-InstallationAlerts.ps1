#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateRange(1, [long]::MaxValue)][long]$VerificationStorageLimitBytes,
    [ValidateRange(1, [int]::MaxValue)][int]$StartedWithoutResultLimit
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'InstallationAlertRules.ps1')
try {
    $metrics = & (Join-Path $PSScriptRoot 'Get-InstallationMetrics.ps1') 2>$null | ConvertFrom-Json
    if ($metrics.formatVersion -ne 1 -or $null -eq $metrics.verificationStorage -or $null -eq $metrics.publicationHistory) {
        throw 'Unsupported installation metrics report.'
    }
    $policy = @{
        VerificationStorageLimitBytes = $VerificationStorageLimitBytes
        StartedWithoutResultLimit = $StartedWithoutResultLimit
    }
    $alertCodes = @(Get-InstallationAlertCodes -Metrics $metrics @policy)
} catch {
    [ordered]@{ formatVersion = 1; status = 'SCAN_FAILED'; alertCodes = @('METRICS_SCAN_FAILED') } | ConvertTo-Json
    exit 2
}

$status = if ($alertCodes.Count) { 'ATTENTION_REQUIRED' } else { 'CLEAR' }
[ordered]@{
    formatVersion = 1
    status = $status
    alertCodes = $alertCodes
    verificationStorageLimitBytes = if ($VerificationStorageLimitBytes) { $VerificationStorageLimitBytes }
    startedWithoutResultLimit = if ($StartedWithoutResultLimit) { $StartedWithoutResultLimit }
    metrics = $metrics
} | ConvertTo-Json -Depth 7
if ($alertCodes.Count) { exit 3 }
exit 0
