#requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutputPath)

$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))

function Assert-PhysicalDirectory([string]$Path) {
    for ($directory = [IO.DirectoryInfo]::new($Path); $null -ne $directory; $directory = $directory.Parent) {
        if (-not $directory.Exists -or ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'The bundle requires existing physical source and output directories.'
        }
    }
}

if (-not [IO.Path]::IsPathFullyQualified($OutputPath) -or [IO.Path]::GetExtension($OutputPath) -cne '.zip') {
    throw 'Select an absolute output path ending in .zip.'
}
$archivePath = [IO.Path]::GetFullPath($OutputPath)
$parent = [IO.Path]::GetDirectoryName($archivePath)
Assert-PhysicalDirectory $parent
if (Test-Path -LiteralPath $archivePath) { throw 'The requested bundle path already exists.' }

[xml]$pom = Get-Content -LiteralPath (Join-Path $root 'backend/pom.xml') -Raw
$version = [string]$pom.project.version
if ($version -cnotmatch '^[0-9][0-9A-Za-z.-]{0,62}\z') { throw 'The backend version is unavailable.' }
$dependencies = Join-Path $root 'backend/target/dependency'
Assert-PhysicalDirectory $dependencies
$runtimeJars = @(Get-ChildItem -LiteralPath $dependencies -File -Filter '*.jar')
$gson = @($runtimeJars | Where-Object Name -cmatch '^gson-[0-9][0-9A-Za-z.-]*\.jar\z')
$annotations = @($runtimeJars | Where-Object Name -cmatch '^error_prone_annotations-[0-9][0-9A-Za-z.-]*\.jar\z')
if ($runtimeJars.Count -ne 2 -or $gson.Count -ne 1 -or $annotations.Count -ne 1) {
    throw 'Build the backend from a clean target directory with the supported runtime dependencies.'
}

$files = [ordered]@{
    'LICENSE' = 'LICENSE'
    'NOTICE' = 'NOTICE'
    'README.md' = 'docs/operations-bundle.md'
    'lib/workbench.jar' = "backend/target/api-compatibility-backend-$version.jar"
}
foreach ($jar in @($gson[0], $annotations[0])) {
    $files['lib/' + $jar.Name] = 'backend/target/dependency/' + $jar.Name
}
foreach ($name in @(
    'Check-InstallationStatePermissions.sh',
    'Get-InstallationAlerts.ps1',
    'Get-InstallationMetrics.ps1',
    'Get-InstallationRetentionInventory.ps1',
    'Get-ModelCallUsage.ps1',
    'Get-PublicationActions.ps1',
    'Get-PublicationRetentionDependencies.ps1',
    'InstallationAlertRules.ps1',
    'WorkbenchInstallationState.ps1',
    'WorkbenchOperationsClasspath.ps1'
)) {
    $files['scripts/' + $name] = 'scripts/' + $name
}
foreach ($file in $files.Values) {
    $source = Join-Path $root $file
    Assert-PhysicalDirectory ([IO.Path]::GetDirectoryName($source))
    if (-not (Test-Path -LiteralPath $source -PathType Leaf) -or
        ([IO.File]::GetAttributes($source) -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'A required bundle file is missing or linked. Build the backend from a clean target directory.'
    }
}

$staging = Join-Path $parent ('.workbench-operations-' + [Guid]::NewGuid().ToString('N') + '.tmp')
$stream = [IO.File]::Open($staging, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
try {
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create, $true)
        try {
            $timestamp = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
            foreach ($entryName in $files.Keys) {
                $entry = $zip.CreateEntry($entryName)
                $entry.LastWriteTime = $timestamp
                $inputFile = [IO.File]::OpenRead((Join-Path $root $files[$entryName]))
                try {
                    $entryStream = $entry.Open()
                    try { $inputFile.CopyTo($entryStream) }
                    finally { $entryStream.Dispose() }
                } finally { $inputFile.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }

    $digest = (Get-FileHash -LiteralPath $staging -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::Move($staging, $archivePath)
    [ordered]@{
        formatVersion = 1
        backendVersion = $version
        archiveSha256 = $digest
        entryCount = $files.Count
    } | ConvertTo-Json
} finally {
    [IO.File]::Delete($staging)
}
