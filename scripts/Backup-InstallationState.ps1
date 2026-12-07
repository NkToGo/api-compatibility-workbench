#requires -Version 7.0
[CmdletBinding(DefaultParameterSetName = 'Create')]
param(
    [Parameter(Mandatory)][string]$BackupDirectory,
    [Parameter(Mandatory, ParameterSetName = 'Verify')]
    [ValidateScript({ $_ -cmatch '^[0-9a-f]{64}\z' })][string]$VerifyManifestSha256
)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchOperationsClasspath.ps1')
if (-not [IO.Path]::IsPathFullyQualified($BackupDirectory) -or ($IsWindows -and $BackupDirectory -match '^[\\/]{2}')) {
    throw 'Select an absolute backup directory on a local filesystem.'
}
if ($IsWindows -and [IO.DriveInfo]::new([IO.Path]::GetPathRoot($BackupDirectory)).DriveType -eq 'Network') {
    throw 'Select an absolute backup directory on a local filesystem.'
}

$main = 'io.github.nktogo.apicompatibility.runner.InstallationStateBackup'
$classpath = Resolve-WorkbenchOperationsClasspath $root $main
if ($PSCmdlet.ParameterSetName -ceq 'Verify') {
    $backupArguments = @('verify', $BackupDirectory, $VerifyManifestSha256)
} else {
    . (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
    if ($null -eq [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')) {
        throw 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY before creating an installation backup.'
    }
    $state = Resolve-WorkbenchInstallationState -WorkbenchRoot $root
    $backupArguments = @('create', $state, $root, $BackupDirectory)
}
& java '-cp' $classpath $main @backupArguments
if ($LASTEXITCODE -ne 0) { throw 'Installation backup operation did not complete.' }
