# Workbench operations bundle

The bundle runs offline checks against a selected installation or model broker
journal. It includes the operator scripts and Java libraries. Install Java 21
and PowerShell 7 on the host. On Linux, check that `pwsh -NoProfile` starts
before installing the bundle. A standalone PowerShell archive needs the native
libraries for its distribution, including ICU. See the
[PowerShell installation instructions for Linux](https://learn.microsoft.com/en-us/powershell/scripting/installing-powershell-on-linux).
The permission preflight uses GNU Coreutils and an unprivileged Linux
service account.

## Install and run

For a CI-built bundle, sign into GitHub and open a successful Verify run for the
source revision you want. Download `workbench-operations-windows-latest` or
`workbench-operations-ubuntu-24.04` from the run's Artifacts section. The artifact
contains `workbench-operations.zip` and `workbench-operations.zip.sha256`. The
workflow retains artifacts for 14 days. After expiry you can build the bundle
from the reviewed revision. See
[downloading workflow artifacts](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts).

Compare the inner ZIP's SHA-256 with the supplied checksum. PowerShell can
compute it with `Get-FileHash -Algorithm SHA256`. Extract the verified ZIP into
a new trusted directory and run commands from that directory. Choose an
existing absolute, physical state directory outside the bundle directory. Set
`WORKBENCH_INSTALLATION_STATE_DIRECTORY` to that path. Keep the state directory
under the operator's control and run scans while its writers are idle.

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
separately. See the [installation trial](installation-trial.md) for results from
the downloaded Windows and Linux bundles.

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
