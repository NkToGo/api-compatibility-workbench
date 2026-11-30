#requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$variable = 'WORKBENCH_INSTALLATION_STATE_DIRECTORY'
$original = [Environment]::GetEnvironmentVariable($variable)
$temporary = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetTempPath()) ('acw-retention-' + [Guid]::NewGuid().ToString('N'))))
$alpha = Join-Path $temporary 'alpha'
$beta = Join-Path $temporary 'beta'
$inventory = Join-Path $PSScriptRoot 'Get-InstallationRetentionInventory.ps1'
$firstId = 'verification-11111111-1111-1111-1111-111111111111'
$secondId = 'verification-22222222-2222-2222-2222-222222222222'
$publicationId = '33333333-3333-3333-3333-333333333333'
$links = [Collections.Generic.List[string]]::new()

function Assert-Inventory([bool]$Condition, [string]$Failure) {
    if (-not $Condition) { throw $Failure }
}

function Read-Inventory([string]$State) {
    [Environment]::SetEnvironmentVariable($variable, $State)
    return (& $inventory | ConvertFrom-Json)
}

function Write-Fixture([string]$Path, [string]$Content, [datetime]$Modified) {
    [IO.File]::WriteAllText($Path, $Content)
    [IO.File]::SetLastWriteTimeUtc($Path, $Modified)
}

function New-FixtureLink([string]$Path, [string]$Target) {
    $kind = if ($IsWindows) { 'Junction' } else { 'SymbolicLink' }
    New-Item -ItemType $kind -Path $Path -Target $Target | Out-Null
    $links.Add($Path)
}

try {
    [void][IO.Directory]::CreateDirectory($alpha)
    [void][IO.Directory]::CreateDirectory($beta)
    [Environment]::SetEnvironmentVariable($variable, [NullString]::Value)
    try { & $inventory | Out-Null; throw 'Inventory used an implicit installation.' }
    catch { Assert-Inventory ($_.Exception.Message -like 'Configure WORKBENCH_INSTALLATION_STATE_DIRECTORY*') 'Missing configuration was accepted.' }
    $empty = Read-Inventory $alpha
    Assert-Inventory ($empty.scopes.Count -eq 2 -and @($empty.scopes | Where-Object coverage -ceq 'ABSENT').Count -eq 2) 'Empty store coverage differs.'
    Assert-Inventory (@([IO.Directory]::EnumerateFileSystemEntries($alpha)).Count -eq 0) 'Inventory created store directories.'

    $older = [datetime]::new(2025, 1, 2, 3, 4, 5, [DateTimeKind]::Utc)
    $newer = $older.AddDays(1)
    $first = Join-Path $alpha "verifications/$firstId"
    $second = Join-Path $alpha "verifications/$secondId"
    $publication = Join-Path $alpha "repair-publications/$publicationId"
    $other = Join-Path $beta "verifications/$firstId"
    foreach ($directory in @((Join-Path $first 'inputs'), $second, $publication, $other)) {
        [void][IO.Directory]::CreateDirectory($directory)
    }
    Write-Fixture (Join-Path $first 'spec.json') 'abc' $older
    Write-Fixture (Join-Path $first 'result.json') 'defg' $older
    Write-Fixture (Join-Path $first 'inputs/SENSITIVE_FILENAME') 'SENSITIVE_CONTENT' $newer
    Write-Fixture (Join-Path $second 'spec.json') 'hi' $older
    Write-Fixture (Join-Path $second 'result.json.pending') 'retry' $older
    Write-Fixture (Join-Path $publication 'publication-response.json') 'record' $older
    Write-Fixture (Join-Path $other 'spec.json') 'different' $older
    [void][IO.Directory]::CreateDirectory((Join-Path $alpha 'verifications/SENSITIVE_UNRECOGNIZED_FOLDER'))
    New-FixtureLink (Join-Path $first 'linked-directory') $other
    New-FixtureLink (Join-Path $beta 'repair-publications') (Join-Path $alpha 'repair-publications')

    $alphaInventory = Read-Inventory $alpha
    $verifications = $alphaInventory.scopes[0]
    Assert-Inventory ($alphaInventory.formatVersion -eq 1 -and $verifications.store -ceq 'verifications' -and
        $verifications.coverage -ceq 'PARTIAL' -and $verifications.excludedTopLevelEntries -eq 1 -and
        $verifications.records.Count -eq 2 -and $verifications.observedFileCount -eq 5 -and
        $verifications.observedLogicalBytes -eq 31) 'Verification coverage differs.'
    $row = $verifications.records[0]
    Assert-Inventory ($row.id -ceq $firstId -and $row.fileCount -eq 3 -and $row.logicalBytes -eq 24 -and
        ([datetime]$row.latestFileWriteUtc).ToUniversalTime() -eq $newer -and $row.excludedLinkedEntries -eq 1 -and
        ($row.presentMarkers -join ',') -ceq 'spec.json,result.json') 'Verification footprint or markers differ.'
    $row = $verifications.records[1]
    Assert-Inventory ($row.id -ceq $secondId -and $row.logicalBytes -eq 7 -and @($row.presentMarkers).Count -eq 1 -and
        $row.presentMarkers[0] -ceq 'spec.json') 'Partial write became a result marker.'
    $publicationScope = $alphaInventory.scopes[1]
    Assert-Inventory ($publicationScope.coverage -ceq 'SCANNED' -and $publicationScope.records[0].id -ceq $publicationId -and
        $publicationScope.records[0].presentMarkers[0] -ceq 'publication-response.json') 'Publication footprint differs.'
    Assert-Inventory (($alphaInventory | ConvertTo-Json -Depth 8) -cnotmatch 'SENSITIVE_|linked-directory') 'Inventory disclosed source artifacts or paths.'
    Assert-Inventory (([IO.File]::ReadAllText((Join-Path $first 'inputs/SENSITIVE_FILENAME'))) -ceq 'SENSITIVE_CONTENT') 'Inventory modified an artifact.'

    $betaInventory = Read-Inventory $beta
    Assert-Inventory ($betaInventory.scopes[0].coverage -ceq 'SCANNED' -and $betaInventory.scopes[0].records.Count -eq 1 -and
        $betaInventory.scopes[0].records[0].id -ceq $firstId -and $betaInventory.scopes[0].records[0].logicalBytes -eq 9 -and
        $betaInventory.scopes[1].coverage -ceq 'INVALID_STORE' -and $betaInventory.scopes[1].records.Count -eq 0) 'A second installation reused foreign data.'

    $deep = $other
    for ($depth = 0; $depth -lt 17; $depth++) { $deep = Join-Path $deep 'nested' }
    [void][IO.Directory]::CreateDirectory($deep)
    try { Read-Inventory $beta | Out-Null; throw 'Over-depth inventory was accepted.' }
    catch { Assert-Inventory ($_.Exception.Message -ceq 'Installation retention inventory exceeded its scan limits.') 'Wrong scan-limit failure.' }
    Write-Output 'Installation retention inventory checked with isolated stores, metadata-only output and bounded traversal.'
} finally {
    if ($null -eq $original) { [Environment]::SetEnvironmentVariable($variable, [NullString]::Value) }
    else { [Environment]::SetEnvironmentVariable($variable, $original) }
    if (Test-Path -LiteralPath $temporary) {
        if ((Resolve-Path -LiteralPath $temporary).Path -cne $temporary -or
            (Get-Item -LiteralPath $temporary).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Unexpected test directory identity.'
        }
        foreach ($link in $links) { [IO.Directory]::Delete($link) }
        Remove-Item -LiteralPath $temporary -Recurse -Force
    }
}
