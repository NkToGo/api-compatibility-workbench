#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$fixture = Join-Path ([IO.Path]::GetTempPath()) "workbench-docs-$([guid]::NewGuid())"
$scope = Join-Path $PSScriptRoot 'Get-VerificationScope.ps1'
$verify = Join-Path $PSScriptRoot 'Verify-Documentation.ps1'

function Assert-Scope([string]$Base, [string]$Head, [string]$Expected, [string]$Case) {
    $actual = & $scope -Base $Base -Head $Head
    if ($actual -cne $Expected) { throw "${Case}: expected $Expected, received $actual" }
}

function Assert-InvalidDocument([string]$File, [string]$Content, [string]$Expected) {
    $original = Get-Content -Raw -LiteralPath $File
    try {
        Set-Content -LiteralPath $File -Value $Content
        try { & $verify } catch {
            if ($_.Exception.Message -like "*$Expected*") { return }
            throw
        }
        throw "Expected a documentation failure for $Expected"
    } finally { Set-Content -LiteralPath $File -NoNewline -Value $original }
}

if ($env:GIT_DIR -or $env:GIT_WORK_TREE -or $env:GIT_INDEX_FILE) { throw 'A standalone Git working directory is required.' }
$null = New-Item -ItemType Directory -Path $fixture
Push-Location $fixture
try {
    git init -q
    git config core.autocrlf false
    $empty = git write-tree
    $null = New-Item -ItemType Directory -Path docs
    $intro = @'
# Welcome

[Guide](docs/product.md#details), [directory](docs/) and ![Demo](docs/button.svg)

<picture><source srcset="docs/small.webp 1x, docs/large.jpg 2x"><img src="docs/image.png"></picture>

```text
[Example](missing.md)
```
'@
    Set-Content README.md $intro
    Set-Content CONTRIBUTING.md '# Contributions'
    foreach ($guide in 'product','roadmap','case-gallery','implementation-notes','operator-runbook','installation-state','installation-trial') {
        Set-Content "docs/$guide.md" "# Guide`n`n## Details"
    }
    Set-Content docs/button.svg '<svg xmlns="http://www.w3.org/2000/svg"/>'
    foreach ($asset in 'image.png','large.jpg','small.webp') { Set-Content "docs/$asset" 'fixture' }
    git add -- .
    $docs = git write-tree
    Assert-Scope $empty $docs docs 'all thirteen entries'
    Assert-Scope $docs $empty docs 'removals'
    Assert-Scope $docs $docs full 'empty difference'
    Assert-Scope ('0' * 40) $docs full 'unknown base'

    # Build mixed trees without creating commits or changing the checkout.
    $blob = git hash-object README.md
    foreach ($path in 'backend/App.java','scripts/test.ps1','.github/workflows/ci.yml','cases/demo/README.md',
        'docs/compatibility-contract.md','docs/operations-bundle.md','docs/evaluations/rubric.json',
        'docs/nested/icon.svg','docs/other.md','docs/image.jpeg','docs/ICON.SVG','docs/image.svg.txt','LICENSE','NOTICE') {
        git update-index --add --cacheinfo "100644,$blob,$path"
        $mixed = git write-tree
        Assert-Scope $empty $mixed full $path
        Assert-Scope $mixed $empty full "removed $path"
        git read-tree $docs
    }
    git read-tree $empty
    git update-index --add --cacheinfo "100644,$blob,README.md/script"
    $other = git write-tree
    Assert-Scope $other $docs full 'move into the approved list'
    Assert-Scope $docs $other full 'move out of the approved list'
    git read-tree $docs

    & $verify
    Assert-InvalidDocument README.md 'No heading' 'Missing document title'
    Assert-InvalidDocument README.md ($intro.Replace('product.md','Product.md')) 'Missing local target'
    Assert-InvalidDocument README.md ($intro.Replace('#details','#missing')) 'Missing anchor'
    Assert-InvalidDocument README.md ($intro.Replace('button.svg','missing.svg')) 'Missing local target'
    Assert-InvalidDocument README.md ($intro.Replace('small.webp','missing.webp')) 'Missing local target'
    Assert-InvalidDocument README.md ($intro.Replace('image.png','missing.png')) 'Missing local target'
    Assert-InvalidDocument docs/button.svg '<html/>' 'Expected an SVG'
    Assert-InvalidDocument docs/button.svg '<svg xmlns="http://www.w3.org/2000/svg">' 'Malformed SVG'
    Write-Host 'Documentation and verification scope tests passed.'
} finally {
    Pop-Location
    $item = Get-Item -LiteralPath $fixture
    if ($item.FullName -cne $fixture -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Unexpected documentation test directory.'
    }
    Remove-Item -LiteralPath $fixture -Recurse -Force
}
