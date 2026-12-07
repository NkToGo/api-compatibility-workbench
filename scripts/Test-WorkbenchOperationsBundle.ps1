#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ArchivePath,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$ExpectedSha256
)

$ErrorActionPreference = 'Stop'
if ((Get-FileHash -LiteralPath $ArchivePath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $ExpectedSha256) {
    throw 'The operations bundle digest differs.'
}
$zip = [IO.Compression.ZipFile]::OpenRead($ArchivePath)
try {
    $files = @($zip.Entries | ForEach-Object FullName)
    foreach ($file in $files) {
        if ($file -cnotmatch '^(LICENSE|NOTICE|README\.md|lib/(workbench|gson-[0-9][0-9A-Za-z.-]*|error_prone_annotations-[0-9][0-9A-Za-z.-]*)\.jar|scripts/[A-Za-z-]+\.(ps1|sh))\z') {
            throw 'Unexpected content in the operations bundle.'
        }
    }
    if ($files.Count -ne 16 -or @($files | Sort-Object -Unique).Count -ne $files.Count) {
        throw 'Unexpected operations bundle inventory.'
    }
} finally { $zip.Dispose() }

$temporary = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ('acw-bundle-' + [Guid]::NewGuid().ToString('N'))))
$installation = Join-Path $temporary 'operator tools'
$state = Join-Path $temporary 'installation state'
$broker = Join-Path $temporary 'broker'
$variable = 'WORKBENCH_INSTALLATION_STATE_DIRECTORY'
$original = [Environment]::GetEnvironmentVariable($variable)
$originalLocation = Get-Location
try {
    foreach ($directory in @($installation, $state, $broker)) { [void][IO.Directory]::CreateDirectory($directory) }
    [IO.Compression.ZipFile]::ExtractToDirectory($ArchivePath, $installation)
    $scripts = Join-Path $installation 'scripts'
    Set-Location -LiteralPath $installation
    [Environment]::SetEnvironmentVariable($variable, $state)

    $inventory = & (Join-Path $scripts 'Get-InstallationRetentionInventory.ps1') -ReviewAfterDays 30 -CheckPublicationDependencies | ConvertFrom-Json
    if (-not $inventory.publicationDependencyReview.complete -or $inventory.publicationDependencyReview.scan.coverage -cne 'ABSENT') {
        throw 'The installed retention command could not load its dependency scan.'
    }
    $cost = & (Join-Path $scripts 'Get-ModelCallUsage.ps1') -BrokerDirectory $broker | ConvertFrom-Json
    if ($cost.formatVersion -ne 1 -or $cost.observedJournals -ne 0) { throw 'The installed usage report failed.' }
    $alertsCommand = Join-Path $scripts 'Get-InstallationAlerts.ps1'
    $clear = & $alertsCommand | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0 -or $clear.status -cne 'CLEAR') { throw 'The installed alert check failed.' }

    $verification = Join-Path $state 'verifications/verification-11111111-1111-1111-1111-111111111111'
    [void][IO.Directory]::CreateDirectory($verification)
    [IO.File]::WriteAllText((Join-Path $verification 'result.json'), '{}')
    $attention = & $alertsCommand | ConvertFrom-Json
    if ($LASTEXITCODE -ne 3 -or ($attention.alertCodes -join ',') -cne 'VERIFICATION_REGISTRATION_MISSING') {
        throw 'The installed alert check lost an incomplete record.'
    }
} finally {
    Set-Location -LiteralPath $originalLocation.Path
    if ($null -eq $original) { [Environment]::SetEnvironmentVariable($variable, [NullString]::Value) }
    else { [Environment]::SetEnvironmentVariable($variable, $original) }
    if (Test-Path -LiteralPath $temporary) {
        if ((Resolve-Path -LiteralPath $temporary).Path -cne $temporary -or
            (Get-Item -LiteralPath $temporary).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Unexpected bundle test directory identity.'
        }
        Remove-Item -LiteralPath $temporary -Recurse -Force
    }
}
'Operations bundle verified from its extracted files against a separate temporary installation.'
exit 0
