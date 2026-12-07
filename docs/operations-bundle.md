# Workbench operations bundle

The bundle runs offline checks against a selected installation or model broker
journal. It includes the operator scripts and Java libraries. Install Java 21
and PowerShell 7 on the host. The permission preflight uses GNU Coreutils and
an unprivileged Linux service account.

## Install and run

Compare the ZIP's SHA-256 with the checksum supplied by the bundle producer.
PowerShell can compute it with `Get-FileHash -Algorithm SHA256`. Extract the
verified archive into a new trusted directory and run commands from that
directory. Choose an existing absolute, physical state directory outside the
bundle directory. Set `WORKBENCH_INSTALLATION_STATE_DIRECTORY` to that path.
Keep the state directory under the operator's control and run scans while its
writers are idle.

```powershell
./scripts/Get-InstallationMetrics.ps1
pwsh -NoProfile -File ./scripts/Get-InstallationAlerts.ps1
```

The alert command returns exit code 0 for clear, 3 for attention required and
2 for unavailable metrics. Optional storage and unfinished-work limits are
`-VerificationStorageLimitBytes` and `-StartedWithoutResultLimit`.

The bundled tools also support:

- `Get-InstallationRetentionInventory.ps1` for storage and optional age,
  related-store and publication dependency checks.
- `Get-PublicationActions.ps1` and `Get-PublicationRetentionDependencies.ps1`
  for retained draft activity and verification references.
- `Get-ModelCallUsage.ps1 -BrokerDirectory <absolute-path>` for one selected
  local broker journal. An optional `-RateCard <absolute-path>` accepts USD
  rates per million tokens in a CSV with header
  `model,inputUsdPerMillion,outputUsdPerMillion`.
- `sh ./scripts/Check-InstallationStatePermissions.sh` for Linux state
  permissions. Run it under the intended unprivileged account.

The bundle covers read-only operation reports. Running migrations, protected
workers, draft publication, and data retention actions uses the source
distribution. Provision installation records, credentials and any rate cards
separately.

## Build from a source checkout

Use the source repository's clean verification command to build and validate
the backend. From the repository root, choose a new absolute ZIP path under an
existing directory:

```powershell
./scripts/New-WorkbenchOperationsBundle.ps1 -OutputPath $absoluteZipPath
```

The command packages an explicit set of source scripts and built libraries.
It prints the archive SHA-256 for distribution and refuses to replace an
existing archive. Package from a trusted checkout and clean build output.
CI creates and tests a bundle on both Windows and Linux and retains the ZIP
and checksum as workflow artifacts.
