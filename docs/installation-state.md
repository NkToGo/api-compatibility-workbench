# Configure installation state for subscription repairs

The subscription repair workflow can use one state directory configured by the
host operator. Verification, recovery, branch checks, approval, draft publication,
status and evidence export then read their records from the same installation.
For installation, updates and incident handling, see the [operator runbook](operator-runbook.md).

## Choose a data directory

Provision one existing, absolute directory on a trusted local filesystem, outside
the workbench checkout. Use physical paths for both directories, with no symlinks,
junctions or other reparse points in their ancestors. Keep the directory, local
consumer checkout, export destinations and GitHub App credentials under the
operator's control.
Use separate service accounts, state directories and GitHub App credentials
for separate organizations. The operating system enforces access to those
resources. Apply separate access controls to backups and export destinations.

Set this variable in the host process that runs the workbench commands:

```powershell
$env:WORKBENCH_INSTALLATION_STATE_DIRECTORY = '/srv/workbench/billing/state'
```

On Windows use the installation's fully qualified local drive path. Existing
records can stay in their current layout wherever the directory meets the path
requirements. Keep related journals and receipts together when relocating them.

## How commands use the directory

The setting applies to these subscription workflow commands:

| Operation | Scripts |
| --- | --- |
| Verification and recovery | `Verify-SubscriptionRepairCommits.ps1` in execute mode, `Verify-SubscriptionCandidate.ps1` |
| Commit and branch checks | `Check-RepairCommit.ps1`, `Check-RepairBranches.ps1` |
| Approval, publication and reconciliation | `Repair-PublicationApproval.ps1`, `Publish-RepairDraft.ps1` |
| Observation and export | `Get-RepairPullRequestStatus.ps1`, `Get-RepairDeploymentStatus.ps1`, `Export-RepairEvidence.ps1` |

When configured, these scripts reject an invalid directory or a conflicting
`-StateDirectory` before launching Java. An explicit absolute `-StateDirectory`
can repeat the configured path. With the variable unset, the scripts use the
explicit directory or the checkout's `.workbench` default. Preview of subscription
repair commits still uses only the selected local Git objects. Export destinations
remain explicit, and other workbench commands have their own state settings.

