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
. (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
Assert-WorkbenchLocalPath $BackupDirectory

$main = 'io.github.nktogo.apicompatibility.runner.InstallationStateBackup'
$classpath = Resolve-WorkbenchOperationsClasspath $root $main
if ($PSCmdlet.ParameterSetName -ceq 'Verify') {
    $backupArguments = @('verify', $BackupDirectory, $VerifyManifestSha256)
} else {
    if ($null -eq [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')) {
        throw 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY before creating an installation backup.'
    }
    $state = Resolve-WorkbenchInstallationState -WorkbenchRoot $root
    $backupArguments = @('create', $state, $root, $BackupDirectory)
}
& java '-cp' $classpath $main @backupArguments
if ($LASTEXITCODE -ne 0) { throw 'Installation backup operation did not complete.' }
