#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$variable = 'WORKBENCH_INSTALLATION_STATE_DIRECTORY'
$original = [Environment]::GetEnvironmentVariable($variable)
$temporary = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ('acw-publication-review-' + [Guid]::NewGuid().ToString('N'))))
$inventory = Join-Path $PSScriptRoot 'Get-InstallationRetentionInventory.ps1'
$referenced = 'verification-11111111-1111-1111-1111-111111111111'
$unreferenced = 'verification-22222222-2222-2222-2222-222222222222'
$recent = 'verification-33333333-3333-3333-3333-333333333333'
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

function Write-Verification([string]$Id, [datetime]$Modified) {
    $directory = Join-Path $temporary "verifications/$Id"
    [void][IO.Directory]::CreateDirectory($directory)
    foreach ($name in @('spec.json', 'result.json')) {
        $file = Join-Path $directory $name
        $content = [ordered]@{ formatVersion = 1; verificationId = $Id } | ConvertTo-Json -Compress
        [IO.File]::WriteAllText($file, $content)
        [IO.File]::SetLastWriteTimeUtc($file, $Modified)
    }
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
    [Environment]::SetEnvironmentVariable($variable, $temporary)
    $rejected = $false
    try { & $inventory -CheckPublicationDependencies | Out-Null }
    catch { $rejected = $_.Exception.Message -ceq 'Checking publication dependencies requires ReviewAfterDays.' }
    Assert-Review $rejected 'Dependencies were checked without a retention age.'

    $report = Read-Review
    Assert-Review ($report.publicationDependencyReview.complete -and
        $report.publicationDependencyReview.scan.coverage -ceq 'ABSENT' -and
        (Read-Disposition $report $unreferenced) -ceq 'REVIEW_AGE_REACHED') 'An absent publication store changed the age review.'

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
    $after = Get-ChildItem -LiteralPath $temporary -Recurse -File | Sort-Object FullName | Get-FileHash
    Assert-Review (-not (Compare-Object $before $after -Property Hash,Path)) 'Review changed a retained record.'
    $ageOnly = & $inventory -ReviewAfterDays 30 | ConvertFrom-Json
    Assert-Review ($null -eq $ageOnly.PSObject.Properties['publicationDependencyReview'] -and
        (Read-Disposition $ageOnly $referenced) -ceq 'REVIEW_AGE_REACHED') 'The opt-in changed the age-only report.'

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

    [void][IO.Directory]::CreateDirectory((Join-Path $temporary 'repair-publications/unknown-entry'))
    $report = Read-Review
    Assert-Review (-not $report.publicationDependencyReview.complete -and
        $report.publicationDependencyReview.scan.coverage -ceq 'PARTIAL' -and
        (Read-Disposition $report $unreferenced) -ceq 'HOLD_INVENTORY_GAP') 'A partial inventory produced a review candidate.'
    'Publication-aware retention review verified against isolated local records.'
} finally {
    if ($null -eq $original) { [Environment]::SetEnvironmentVariable($variable, [NullString]::Value) }
    else { [Environment]::SetEnvironmentVariable($variable, $original) }
    if (Test-Path -LiteralPath $temporary) {
        if ((Resolve-Path -LiteralPath $temporary).Path -cne $temporary -or
            (Get-Item -LiteralPath $temporary).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Unexpected test directory identity.'
        }
        Remove-Item -LiteralPath $temporary -Recurse -Force
    }
}
