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
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
if ($null -eq [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')) {
    throw 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY before previewing verification cleanup.'
}
$state = Resolve-WorkbenchInstallationState -WorkbenchRoot $root
$classes = Join-Path $root 'backend/target/classes'
$libraries = Join-Path $root 'backend/target/dependency/*'
if (-not (Test-Path -LiteralPath (Join-Path $classes 'io/github/nktogo/apicompatibility/runner/VerificationWorkspaceSnapshot.class'))) {
    throw 'Build the backend before previewing verification cleanup.'
}
$classpath = $classes + [IO.Path]::PathSeparator + $libraries

function Read-WorkspaceSnapshot {
    $json = & java '-cp' $classpath 'io.github.nktogo.apicompatibility.runner.VerificationWorkspaceSnapshot' $state $VerificationId
    if ($LASTEXITCODE -ne 0) { throw 'Verification workspace capture did not complete.' }
    $snapshot = $json | ConvertFrom-Json
    if ($snapshot.formatVersion -ne 1 -or $snapshot.verificationId -cne $VerificationId) {
        throw 'Verification workspace capture returned an unexpected identity.'
    }
    return $snapshot
}

$before = Read-WorkspaceSnapshot
$review = & (Join-Path $PSScriptRoot 'Get-VerificationRetentionReview.ps1') `
    -VerificationId $VerificationId -ReviewAfterDays $ReviewAfterDays | ConvertFrom-Json
if ($review.formatVersion -ne 1 -or $review.verificationId -cne $VerificationId) {
    throw 'Verification retention review returned an unexpected identity.'
}
$blocker = $null
$preview = $null
if ($review.disposition -cne 'REVIEW_REMAINING_DEPENDENCIES') {
    $blocker = $review.disposition
} elseif ($before.status -cne 'CAPTURED') {
    $blocker = 'HOLD_WORKSPACE_CAPTURE'
} else {
    $after = Read-WorkspaceSnapshot
    if ($after.status -cne 'CAPTURED' -or $before.workspaceSha256 -cne $after.workspaceSha256 -or
        $before.installationSha256 -cne $after.installationSha256 -or $after.receiptSha256 -cne $review.record.receiptSha256) {
        $blocker = 'HOLD_WORKSPACE_CHANGED'
    } else {
        $binding = [ordered]@{
            formatVersion = 1
            installationSha256 = $after.installationSha256
            verificationId = $VerificationId
            reviewAfterDays = $ReviewAfterDays
            receiptSha256 = $after.receiptSha256
            workspaceSha256 = $after.workspaceSha256
        }
        $hasher = [Security.Cryptography.SHA256]::Create()
        try {
            $encoded = [Text.Encoding]::UTF8.GetBytes(($binding | ConvertTo-Json -Compress))
            $digest = [BitConverter]::ToString($hasher.ComputeHash($encoded)).Replace('-', '').ToLowerInvariant()
        } finally { $hasher.Dispose() }
        $preview = [ordered]@{
            binding = $binding
            previewSha256 = $digest
            fileCount = $after.fileCount
            logicalBytes = $after.logicalBytes
        }
    }
}

[ordered]@{
    formatVersion = 1
    verificationId = $VerificationId
    blocker = $blocker
    workspaceStatus = $before.status
    review = $review
    preview = $preview
} | ConvertTo-Json -Depth 10