The setting selects local state for a trusted installation. Run the commands from
an environment controlled by the operator, with filesystem access granted to the
designated account. For protected execution across organizations that require
independent Docker access, provision separate hosts or VMs. Access to a rootful
Docker daemon carries host-level privileges beyond the service account's file
permissions. [Docker Engine security guidance](https://docs.docker.com/engine/install/linux-postinstall/#manage-docker-as-a-non-root-user)

Hosted organization authorization, retention and deletion controls require
separate release steps.

## Check Linux installation permissions

Run the preflight as the unprivileged service account that will run the subscription
workflow, using its configured state directory and filesystem. It uses GNU
Coreutils and runs independently of the Java build. [GNU file metadata reference](https://www.gnu.org/software/coreutils/manual/html_node/stat-invocation.html)

```sh
WORKBENCH_INSTALLATION_STATE_DIRECTORY=/srv/workbench/billing/state \
  sh ./scripts/Check-InstallationStatePermissions.sh
```

`READY` means the service account owns the state directory, its mode is `0700`,
and the account has read, write and search access. Every parent must be owned by
root or the service account and closed to group and other writes. The preflight
refuses root, missing or linked paths, and overlap with the checkout. It exits
`1` with a fixed `NOT_READY` reason when a check fails. It reads filesystem
metadata and reports no paths, records or credential values.

| Reason | Check |
| --- | --- |
| `PRIVILEGED_IDENTITY` | Select the installation's unprivileged service account. |
| `INVALID_STATE_PATH`, `STATE_OVERLAPS_CHECKOUT` | Use an existing absolute physical state path separate from the checkout. |
| `STATE_OWNER_MISMATCH`, `STATE_MODE_NOT_0700`, `STATE_ACCESS_DENIED` | Verify ownership, private mode and effective access as the service account. |
| `ANCESTOR_OWNER_MISMATCH`, `ANCESTOR_WRITABLE` | Verify the ownership and write permissions of the parent hierarchy. |
| `*_UNAVAILABLE` | Check the local path and Coreutils availability, then rerun under the intended account. |

### Include the GitHub App key

For a GitHub-connected installation, run the same preflight with
`--github-app-key` under the service account:

```sh
WORKBENCH_INSTALLATION_STATE_DIRECTORY=/srv/workbench/billing/state \
  WORKBENCH_GITHUB_APP_PRIVATE_KEY_FILE=/srv/workbench/billing/credentials/app.pem \
  sh ./scripts/Check-InstallationStatePermissions.sh --github-app-key
```

The key must be a regular file at an absolute physical path outside the
workbench checkout and state directory. It must belong to the service account,
be readable by that account, have mode `0400` or `0600`, and have exactly one
hard link. Its parents follow the same ownership and write-permission rules as
the state directory. This layout keeps the key outside backups scoped to the
state directory. [GitHub App key storage guidance](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/managing-private-keys-for-github-apps#storing-private-keys)

Failures report `INVALID_KEY_PATH`, `KEY_OVERLAPS_CHECKOUT_OR_STATE`, a fixed
`KEY_*` file or ancestor reason, or a state failure. The preflight checks key
storage from metadata. The [GitHub connection probe](github-repository-connection.md)
separately parses the key and confirms current installation access.

The preflight is a point-in-time check. Consumer checkout, export and backup
permissions and Docker access have separate deployment boundaries. Linux CI uses
two temporary identities and synthetic files to verify actual access. Each can
use its own state and key, and the kernel denies reads and writes to the other's
records and key files.

## Back up installation state

After building the backend, stop the installation's writers and use its explicit
`WORKBENCH_INSTALLATION_STATE_DIRECTORY`. Select a new absolute backup directory
under an existing physical parent on a trusted local filesystem. Keep the
backup outside both the source checkout and the installation state tree.

```powershell
$receipt = ./scripts/Backup-InstallationState.ps1 -BackupDirectory $backupPath | ConvertFrom-Json
```

The command copies the selected tree into `state/` in the backup directory.
It preserves file contents, file write times, empty directories, and retained
incomplete journals. It compares inventories of the source and copy, checks the
source again, and publishes `manifest.json` only after those checks succeed.
Keep the returned `manifestSha256` separately from the backup.
The inventory supports up to 100,000 entries, 32 path levels, and 32 GiB of
logical file bytes. A linked or unsupported entry stops creation.

Keep credentials outside the installation tree. The backup refuses a configured
GitHub App key in the selected tree and rejects common credential file names.
Backups can contain private workbench evidence. Use an access-controlled
backup parent and apply your storage encryption and retention policy there.
On POSIX filesystems the command creates the backup root with owner-only
permissions. On Windows the backup inherits the parent directory's access controls.
Access controls, credentials, external exports and Git objects need their own
backup arrangements.

Run offline verification against the recorded digest:

```powershell
./scripts/Backup-InstallationState.ps1 -BackupDirectory $backupPath -VerifyManifestSha256 $receipt.manifestSha256
```

Verification checks the retained manifest and rebuilds the inventory from the
copied files without opening the live installation. An interrupted or rejected
copy can leave a partial directory without a complete manifest. Use a new
destination for a retry. The command checks a quiescent copy and requires the
operator to keep writers stopped throughout capture.

### Restore into a separate installation

Select the backup directory, its separately retained manifest digest, and a
new absolute restore directory under an existing, access-controlled local
parent. Keep the restore directory separate from the backup, the checkout,
and any currently configured installation.

```powershell
./scripts/Restore-InstallationState.ps1 -BackupDirectory $backupPath -RestoreDirectory $restorePath -ManifestSha256 $manifestSha256
```

The command verifies the backup before creating the destination, compares
the restored copy with the manifest, and publishes the new `state` directory
with an atomic rename. A failed copy can leave `state.pending` for diagnosis.
Select a new restore directory for a retry. The command leaves the configured
installation selection in place.

After a `RESTORED` result, point a separate operator session at
`Join-Path $restorePath 'state'` and run the [installation metrics
snapshot](#summarize-operational-metrics) and [publication dependency
scan](#scan-publication-verification-dependencies). Use
`Backup-InstallationState.ps1 -BackupDirectory $restorePath -VerifyManifestSha256 $manifestSha256`
to check the restored copy before operating on it.

The restore exercise reopens a verification receipt, an interrupted result,
and retained publication references on the new installation. Cleanup previews
bind to the installation path and require fresh review after relocation.
Before enabling writers, check permissions and reconcile external changes
since the backup. Retire original writers before switching to the recovered
installation so both installations cannot act on the same historical state.

## Inventory retained verification and publication records

Set `WORKBENCH_INSTALLATION_STATE_DIRECTORY` to the installation you want to
inspect and run `./scripts/Get-InstallationRetentionInventory.ps1`. The command
requires the explicit installation setting and works with PowerShell 7 before
building the backend. Run it while the installation is idle for a more consistent
snapshot.

The JSON report inventories UUID-shaped verification workspaces in
`verifications` and operation workspaces in `repair-publications`. A verification
workspace can contain different supported repair protocols. Each row shows the
record ID, known marker filenames present at its root, observed file count,
logical bytes and latest observed file write in UTC. Store totals sum the
observed rows. File sizes are logical lengths, independent of disk allocation.
Marker presence and file timestamps describe storage, while receipt validation
and execution status come from the workflow's own commands.

Coverage is `SCANNED`, `ABSENT`, `INVALID_STORE`, or `PARTIAL`. Linked stores
are invalid. Linked entries and unexpected top-level entries are excluded and
counted without exposing their paths. A partial total covers the observed entries
only. Inaccessible or changing metadata can stop the report, as can exceeding
100,000 entries or 16 levels of nested directories within a record.

The inventory reads filesystem metadata and emits JSON to stdout. Existing
records, exports, backups and GitHub objects remain under their respective
storage policies.

### Include related workflow stores

```powershell
./scripts/Get-InstallationRetentionInventory.ps1 -IncludeRelatedStores
```

The optional `relatedStorage.scopes` view applies the same metadata scan to
verification quarantine, subscription investigations and candidates, and the
customer repair, repair, subscription investigation repair and missing-evidence
evaluation stores. Each quarantine row groups the parked workspace and audit
files from all previews for one verification ID. Audit files still count
toward storage after the workspace has been cleared. The quarantine scan
allows 18 levels of nested directories to account for the preview and workspace
directories. The shared entry limit and other store depth limits still apply.

`relatedStorage.unclassifiedTopLevelEntries` counts entries outside the nine
recognized stores without traversing them or showing their names.
`relatedStorage.complete` requires each recognized store to be scanned or absent
and no unclassified entries. This field describes the coverage of the metadata
scan. You can combine the view with age and publication checks, which continue
to apply their own rules to the original verification and publication scopes.

### Review records against a retention age

Supply a positive number of days to add an age review to the same report:

```powershell
./scripts/Get-InstallationRetentionInventory.ps1 -ReviewAfterDays 30
```

Age is the number of full 24-hour periods between the latest observed file
write and `scannedAtUtc`. The cutoff is inclusive. The review also shows the
observed count of `.pending` files. An ordinary inventory keeps its existing
output format. Review dispositions are evaluated in this order:

| Disposition | Meaning |
| --- | --- |
| `HOLD_PUBLICATION_HISTORY` | Preserve the publication journal for operation history and reconciliation. |
| `HOLD_INVENTORY_GAP` | An invalid or partial store prevents age review of verification records. |
| `HOLD_PENDING_WRITE` | A `.pending` file remains in the verification workspace. |
| `HOLD_INCOMPLETE_VERIFICATION` | The observed workspace lacks a registration or result marker. |
| `HOLD_FUTURE_TIMESTAMP` | The latest write is later than the scan time. Check the host clock and file metadata. |
| `REVIEW_AGE_REACHED` | Both markers are present, and the observed age meets the selected cutoff. |
| `WITHIN_WINDOW` | The observed age is below the cutoff. |

These dispositions report review priority from filesystem metadata. Verification
outcomes and dependencies need separate checks before a deletion decision.

New [publication approvals](repair-publication-approval.md#record-an-approval)
retain a verification ID and receipt digest for dependency review. Older
approvals retain their original binding identity and require separate evidence
to identify the referenced verification.

### Scan publication verification dependencies

After building the backend, set `WORKBENCH_INSTALLATION_STATE_DIRECTORY`
and run the scan while the installation is idle:

```powershell
./scripts/Get-PublicationRetentionDependencies.ps1
```

The JSON report lists retained publication operation IDs, verification IDs
where known, and a resolution for each journal. `REFERENCED` means a
version-2 approval names a receipt in this installation and its identity
and exact bytes match the approval. Expiry and revocation leave the historical
reference intact.

`LEGACY_APPROVAL` leaves the dependency unresolved. The report flags
unavailable approvals, pending or inconsistent journals, and missing,
mismatched or unreadable receipts. A known verification ID remains visible
when the journal or receipt cannot be confirmed. `ABSENT` means the
publication store is missing, `INVALID_STORE` means it could not be opened
as a physical directory, and `PARTIAL` counts excluded entries.
`SCANNED` means all top-level entries were included and can still contain
unresolved journals. A traversal error or the 10,000-entry limit stops the
command with an error.

The command reads local records without credentials or network calls and
leaves the state untouched. It checks the retained link to the result receipt.

### Include publication dependencies in the age review

After building the backend, run the combined review while all installation
writers are idle:

```powershell
./scripts/Get-InstallationRetentionInventory.ps1 -ReviewAfterDays 30 -CheckPublicationDependencies
```

The report includes the dependency scan in `publicationDependencyReview.scan`.
`inventoryMatches` records whether the scans agree on publication store coverage
and the observed operation IDs. `complete` also requires covered inventory stores
and a confirmed receipt for every observed publication operation. An absent
publication store with no operations is valid when both scans observe it.

Verification rows list any publication operation IDs that name them. When the
inventory has coverage, `HOLD_PUBLICATION_REFERENCE` applies to named
verifications, including ones whose receipt could not be confirmed.
`HOLD_PUBLICATION_DEPENDENCY_GAP` applies to the remaining verifications when
publication scans disagree or any journal dependency is unresolved. The
publication history and inventory coverage holds still take precedence. With
complete coverage, unreferenced verification rows follow the usual age rules.
A scanner error stops the combined command.

This is a read-only review of age and local publication references. The scans
are separate observations of idle state. Verification outcomes, associated
artifacts, other retention dependencies and deletion decisions require separate
checks.

### Check one retained verification

After building the backend, select an installation and a verification ID from
the inventory. Run the check while the installation is idle:

```powershell
./scripts/Get-VerificationRetentionRecord.ps1 -VerificationId verification-11111111-1111-1111-1111-111111111111
```

The JSON report separates receipt integrity from the recorded execution
outcome. `MATCHED` means the retained receipt identifies the selected
verification and matches the bytes of its registration, registered inputs,
recorded jobs and bound observations. The check supports customer-sources and
subscription-period verification records. The report includes the receipt
SHA-256 and the recorded status, authorization decision and finish time.
A cancelled or interrupted result can have intact evidence.

`MISSING` means the selected workspace was absent. `INCOMPLETE` means the
workspace lacks a registration or result. `UNCONFIRMED` covers unreadable,
unsupported, linked or inconsistent evidence, including artifacts exceeding
the read limits. The check reads at most 512 flat artifacts per input or job
directory, with a 1 MiB per-artifact maximum. These three dispositions omit
an outcome and receipt digest.

The check performs no execution, network calls or writes. It reports recorded
outcomes and checks the evidence those outcomes reference. It does not
recompute the assessment, authenticate authorship, check the full workspace,
or authorize cleanup.

### Review a selected verification for retention

After building the backend, use the same installation setting and select an ID
and age cutoff:

```powershell
./scripts/Get-VerificationRetentionReview.ps1 -VerificationId verification-11111111-1111-1111-1111-111111111111 -ReviewAfterDays 30
```

The JSON report includes the age and publication review for the selected row,
publication scan completeness, and the record integrity check with its recorded
outcome. It also includes the local workflow dependency scan. Existing age and
publication holds take precedence. When a record reaches the age cutoff, these
dispositions describe the next review:

| Disposition | Meaning |
| --- | --- |
| `HOLD_VERIFICATION_INTEGRITY` | The verification receipt or its referenced evidence could not be confirmed. |
| `HOLD_RECORDED_OUTCOME` | The recorded outcome needs separate review, for example after an interruption. |
| `HOLD_WORKFLOW_REFERENCE` | A scanned investigation, candidate or evaluation names the verification. |
| `HOLD_WORKFLOW_DEPENDENCY_GAP` | No reference to the selected record was found, and a workflow store or record could not be fully scanned. |
| `REVIEW_REMAINING_DEPENDENCIES` | The age cutoff is met, the receipt matches a recorded authorized completion, and the covered publication and workflow records contain no references to this ID. Other references still require review. |

`MISSING` means both commands observed the selected workspace was absent under
covered verification inventory. `HOLD_INVENTORY_GAP` also applies when the
commands disagree on whether the selected workspace exists. A scan error
stops the review.

The command combines observations of idle installation state and leaves all
records untouched. It reports no compatibility conclusion and grants no
permission to move or delete records.

### Scan local verification workflow dependencies

The workflow scan can also be run on its own with the same installation setting:

```powershell
./scripts/Get-VerificationWorkflowDependencies.ps1 -VerificationId verification-11111111-1111-1111-1111-111111111111
```

It reads subscription investigation and candidate registrations, subscription
repair evaluation inputs, and verification mappings and result rows from the
customer, subscription and investigated repair evaluations. It also reads the
verification identity recorded in the subscription arms of missing-evidence
evaluation suites. References are listed by store, record ID and file. A
recorded reference is a reason to keep the verification even when the consuming
workflow did not finish.

Each store reports coverage. An absent store is complete for this scan.
Unreadable or linked records, unexpected workspace entries, unsupported
record shapes, and pending writes beside scanned files leave a gap. The
command stops if a store exceeds 1,000 entries or cannot be traversed. Each
inspected record is bounded to 1 MiB. The report lists declared references
without verifying their workflow or exposing record contents.

This scope covers the listed stores directly under the selected installation.
Operator exports, archives, other installations and nested task state are
outside the scan.

### Preview cleanup for one verification workspace

After building the backend, use the same installation setting. Keep installation
writers idle while running the preview:

```powershell
./scripts/Get-VerificationCleanupPreview.ps1 -VerificationId verification-11111111-1111-1111-1111-111111111111 -ReviewAfterDays 30
```

The command captures the workspace before and after the selected retention
review. It carries forward existing holds. For an otherwise reviewable record,
`HOLD_WORKSPACE_CAPTURE` means the first capture could not confirm the whole
workspace. `HOLD_WORKSPACE_CHANGED` means the second capture could not confirm
the same workspace or its receipt differed from the reviewed receipt. Both
dispositions omit the preview.

A preview identifies the configured installation path, selected verification,
age cutoff, receipt digest and workspace digest. The workspace digest covers
relative entry names and types, plus each file's size, last write time and exact
bytes. The preview reports file count and logical bytes. It omits filenames
and contents. Repeating the same successful preview over the same files,
timestamps, installation and cutoff gives the same preview digest.

The capture holds linked, pending, unreadable and oversized workspaces. It
allows up to 2,048 entries, 16 levels below the workspace, 16 MiB per file and
128 MiB of file contents. The preview is read-only and describes the covered
local checks. Exports, archives, other installations and any additional references
still need review. The digest identifies the preview and grants no permission
to move or delete data.

### Quarantine or restore a reviewed verification

Quarantine temporarily takes one verification out of the active store and keeps
its files on the same filesystem. With all installation writers idle, review
the current cleanup preview and any external references or obligations outside
the local scan. Then quote the exact preview digest and age cutoff:

```powershell
./scripts/Set-VerificationQuarantine.ps1 -VerificationId $id -PreviewSha256 $digest -Quarantine -ReviewAfterDays 30 -ReviewedExternalDependencies
```

The command reruns the preview and returns `STALE_PREVIEW` if a hold now applies,
the age cutoff differs, or the workspace has changed. `-WhatIf` previews the
requested action without writing quarantine records. A successful move retains
an intent record under `verification-quarantine/<verification-id>/<preview-digest>`
and reports `QUARANTINED` after checking the moved workspace. It uses an atomic
rename within the installation. Unsupported moves stop without a copy fallback.
Quarantined bytes still occupy disk space.

To check the current location, run the command with only the ID and digest.
To restore it, add `-Restore`:

```powershell
./scripts/Set-VerificationQuarantine.ps1 -VerificationId $id -PreviewSha256 $digest -Restore
```

Restore checks the quarantined bytes and requires the original location to be
vacant. It keeps the intent record. A conflicting active workspace or altered
quarantined files block restoration. After an interruption, inspect the same
ID and digest. `QUARANTINED` confirms the move, while `NOT_QUARANTINED` means
that preview has no workspace parked. A fresh review is required to attempt
another move. Quarantine operations for the same verification share a local
lock. Keep other installation writers idle throughout the exchange.

### Permanently delete a quarantined verification

After confirming the quarantined workspace and reviewing any exports, archives,
other installations and retention obligations, explicitly authorize permanent
deletion of that one preview:

```powershell
./scripts/Set-VerificationQuarantine.ps1 -VerificationId $id -PreviewSha256 $digest -Purge -ReviewedExternalDependencies -ConfirmPermanentDeletion
```

Use `-WhatIf` to see the action without starting deletion. With installation
writers idle, the command rechecks local publication and workflow dependencies.
It holds when either scan is incomplete or a retained reference applies. It
only operates on the exact workspace inside quarantine, with the original
location vacant. It shares the quarantine and restore lock.

Before removing files, the command saves the reviewed inventory. The inventory
retains relative names, sizes, timestamps and hashes locally. It allows up to
1 MiB of journal metadata. After an interruption, inspect the same ID and digest:

| Status | Meaning |
| --- | --- |
| `PURGE_INCOMPLETE` | Deletion started and the quarantine workspace still exists. Repeating the explicit purge rechecks dependencies and requires every remaining entry to match the inventory. Restore is held after deletion starts. |
| `PURGE_OUTCOME_UNCONFIRMED` | The workspace is absent and there is no validated completion record. The command keeps this outcome unresolved. |
| `PURGED` | The workspace is absent and the completion record matches the deletion intent. The quarantine and purge records remain available. |

Unexpected or changed entries stop the purge. The command removes local
workspace files. Storage-level erasure, copies and operator exports follow
their own procedures.

## Verify the path boundary

After building the backend, run `./scripts/Test-WorkbenchInstallationState.ps1`.
It exercises invalid paths, linked ancestors and the legacy default. It runs the
actual approval command against the same operation ID in two temporary journals,
checking that the configured installation selects which record can be revoked.
The check uses local synthetic records and no GitHub or model calls.

## Summarize operational metrics

After building the backend, set `WORKBENCH_INSTALLATION_STATE_DIRECTORY` and
run the local snapshot:

```powershell
./scripts/Get-InstallationMetrics.ps1
```

The JSON combines aggregates from the [verification inventory](#inventory-retained-verification-and-publication-records)
and [publication action report](draft-repair-publication.md#review-recorded-publication-actions).
Each section includes its source scan time and coverage. Run the command while
installation writers are idle. The two scans run sequentially and describe the
retained data they observe. The command emits only aggregate data and makes no
remote calls.

`verificationStorage` reports observed workspaces, files, logical bytes and
cancellation markers. Each observed workspace contributes to one marker count.
A workspace without a registration marker is counted in
`REGISTRATION_MARKER_MISSING`, even if it has a result file. With registration
present, the result marker takes precedence over the start marker. Result
markers include failed and interrupted executions. Use the
[selected verification check](#check-one-retained-verification) for receipt
integrity and the recorded execution outcome.

`publicationHistory` counts all recognized operation journals by readability.
Only readable journals contribute to recorded outcome counts.
`uncertainCreateResponses` includes uncertain original responses that were
later reconciled. `attemptsWithoutCreateResponse` includes recorded attempts
with no original response, including attempts recovered through reconciliation.
The history also counts retained approval revocation markers.

An `ABSENT` store reports zero observed entries. With `PARTIAL` or
`INVALID_STORE` coverage, interpret counts within the observed inventory.
These gauges reflect retained records at scan time and can decrease when
records are moved or removed.

## Check operational alerts

With the same installation setting, run the check once with plain PowerShell
or from a monitoring runner:

```powershell
pwsh -NoProfile -File ./scripts/Get-InstallationAlerts.ps1
```

The check collects fresh metrics, emits JSON to stdout and returns one of
these exit codes:

| Exit code | Status | Meaning |
| --- | --- | --- |
| 0 | `CLEAR` | None of the enabled rules fired for the observed records. |
| 3 | `ATTENTION_REQUIRED` | Inspect the listed alert codes and accompanying metrics. |
| 2 | `SCAN_FAILED` | Metrics are unavailable. Run the metrics command directly for diagnostics. |

| Alert code | What to check |
| --- | --- |
| `VERIFICATION_SCAN_INCOMPLETE`, `PUBLICATION_SCAN_INCOMPLETE` | Review the corresponding store's coverage and exclusions. Counts describe the records the scan could observe. |
| `VERIFICATION_REGISTRATION_MISSING` | Inspect the workspace registration markers in the verification inventory. |
| `PUBLICATION_JOURNAL_NEEDS_REVIEW` | Inspect pending writes, unavailable approvals and invalid journals in the publication action report. |
| `PUBLICATION_OUTCOME_UNKNOWN` | Review operations whose recorded outcome remains unknown. A retained reconciliation resolves this alert for that operation. |
| `VERIFICATION_STORAGE_LIMIT_REACHED` | Observed verification storage reached the supplied `-VerificationStorageLimitBytes`. The limit measures logical bytes. |
| `VERIFICATION_STARTED_WITHOUT_RESULT_LIMIT_REACHED` | Workspaces with a start marker and no result reached the supplied `-StartedWithoutResultLimit`. Check whether those workers are active before recovering them. |

Each threshold takes a positive integer and fires at or above its value.
Omitting a threshold disables its rule. A partial scan can still show observed
threshold breaches alongside a coverage alert. The command evaluates the
snapshot locally. Scheduling and alert delivery belong to the monitoring runner.
