#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = (Get-Location).ProviderPath
$files = git -c core.quotepath=false ls-files
if ($LASTEXITCODE -ne 0) { throw 'Cannot list tracked documentation.' }
$tracked = [Collections.Generic.HashSet[string]]::new([string[]]$files, [StringComparer]::Ordinal)
if (-not $tracked.Contains('README.md')) { throw 'Missing root README.md' }
$pages = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
$images = 0
$links = 0

# Read only tracked documents. Never fetch a link or open a path supplied by a link.
foreach ($file in $files) {
    if ($file -notmatch '\.(md|svg)$') { continue }
    $item = Get-Item -LiteralPath $file
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected link at $file" }
    if ($file -match '\.md$') {
        $html = (ConvertFrom-Markdown -LiteralPath $file).Html
        if ($html -notmatch '<h1\b') { throw "Missing document title in $file" }
        $pages.Add($file, $html)
    } else {
        $settings = [Xml.XmlReaderSettings]::new()
        $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
        $reader = [Xml.XmlReader]::Create($item.FullName, $settings)
        try {
            $null = $reader.MoveToContent()
            if (-not $reader.IsStartElement('svg', 'http://www.w3.org/2000/svg')) {
                throw "Expected an SVG document in $file"
            }
            while ($reader.Read()) { }
            $images++
        } catch [Xml.XmlException] {
            throw "Malformed SVG in ${file}: $($_.Exception.Message)"
        } finally { $reader.Dispose() }
    }
}

function Test-LocalReference([string]$Page, [string]$Reference, [switch]$AllowDirectory) {
    $url = [Net.WebUtility]::HtmlDecode($Reference)
    if ($url -match '^(https?://|mailto:|//)') { return }
    if ([string]::IsNullOrWhiteSpace($url)) { throw "Empty link in $Page" }
    $resource, $fragment = $url -split '#', 2
    $path = [Uri]::UnescapeDataString(($resource -split '\?', 2)[0])
    $target = $Page
    if ($path) {
        $directory = if ($path.StartsWith('/')) { $root } else { [IO.Path]::GetDirectoryName("$root/$Page") }
        $absolute = [IO.Path]::GetFullPath($path.TrimStart('/'), $directory)
        $target = [IO.Path]::GetRelativePath($root, $absolute).Replace('\', '/')
    }
    if (-not $tracked.Contains($target)) {
        if ($AllowDirectory) {
            $prefix = $target.TrimEnd('/') + '/'
            if ($target -eq '.' -or $tracked.Where({ $_.StartsWith($prefix, [StringComparison]::Ordinal) }, 'First').Count) { return }
        }
        throw "Missing local target in ${Page}: $url"
    }
    if ($fragment -and $pages.ContainsKey($target)) {
        $id = [Net.WebUtility]::HtmlEncode([Uri]::UnescapeDataString($fragment))
        if (-not $pages[$target].Contains('id="' + $id + '"')) { throw "Missing anchor in ${Page}: $url" }
    }
}

# Inspect rendered links so reference-style links work and fenced examples
# are inert. Include the mobile and desktop sources in HTML picture elements.
$attribute = '(?i)<(?:a|img|source)\b[^>]*?\s(href|src|srcset)\s*=\s*(["''])(.*?)\2'
foreach ($page in $pages.Keys) {
    foreach ($match in [regex]::Matches($pages[$page], $attribute)) {
        $value = $match.Groups[3].Value
        if ($match.Groups[1].Value -eq 'srcset') {
            foreach ($candidate in $value.Split(',')) {
                Test-LocalReference $page ($candidate.Trim() -split '\s+', 2)[0]
            }
        } else { Test-LocalReference $page $value -AllowDirectory:($match.Groups[1].Value -eq 'href') }
        $links++
    }
}
Write-Host "Checked $($pages.Count) Markdown documents, $images SVGs and $links link/image attributes offline."
