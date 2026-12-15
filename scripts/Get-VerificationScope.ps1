#requires -Version 7.0
[CmdletBinding()]
param([string]$Base, [string]$Head = 'HEAD')

$ErrorActionPreference = 'Stop'
# A missing push base (for example after a force push) needs full verification.
$PSNativeCommandUseErrorActionPreference = $false

$documents = @(
    'README.md'
    'CONTRIBUTING.md'
    'docs/product.md'
    'docs/roadmap.md'
    'docs/case-gallery.md'
    'docs/implementation-notes.md'
    'docs/operator-runbook.md'
    'docs/installation-state.md'
    'docs/installation-trial.md'
)

$scope = 'full'
if ($Base -cmatch '^[0-9a-f]{40}$' -and $Head -cmatch '^(HEAD|[0-9a-f]{40})$') {
    # Compare push before/after trees or the PR base and checked-out merge.
    # Git quotes paths with control characters. Keep both sides of a move.
    $paths = @(git -c core.quotePath=false diff --name-only --no-renames --ignore-submodules=none $Base $Head -- 2>$null)
    if ($LASTEXITCODE -eq 0 -and $paths.Count -gt 0) {
        $scope = 'docs'
        foreach ($path in $paths) {
            if ($documents.Contains($path) -or $path -cmatch '^docs/[^/]*\.(svg|png|webp|jpg)$') { continue }
            $scope = 'full'
            break
        }
    }
}
$scope
exit 0
