#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchInstallationState.ps1')
if ($null -eq [Environment]::GetEnvironmentVariable('WORKBENCH_INSTALLATION_STATE_DIRECTORY')) {
    throw 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY before scanning publication dependencies.'
}
$state = Resolve-WorkbenchInstallationState -WorkbenchRoot $root
$classes = Join-Path $root 'backend/target/classes'
$libraries = Join-Path $root 'backend/target/dependency/*'
if (-not (Test-Path -LiteralPath (Join-Path $classes 'io/github/nktogo/apicompatibility/github/PublicationRetentionDependencies.class'))) {
    throw 'Build the backend before scanning publication dependencies.'
}
$classpath = $classes + [IO.Path]::PathSeparator + $libraries
& java '-cp' $classpath 'io.github.nktogo.apicompatibility.github.PublicationRetentionDependencies' $state
if ($LASTEXITCODE -ne 0) { throw 'Publication dependency scan did not complete.' }
