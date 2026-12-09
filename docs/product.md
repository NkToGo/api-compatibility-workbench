# Product scope

## Maintainer workflow

A maintainer selects an API or SDK transition and the consumers to assess. The
workbench should identify affected assumptions, reproduce observable differences,
prepare bounded repairs and present evidence for review. A maintainer must be able
to distinguish what passed, what failed, what was not checked and what needs a
business decision.

The initial intended integration family is Java/Maven consumers of Stripe
Billing/Checkout APIs and webhooks. The exact SDK/API transitions, consumer JDKs,
event types and behaviors will be declared per curated case. Java 21 is the
workbench's own build requirement; it is not a consumer support matrix.

## Result boundaries

- Results apply to identified code, configuration, provider versions, expectations,
  fixtures, harness and execution environment.
- A passing compiler or build does not establish behavioral compatibility.
- A passing set of scenarios says only what those scenarios covered.
- A failure across a declared transition does not by itself identify its cause.
- Missing expected behavior requires a maintainer decision, not an invented rule.
- Source, configuration or evidence changes can invalidate reuse of a result.
- A merged repair, a deployment and successful post-deployment observation are
  separate events.

## Intended agent collaboration

Separate consumer investigators will adapt to different code and test results in
isolated environments. A bounded coordinator will reconcile shared assumptions and
request targeted follow-up when evidence conflicts. Provider research and a
separate verification investigation supply different evidence and permissions.

Scheduling, authorization, immutable identities, test execution, retries, budgets
and approval checks remain deterministic. Known transformations should run
directly. The team must be evaluated against deterministic tools, one capable agent
and independent parallel workers under comparable budgets.

A single [bounded investigator](consumer-investigator.md) can now read the curated
customer-sources case, request its fixed test execution and return advisory findings.
Scoped repair generation and separate protected verification are implemented for
that extracted consumer. Subscription-period repair generation uses retained
execution evidence directly or incorporates a completed adaptive subscription
investigation.
The handoff binds advisory findings to the exact retained source and execution;
protected verification still owns behavioral conclusions.
Repeated subscription repair trials retain behavioral and operational outcomes.
Bounded task coordination, follow-up dispatch and advisory reconciliation are
implemented for the curated cases. The [known-case comparison](coordination-results.md)
did not establish benefit over simpler configurations under its recorded review;
the [comparison contract](coordination-comparison.md) separates reviewed quality
from execution and usage. A [scoped read-only routing policy](coordination-routing.md)
prefers initial diagnostics with mandatory review when supplied conditions match.
Useful-coordination acceptance remains open.
Agent assertions cannot become test results merely because they conform to a schema.

The [invoice identity workload](../cases/stripe-invoice-subscription-2025-03-31/README.md)
uses an authored paid-renewal policy for webhook and reconciliation consumers.
The [protected case runner](invoice-case-coverage.md) executes registered deliveries
and fault controls and replays retained effects across registered arrival orders.
The [recorded agent comparison](invoice-campaign-results.md) leaves
useful-coordination acceptance open.

## Current and planned system boundaries

The current host controller owns local registration, scoped execution permissions,
durable attempt journals and retained evidence. Constrained containers execute the
curated consumers and candidate source; the host owns behavioral assertions.
A host-side model broker holds the API credential and enforces exact-request grants.
Recovery retains ambiguous outcomes without automatically replaying dispatched work.
These are single-host boundaries with trusted local storage, not multi-tenant controls.

A [local read-only maintainer view](local-maintainer-view.md) now presents one
selected customer-sources report through an allowlisted metadata projection. It
recomputes comparisons and retains unresolved observations, without authenticating
execution, checking current inputs or granting any action. The repository-to-PR
workflow uses separate maintainer commands.

The planned product API will own organization access and maintainer review records.
A [read-only GitHub App probe](github-repository-connection.md) now checks selected
repository access and an exact commit, returning only metadata. Real installations
require their own access check; durable registration remains pending. A separate
[selected POM inventory](github-source-inventory.md) reads explicit files at that
revision, checks Git identities and reports Stripe dependency declarations without
resolving effective SDK or API versions. A [configuration inspector](migration-configuration.md)
binds operator-declared invoice-case versions to fresh source identities without
runtime verification or execution admission. Provider actions and distributed
execution remain future integrations. No current result approves a deployment.

Opt-in [planning input retention](migration-input-retention.md) now preserves the
selected POM bytes and declaration result for offline revalidation. It reuses the
existing local evidence store without turning snapshots into execution receipts.
A [durable planning refresh job](maintainer-jobs.md) now queues a snapshot-bound
read, requires a matching host repository selection and retains refreshed inputs.
Cancellation and recovery preserve uncertain reads without automatic replay.
A separate [invoice consumer source capture](consumer-source-capture.md) retains
the two registered consumers and their shared files from the same pinned tree.
Catalog coverage and parent configuration are shown separately. The
[invoice capture preflight](invoice-capture-preflight.md) maps a matching capture
and selected planning snapshot to exact synthetic deliveries and registered builds.
The protected invoice runner supports a separately authorized reconciliation
delivery per phase, with offline comparison and local review.

The subscription repair commands bind protected verification to an exact local
commit, check scoped GitHub branches and publish an approved draft PR. They
reconcile uncertain responses, observe GitHub status and export bounded evidence.
The [Milestone 5 status](milestone-5-status.md) distinguishes these capabilities
from the completed synthetic acceptance exercise on a selected installation.
The [installation state setting](installation-state.md) binds these commands to
one operator-selected data directory. The deployment must provide the host
access and container-runtime boundary.
The [Milestone 3 acceptance checklist](milestone-3-acceptance.md) records the completed
bounded repair/evidence-availability exercise. The [Milestone 4 status](milestone-4-status.md)
keeps useful-coordination acceptance separate from implemented orchestration.

The [public case gallery](case-gallery.md) includes recorded results and commands
to repeat each synthetic case. The [installation trial](installation-trial.md)
records the offline operation checks from downloaded Windows and Linux bundles.
The [operator runbook](operator-runbook.md) covers supported installation paths,
updates and incident handling.
