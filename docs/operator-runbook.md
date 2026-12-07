# Install and operate the workbench

The workbench runs on an operator-controlled host. Its supported migration
workflows use registered synthetic cases and retain evidence for the exact
inputs tested. Use the [case scope and acceptance record](milestone-5-status.md)
to select a workflow and understand its evidence.

## Install

| What the installation needs to do | Distribution |
| --- | --- |
| Inspect retained storage, publication history, model usage and alerts | [Operations bundle](operations-bundle.md) with Java 21 and PowerShell 7 |
| Run verification, use a GitHub integration, or back up and restore installation state | Source checkout and the [documented build](../README.md#build-and-test) with JDK 21, PowerShell 7 and Git |
| Run protected verification | Built source checkout and the supported [Linux Docker environment](../README.md#build-and-test) for the selected worker |

1. Select the reviewed source revision or its operations ZIP. For the ZIP,
   verify its SHA-256 against the checksum distributed with it and extract it
   into a new directory. For source, run the documented preparation and build
   commands at that revision. Keep a record of the revision or ZIP digest for
   incident review.
2. Provision a [physical installation state directory](installation-state.md#choose-a-data-directory)
   outside the software directory. Separate each organization's state and access
   permissions. Keep credentials, consumer checkouts, backup destinations and
   exports in their designated locations. Set
   `WORKBENCH_INSTALLATION_STATE_DIRECTORY` in the operator process and any
   monitoring runner that uses that installation.
3. Check effective access under the account that will operate the installation.
   On Linux, run [the permission preflight](installation-state.md#check-linux-installation-permissions).
   On Windows, check that the intended account owns or can access the state and
   that other organizations' accounts are excluded by filesystem permissions.
4. Run the offline acceptance checks from the installed software directory.
   Configure external access only for the workflows the installation will run.

```powershell
./scripts/Get-InstallationMetrics.ps1
./scripts/Get-PublicationRetentionDependencies.ps1
pwsh -NoProfile -File ./scripts/Get-InstallationAlerts.ps1
```

In an existing installation, confirm the expected stores and retained entries
are present. `ABSENT` is normal for a new installation with no records in that
store. Investigate unexpected absence, `PARTIAL` or `INVALID_STORE` coverage.
Use the [alert result](installation-state.md#check-operational-alerts) to
distinguish a clear check from a finding or an unavailable scan.

### Enable a supported workflow

- For repository reads, configure the [scoped GitHub App](github-repository-connection.md#configure-a-host-owned-github-app)
  and run the [read-only probe](github-repository-connection.md#select-a-repository-and-revision)
  against the expected repository and exact commit. Enable the documented
  additional scope only for [draft publication](draft-repair-publication.md) or
  [deployment observation](repair-deployment-status.md).
- For protected subscription verification, follow the
  [repository-bound verification procedure](subscription-repository-verification.md).
  Check the selected commits, adapter and version declarations before executing
  the registered case. Hold release decisions when required observations are
  incomplete.
- For installations using model calls, configure the [host-side broker](model-credential-broker.md).
  Running reports over [retained usage](model-credential-broker.md#summarize-retained-usage)
  is offline. The broker connectivity probe sends a billable request.

## Update and roll back

1. Stop state writers and drain or reconcile in-flight work. Capture the current
   metrics and outstanding publication outcomes. From the built source checkout,
   [create and verify a backup](installation-state.md#back-up-installation-state).
   Retain the manifest digest separately. Preserve the previous software revision
   and any worker image identities the installation needs.
2. Prepare the replacement software alongside the current installation. Verify
   the replacement ZIP or build the selected source revision. To check a source
   update on existing records, [restore the verified backup to a separate directory](installation-state.md#restore-into-a-separate-installation).
   Use a separate operator session pointed at the restored `state` directory.
3. Run the offline acceptance checks against the restored records. Reopen a
   [selected verification receipt](installation-state.md#check-one-retained-verification)
   and compare its identity and recorded outcome with the original. Resolve
   unexpected differences and review path-bound cleanup previews again after
   relocation. For protected execution, check the selected worker and case
   before enabling the updated installation.
4. Switch the selected software only after those checks pass. Confirm the
   intended state directory, scope and monitoring runner before resuming writers.
   Retire the original writers before switching to restored state.

For a read-only bundle rollback, point the monitoring runner back to the
verified previous bundle and repeat the offline checks on the selected state.
For a source rollback, check that the previous revision can open a separate
copy of the current state before resuming its writers. Handle state recovery
separately. An older backup can omit attempts recorded after it was taken.
Reconcile those attempts and any external effects before allowing a restored
installation to write.

## Handle an incident

Record the software revision or bundle digest, affected operation IDs, observed
statuses, and relevant receipt hashes and times. Preserve the original journals
and bound evidence. Keep credentials, prompts, raw payloads and private exports
out of shared diagnostics. Run read-only checks from the affected installation
before choosing a recovery action.

| Observation | Operator action |
| --- | --- |
| `SCAN_FAILED`, incomplete coverage or a missing registration | Check the selected physical path, permissions and backend availability. Rerun metrics with writers idle and inspect the [inventory](installation-state.md#inventory-retained-verification-and-publication-records) or [journal report](draft-repair-publication.md#review-recorded-publication-actions). Hold retention actions until the relevant gaps are resolved. |
| An execution started and has no result | Check for an active worker. Reuse the recorded ID and state location in the procedure for [subscription verification](subscription-repository-verification.md) or [curated execution recovery](execution-recovery.md). Preserve any interrupted evidence. |
| A draft publication outcome is `UNKNOWN` | Preserve the operation ID, intent and journal. Use [read-only reconciliation](draft-repair-publication.md#reconcile-an-interrupted-request) for that operation. Keep it on hold if the lookup is incomplete or conflicting. Preserve the original create response when reconciliation succeeds. |
| Approval expired, was revoked, or drifted | [Check applicability](repair-publication-approval.md#check-or-revoke-an-approval) and review the current binding. A new approved draft attempt requires an independently reviewed operation after any earlier attempt has been accounted for. |
| A provider read is rate-limited or access is unavailable | Respect the recorded retry time and recheck the selected repository's effective App permissions before retrying the affected read. Inspect [model broker outcomes](model-credential-broker.md#outcomes-and-retained-data) separately when usage is uncertain. |
| A backup or restored copy fails verification | Isolate the failed copy. Select a verified backup and its independently retained digest, restore it into a fresh directory, and repeat the offline checks. |

Use the [published PR check](published-repair-status.md) for a fresh observation
of confirmed drafts and the [deployment check](repair-deployment-status.md)
for the exact merge revision and environment. These observations describe
GitHub records. Application health and rollout approval require their own checks.

Resume work after the relevant coverage and access checks pass and uncertain
external outcomes are reconciled or held. A fresh verification gets a fresh
attempt ID and preserves the earlier evidence.
