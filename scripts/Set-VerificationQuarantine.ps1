#requires -Version 7.0
[CmdletBinding(DefaultParameterSetName = 'Inspect', SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ $_ -cmatch '^verification-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z' })]
    [string]$VerificationId,
    [Parameter(Mandatory)]
    [ValidateScript({ $_ -cmatch '^[0-9a-f]{64}\z' })]
    [string]$PreviewSha256,
    [Parameter(Mandatory, ParameterSetName = 'Quarantine')]
    [switch]$Quarantine,
    [Parameter(Mandatory, ParameterSetName = 'Quarantine')]
    [ValidateRange(1, 2147483647)]
    [int]$ReviewAfterDays,
    [Parameter(Mandatory, ParameterSetName = 'Quarantine')]
    [Parameter(Mandatory, ParameterSetName = 'Purge')]
    [switch]$ReviewedExternalDependencies,
    [Parameter(Mandatory, ParameterSetName = 'Restore')]
    [switch]$Restore,
    [Parameter(Mandatory, ParameterSetName = 'Purge')]
    [switch]$Purge,
    [Parameter(Mandatory, ParameterSetName = 'Purge')]
    [switch]$ConfirmPermanentDeletion
)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
if ($null -eq [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')) {
    throw 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY before using verification quarantine.'
}
$state = Resolve-WorkbenchInstallationState -WorkbenchRoot $root
$classes = Join-Path $root 'backend/target/classes'
$libraries = Join-Path $root 'backend/target/dependency/*'
if (-not (Test-Path -LiteralPath (Join-Path $classes 'io/github/nktogo/apicompatibility/runner/VerificationQuarantine.class'))) {
    throw 'Build the backend before using verification quarantine.'
}
$classpath = $classes + [IO.Path]::PathSeparator + $libraries

function Invoke-QuarantineCommand([string]$Mode, [string[]]$BindingArguments = @()) {
    $result = & java '-cp' $classpath 'io.github.nktogo.apicompatibility.runner.VerificationQuarantine' `
        $Mode $state $VerificationId $PreviewSha256 @BindingArguments
    if ($LASTEXITCODE -ne 0) { throw 'Verification quarantine command did not complete.' }
    return ($result | ConvertFrom-Json)
}

$result = Invoke-QuarantineCommand 'status'
if ($Restore -and $result.status -ceq 'QUARANTINED' -and $PSCmdlet.ShouldProcess($VerificationId, 'Restore verification')) {
    $result = Invoke-QuarantineCommand 'restore'
}
if ($Quarantine) {
    if (-not $ReviewedExternalDependencies) { throw 'Review remaining external dependencies before quarantining a verification.' }
    if ($result.status -ceq 'NOT_QUARANTINED' -and $PSCmdlet.ShouldProcess($VerificationId, 'Quarantine verification')) {
        $fresh = & (Join-Path $PSScriptRoot 'Get-VerificationCleanupPreview.ps1') `
            -VerificationId $VerificationId -ReviewAfterDays $ReviewAfterDays | ConvertFrom-Json
        if ($null -ne $fresh.blocker -or $fresh.preview.previewSha256 -cne $PreviewSha256) {
            $result.status = 'STALE_PREVIEW'
            $result | Add-Member -NotePropertyName 'blocker' -NotePropertyValue $fresh.blocker
        } else {
            $binding = $fresh.preview.binding
            $result = Invoke-QuarantineCommand 'quarantine' @($binding.installationSha256, $ReviewAfterDays,
                $binding.receiptSha256, $binding.workspaceSha256)
        }
    }
}
if ($Purge) {
    if (-not $ReviewedExternalDependencies -or -not $ConfirmPermanentDeletion) {
        throw 'Permanent deletion requires external dependency review and explicit confirmation.'
    }
    if ($result.status -cin @('QUARANTINED', 'PURGE_INCOMPLETE') -and
        $PSCmdlet.ShouldProcess($VerificationId, 'Permanently delete quarantined verification')) {
        $result = Invoke-QuarantineCommand 'purge'
    }
}
$result | ConvertTo-Json -Depth 4
