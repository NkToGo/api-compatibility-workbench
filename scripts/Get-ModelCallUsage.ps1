#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BrokerDirectory,
    [ValidateNotNullOrEmpty()][string]$RateCard
)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'WorkbenchOperationsClasspath.ps1')
$main = 'io.github.nktogo.apicompatibility.runner.ModelCallUsage'
$classpath = Resolve-WorkbenchOperationsClasspath $root $main
$scanArguments = @($BrokerDirectory)
if ($PSBoundParameters.ContainsKey('RateCard')) { $scanArguments += $RateCard }
& java '-cp' $classpath $main @scanArguments
if ($LASTEXITCODE -ne 0) { throw 'Model usage scan did not complete.' }
