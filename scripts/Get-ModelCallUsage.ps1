#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$BrokerDirectory,
    [ValidateNotNullOrEmpty()][string]$RateCard
)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$target = Join-Path $root 'backend/target'
$classes = Join-Path $target 'classes'
if (-not (Test-Path -LiteralPath (Join-Path $classes 'io/github/nktogo/apicompatibility/runner/ModelCallUsage.class'))) {
    throw 'Build the backend before scanning model usage.'
}
$classpath = $classes + [IO.Path]::PathSeparator + (Join-Path $target 'dependency/*')
$scanArguments = @($BrokerDirectory)
if ($PSBoundParameters.ContainsKey('RateCard')) { $scanArguments += $RateCard }
& java '-cp' $classpath 'io.github.nktogo.apicompatibility.runner.ModelCallUsage' @scanArguments
if ($LASTEXITCODE -ne 0) { throw 'Model usage scan did not complete.' }
