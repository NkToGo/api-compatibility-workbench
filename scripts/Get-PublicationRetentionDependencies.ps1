#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
. (Join-Path $PSScriptRoot 'WorkbenchOperationsClasspath.ps1')
if ($null -eq [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')) {
    throw 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY before scanning publication dependencies.'
}
$state = Resolve-WorkbenchInstallationState -WorkbenchRoot $root
$main = 'io.github.nktogo.apicompatibility.github.PublicationRetentionDependencies'
$classpath = Resolve-WorkbenchOperationsClasspath $root $main
& java '-cp' $classpath $main $state
if ($LASTEXITCODE -ne 0) { throw 'Publication dependency scan did not complete.' }
