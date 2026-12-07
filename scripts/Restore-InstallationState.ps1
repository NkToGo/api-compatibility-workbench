#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BackupDirectory,
    [Parameter(Mandatory)][string]$RestoreDirectory,
    [Parameter(Mandatory)][ValidateScript({ $_ -cmatch '^[0-9a-f]{64}\z' })][string]$ManifestSha256
)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchOperationsClasspath.ps1')
. (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
Assert-WorkbenchLocalPath $BackupDirectory
Assert-WorkbenchLocalPath $RestoreDirectory
$configured = [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')
if ($null -ne $configured) { Assert-WorkbenchLocalPath $configured }

$main = 'io.github.nktogo.apicompatibility.runner.InstallationStateBackup'
$classpath = Resolve-WorkbenchOperationsClasspath $root $main
& java '-cp' $classpath $main restore $BackupDirectory $root $RestoreDirectory $ManifestSha256
if ($LASTEXITCODE -ne 0) { throw 'Installation restore did not complete.' }
