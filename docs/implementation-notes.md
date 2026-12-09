# Implementation notes

Technical details behind the [case gallery](case-gallery.md) and
[product scope](product.md). The [roadmap](roadmap.md) tracks acceptance and
remaining work.

- [Compatibility checks and reports](#compatibility-checks-and-reports)
- [Repository inspection and invoice rollout](#repository-inspection-and-invoice-rollout)
- [Subscription repair and GitHub publication](#subscription-repair-and-github-publication)
- [Installation, retention and recovery](#installation-retention-and-recovery)
- [Isolated execution and repair investigation](#isolated-execution-and-repair-investigation)
- [Agent coordination and the two-case evaluation](#agent-coordination-and-the-two-case-evaluation)
- [Invoice evidence and protected execution](#invoice-evidence-and-protected-execution)
- [Invoice coordination evaluation](#invoice-coordination-evaluation)
- [Revised invoice evaluation](#revised-invoice-evaluation)

## Compatibility checks and reports

The Java domain library compares recorded behavioral
observations. It distinguishes a regression observed during a declared transition,
no regression observed within the declared scenarios, and an unresolved result.
Changed inputs make an earlier assessment stale.

A [curated Stripe migration case](../cases/stripe-customer-sources-2020-08-27/README.md)
pins historical consumer code, SDK artifacts and synthetic fixtures with a
separate expected-behavior contract. A deterministic local runner now executes
the selected consumer methods with both SDKs and records bounded assessments.
The isolated case exposes regressions in the unrepaired upgrade and remaining
failures in the historical reference patch. Every run includes an offline HTML
report with scenario coverage, expandable observations and exact input identities.
See [running the case](stripe-case-runner.md) and [reading the report](case-report.md).

A [local read-only maintainer view](local-maintainer-view.md) can now open one
selected customer-sources report. It recalculates conclusions from the supplied
observations and presents scenario coverage, unresolved work and input identities.
It excludes raw payloads and does not authenticate executions, check a current
checkout or authorize a release.

## Repository inspection and invoice rollout

A separate [read-only GitHub App connection probe](github-repository-connection.md)
can verify one selected repository and exact commit through a repository-scoped
installation token. It requires a configured App installation and returns safe
metadata only. A separate [selected POM inventory](github-source-inventory.md)
reads bounded files at that commit and reports Stripe SDK declarations and local
property candidates, with Git object checks and explicit incomplete states.
A [source-bound configuration inspector](migration-configuration.md) now
checks explicit baseline/target declarations for the invoice case against fresh
repository and POM identities, retaining unknowns and profile gaps. These are
maintainer declarations; effective runtime configuration and durable repository
registration remain pending.

An opt-in [input capture](migration-input-retention.md) now retains selected
POM bytes and the configuration result in the existing evidence store. Reopening
verifies stored bytes and recomputes the binding offline while preserving gaps.
These snapshots contain planning inputs, not executable consumer bundles or grants.
A [durable planning refresh job](maintainer-jobs.md) can now reference one
snapshot, recheck the same pinned source with current App access and retain a new
snapshot. A bounded worker supports cancellation and local recovery without
replaying a lost network outcome. It does not run consumers or models.

An opt-in [consumer source capture](consumer-source-capture.md) retains the
ten registered invoice consumer files at the pinned revision. The capture
reopens offline against its parent planning snapshot and records catalog gaps
separately from any later execution.
An offline [invoice capture preflight](invoice-capture-preflight.md) checks
whether the exact capture and planning snapshot match both phases of a registered
synthetic rollout. It reports the fixture and build identities or the blocking gaps.

A separately authorized [protected rollout command](invoice-rollout-delivery.md)
can run one matched synthetic reconciliation delivery and retain its result.
An [offline rollout comparison](invoice-rollout-comparison.md) assesses
explicitly selected baseline and target reconciliation attempts and preserves
missing, failed and inconclusive evidence.
A [local review decision](invoice-rollout-review.md) records acceptance of
the bounded no-regression result or a hold, tied to the exact evidence examined.
Rechecking against the current selection preserves history and detects stale
decisions.

## Subscription repair and GitHub publication

A [repair pull request lookup](repair-pull-request-lookup.md) checks GitHub
metadata for an exact match to a local publication intent. It keeps empty,
conflicting and incomplete results distinct.
A [repository-bound subscription verification](subscription-repository-verification.md)
can use exact committed adapter bytes and retain the declared API transition.

A [local repair commit check](repair-commit-binding.md) confirms that the
proposed subscription repair commit changes only the adapter and matches the
bytes covered by retained verification evidence.
A [read-only repair branch check](repair-branch-check.md) verifies that
GitHub points both selected branches to the commits covered by that binding.
A [local publication approval](repair-publication-approval.md) binds
one draft repair pull request operation to reviewed evidence and checks
current applicability against GitHub.
A [draft repair publisher](draft-repair-publication.md) checks approval,
journals the create attempt and can reconcile an uncertain outcome against
GitHub without resending the request.

A [published repair status check](published-repair-status.md) reads the
confirmed PR's current state and shows drift alongside its original publication.
A [repair deployment status check](repair-deployment-status.md) reads
GitHub deployment records for the exact merged revision and selected environment.
A [repair evidence export](repair-evidence-export.md) summarizes one verified
subscription repair, its publication history and optional fresh GitHub observations.
The [Milestone 5 status](milestone-5-status.md) records the verified
handoffs and the completed subscription maintainer workflow on a synthetic case.

## Installation, retention and recovery

The subscription commands accept a shared [installation state setting](installation-state.md)
so verification, publication and export use the same operator-selected directory.
Linux operators can check [state directory and GitHub App key permissions](installation-state.md#check-linux-installation-permissions)
before running that workflow.

An [installation retention inventory](installation-state.md#inventory-retained-verification-and-publication-records)
reports the stored verification and publication records from filesystem metadata,
with optional checks for verification age and [publication dependencies](installation-state.md#include-publication-dependencies-in-the-age-review).
An [expanded storage view](installation-state.md#include-related-workflow-stores)
also reports quarantine and related workflow storage and shows coverage gaps.

A [selected verification check](installation-state.md#check-one-retained-verification)
reports receipt integrity separately from the recorded execution outcome.
A [selected retention review](installation-state.md#review-a-selected-verification-for-retention)
combines those observations with age, publication and local workflow dependencies.
A [verification cleanup preview](installation-state.md#preview-cleanup-for-one-verification-workspace)
identifies the exact workspace covered by that review.
[Verification quarantine](installation-state.md#quarantine-or-restore-a-reviewed-verification)
can move a reviewed workspace out of active use and restore it from the same installation.
An [explicit purge](installation-state.md#permanently-delete-a-quarantined-verification)
can remove a quarantined workspace after fresh dependency checks and retain an audit record.

A [model usage snapshot](model-credential-broker.md#summarize-retained-usage)
reports recorded tokens, broker outcomes and usage gaps from one selected journal.
An [optional rate card](model-credential-broker.md#estimate-recorded-token-cost)
adds a USD estimate for completed calls whose recorded requests and rates match.
A [publication action report](draft-repair-publication.md#review-recorded-publication-actions)
shows retained approvals, attempts, create responses and reconciliations across
one installation.

An [installation metrics snapshot](installation-state.md#summarize-operational-metrics)
counts retained verification markers and publication outcomes with scan coverage.
An [installation alert check](installation-state.md#check-operational-alerts)
flags scan gaps, unresolved publications and operator-selected thresholds.

A [standalone operations bundle](operations-bundle.md) packages the offline
reporting commands and their runtime libraries for deployment.
A [local installation backup](installation-state.md#back-up-installation-state)
preserves state and verifies the copy against a retained manifest hash.
A [restore exercise](installation-state.md#restore-into-a-separate-installation)
reopens the copied verification and publication history in a separate installation.

## Isolated execution and repair investigation

The case can also run inside a constrained Linux container, including consumer
compilation. The host controller enforces a fixed execution policy, captures bounded
output and removes the container. See [isolated execution](isolated-execution.md).

Final execution records and exported evidence are automatically retained in a
local [evidence store](evidence-storage.md), outside Maven build output.
The isolated-run command also keeps a [durable attempt journal](execution-recovery.md)
with cancellation and explicit recovery after controller interruption.
Each new scripted attempt receives a narrowly scoped, expiring local execution
permission that can be [revoked while running](execution-authorization.md).

A separate [host-side model broker](model-credential-broker.md) supports scoped
OpenAI calls while keeping the credential outside workers. Its opt-in connectivity
check does not perform an investigation or alter compatibility results.

The host can expose [registered investigation tools](investigation-tools.md)
for bounded input reads and fixed test requests, with retained evidence and retry
deduplication. A [bounded consumer investigator](consumer-investigator.md)
now uses those tools to inspect the curated case and return cited advisory findings
or abstain. A separate [candidate generator](repair-candidates.md) can propose
scoped source changes in an isolated source-only checkout. A separate
[protected verifier](protected-repair-execution.md) now compiles and executes
registered candidates in isolated containers while the host owns fixture state
and assertions. Results remain limited to the declared synthetic scenarios.

The [repair evaluator](repair-evaluation.md) now distinguishes fixed, remaining
and new failures in supplied evidence. The case report applies it to the historical
reference patch: two regressions fixed, two remaining and one passing control.

A separate opt-in [investigation evaluation](investigation-evaluation.md)
records completion and abstention under three controlled evidence-availability
conditions, keeping operational failures separate from model decisions.

A second [subscription-period case](../cases/stripe-subscription-periods-2025-07-30/README.md)
executes authored controls against eight synthetic scenarios. It distinguishes
item-aware repairs from first-item and minimum/maximum substitutions. A bounded
[subscription candidate generator](subscription-candidates.md) now proposes
one repair or abstains from retained execution evidence. A [subscription investigator](subscription-investigation.md)
now adaptively reads that evidence and can pass identity-bound advisory findings to generation.
A [repeated repair evaluation](subscription-repair-evaluation.md)
now records per-trial repairs, abstentions and operational failures on this case;
broader repair-quality evaluation remains pending.

A separate [full subscription workflow suite](subscription-investigated-repair-evaluation.md)
now repeats fresh investigations, identity-bound generation and protected verification,
retaining stage outcomes and model-record identities.
A [customer-sources repair suite](customer-repair-evaluation.md) now repeats
fresh investigations, generation and protected verification with retained stage
outcomes. A [repeated missing-evidence suite](missing-evidence-evaluation.md)
now withholds required source or execution access in fresh investigations on both
cases. Their abstention reasons now have a [recorded claim-level review](missing-evidence-review.md);
sufficient-evidence findings now have a [bound review and acceptance report](milestone-3-results.md).
The declared two-case exercise meets its criteria with one investigation excluded
from acceptance for an unsupported executor-scope explanation. This closes the
bounded single-investigator milestone without certifying a migration or release.

The subscription [host-side result protocol](subscription-period-protocol.md) now validates
consumer responses against separately held expectations. A container adapter now
compiles subscription consumer source with host-owned assertions. Supplied source
pairs can now be registered for durable three-way verification, cancellation and
interruption recovery.

## Agent coordination and the two-case evaluation

A host can now register [isolated consumer tasks](consumer-tasks.md), each
with separate captured inputs, investigator history, broker/execution records and
expiring task permission. A [bounded parallel scheduler](parallel-investigations.md)
now runs fresh tasks with fixed membership, shared call reservations and retained
child outcomes. Tasks reuse the two existing case adapters. A bounded
[coordinator review](coordinator-review.md) can now inspect captured completed
investigations, record unresolved possible conflicts and propose inert follow-up
questions. A separate host-authorized [follow-up dispatcher](follow-up-dispatch.md)
can run selected questions in fresh bounded tasks, retaining response lineage and
usage. A separate read-only [reconciliation review](follow-up-reconciliation.md)
can assess question coverage and link fresh claims to earlier claims while preserving
unresolved conflicts. These assessments remain advisory; the separate comparison
protocol measures recorded outcomes. An [offline comparison evaluator](coordination-comparison.md)
now retains declared trial denominators, separate reviewed quality, resource use and
paired outcomes. A [shared trial runtime](coordination-runtime.md) now captures
common evidence and provides policy-bound registration, whole-trial deadlines and
inclusive call/trace accounting. A [deterministic comparison adapter](coordination-diagnostics.md)
now derives recorded scenario and synthetic projection diagnostics through that
runtime, with zero model calls and separately pending quality review. A
[single-agent comparison adapter](coordination-single-agent.md) now investigates
both captured cases in one adaptive context under the same runtime budget, with
cited final dossiers and no automatic quality acceptance. An
[independent-worker adapter](coordination-independent-workers.md) now runs
separate case contexts concurrently in fair rounds, sharing the same call pool
and preserving partial dossiers without model aggregation. The
[captured-team review boundary](coordination-team-review.md) now validates
case-bound inert follow-up questions and unresolved conflicts while retaining
original claims. Its cumulative budget allocation keeps every team stage within
one declared ceiling. A [durable team runner](coordination-team-runner.md)
now executes the original investigations and coordinator review under that same
pool and deadline, with sealed recovery and a retained partial-stage report.
The [complete captured-team adapter](coordination-team-comparison.md) adds fresh
case-scoped follow-ups and reconciliation under the same pool and deadline, retaining
earlier claims and exporting unreviewed final dossiers with inclusive accounting.
Adapter completion establishes no semantic acceptance or routing decision; the
separate campaign review below judges the recorded answers.

A [frozen campaign registration](coordination-campaign.md) now binds the four
compiled policies, captured inputs, rubric, shared limits and all twelve ordered
trial slots before measurement. It registers comparison metadata without dispatching
participants or establishing finding quality.

An [ordered campaign controller](coordination-campaign-execution.md) now maps
each fixed slot to one recoverable trial, validates inclusive participant accounting
and seals all operational records without choosing retries or renewing deadlines.
Separate [sealed review-input inventories](coordination-review-packets.md)
now bind every final dossier, original/fresh team claim and captured evidence,
keeping uncited claims and conflicts available. A separate
[claim-level semantic review](coordination-semantic-review.md) now judges the
frozen campaign against its unchanged rubric, preserving incomplete criteria and
unsupported or unresolved assertions. The [paired quality/resource report](coordination-results.md)
now retains all twelve trials, their costs in recorded units and unestablished
quality blocks; it selects no routing rule.

A separate [scoped routing command](coordination-routing.md) now recommends
diagnostics first with mandatory maintainer review for matching recorded conditions.
Changed conditions have no automatic route. The command is read-only and grants
no execution or migration approval. [Milestone 4 acceptance](milestone-4-status.md)
remains open because useful coordination has not been established by this comparison.

## Invoice evidence and protected execution

A separate [invoice subscription identity workload](../cases/stripe-invoice-subscription-2025-03-31/README.md)
now defines source rights, primary-source provenance and an authored joint business
oracle for webhook and reconciliation consumers. Separate [host assertions and
ordered ledger checks](invoice-renewal-host-checks.md) now preserve normalized
outputs, duplicate/conflicting effects and incomplete executions. A [pinned fixture
registration](invoice-renewal-fixtures.md) now holds raw synthetic sources and
separate answers for the four rollout version vectors. Its partial-coverage gate
blocks full-case use until the remaining scenario families and controls are
registered. A separately pinned association corpus adds expansion on either path,
two subscriptions for one customer, standalone invoices and quote origins for both
versions. A separately pinned refusal corpus adds eight missing-association variants
and three authored contradictory-parent controls. A separately pinned delivery
corpus adds repeated events/retrievals and preexisting/fresh association conflicts
for both versions, preserving receipts and the first ledger value. A separately
pinned state corpus adds absent/failed lookup evidence, inactive state and wrong
customer/subscription controls for both versions, retaining the known invoice
association and specific refusal reasons. A separately pinned unpaid corpus adds
open invoices with fresh and preexisting ledgers in both versions. It retains
`NOT_PAID` facts and existing effects; its open invoice inside an `invoice.paid`
snapshot is an authored rejection control, not a claimed provider event. The six
corpora are preserved unchanged. A seventh, separately pinned old-delivery corpus
keeps an Acacia event after a declared Basil endpoint upgrade, with Basil requests
and state evidence. It distinguishes a declared legacy adapter from an absent
adapter: the blocked webhook has no consumer fact or execution observation,
while successful reconciliation remains visible. All fifteen scenario families
are represented. A separate [admission and incomplete-execution control suite](invoice-renewal-boundary.md)
now checks source/identity/version binding and host-supplied verification states
before oracle construction, preserving blocked inputs separately from incomplete
consumer exchanges. Those verification states are authored test conditions;
they do not establish cryptographic signature or actual adapter verification.

A [complete fixture registry](invoice-renewal-registry.md) now binds all
47 business variants, 188 ordered sequences and 34 boundary controls. It checks
exact variant/control coverage while preserving every constituent identity;
individual partial corpora still block full-case use. This completes authored
fixture registration. [Pinned invoice consumer sources and builds](invoice-consumer-builds.md)
now register both roles with historical SDK/runtime dependencies and six compiler
combinations. Four builds compile; the two unchanged-source upgrades retain their

missing-accessor failures. A [protected invoice execution adapter](invoice-consumer-execution.md)
now compiles and runs both roles in a separate constrained image, with host-owned
assertions for eight exchanges across the four rollout vectors. The two unrepaired
target builds retain compile failures without invented consumer observations.
The original exchanges use authored verification states. A separate
[host signature verifier](invoice-webhook-signatures.md) now authenticates exact
bytes, bounded delivery age and active rotating keys, with scoped receipts that
cannot replace adapter or business checks. One additional signed synthetic
container exchange retains host-only signature evidence. An
[isolated adapter verifier](invoice-webhook-adapters.md) now observes safe
parsing with both pinned SDKs and an explicitly selected Acacia companion under
a Basil main SDK. Actual receipts replace authored adapter flags at the new
admission boundary; absent adapters and incomplete checks remain blocked.

A separate [versioned business source registration](versioned-invoice-business-builds.md)
now compiles a Basil main consumer and explicit Acacia companion on separate
SDK classpaths, importing the unchanged consumer policy. This grants no execution
authority. A separate [protected mixed-version executor](versioned-invoice-business-execution.md)
now requires both observed verifier receipts, compiles both components in the
isolated image and checks one authenticated old delivery against the host oracle.
Missing companions stay blocked; compiler/runtime failures and interruptions
remain unevaluated. A [business coverage driver](invoice-business-coverage.md)
now accounts for all 47 variants and 100 distinct deliveries, retaining actual
consumer observations and the missing-adapter block in separate records.

A separate [ordered ledger runner](invoice-ordered-coverage.md) replays those
captured observations through all 188 registered orders, retaining 312 positions,
initial/final effects and distinct missing-adapter blocks. Replay creates ledger
receipts without dispatching consumers again. A [shared invoice-case capture](invoice-case-coverage.md)
now binds these stages and all runtime boundary controls to one captured registry,
source/build closure and image. Complete synthetic execution coverage remains
separate from joint comparison, semantic acceptance and coordination benefit.

## Invoice coordination evaluation

A [shared comparison-input bundle](invoice-comparison-inputs.md) now discloses
captured sources, synthetic inputs and observed facts through bounded paged reads,
with protected expectations and grading results kept outside that view. A
[shared invoice read boundary](invoice-comparison-runtime.md) now registers
counted metadata/catalog/text reads under fixed participant scopes and one durable
deadline, with model access blocked by the read-only entry point. A separate
[single-context invoice investigator](invoice-single-agent.md) now selects
bounded evidence pages and returns cited advisory findings or abstention under
the shared call/read limits. A [deterministic invoice baseline](invoice-diagnostics.md)
uses the same read boundary for reproducibly selected recorded-fact diagnostics,
with unread evidence and unreviewed quality explicit. Separate
[independent invoice workers](invoice-independent-workers.md) now investigate
the two consumer roles concurrently under one budget, preserving both dossiers
without model aggregation. An [invoice coordinator review boundary](invoice-team-review.md)
now preserves those original claims and validates inert role-bound questions and
unresolved possible conflicts. A [durable invoice review runner](invoice-team-runner.md)
now executes original investigations and coordinator review with sealed recovery
under the common budget. A [complete invoice team adapter](invoice-team-comparison.md)
now executes selected fresh follow-ups and final joint reconciliation, preserving
all prior outcomes and exporting one unreviewed trial. Separate
[invoice review-input packets](invoice-review-inputs.md) now bind all four
selected operational arms, the protected rubric/contract and full claim lineage.
Separate [invoice claim-review records](invoice-semantic-review.md) now bind
supplied judgments and explicitly pending work, with claim anchors, provenance and
conservative descriptive gates. A [complete descriptive invoice review](invoice-review-results.md)
now records all 217 units and 24 criterion judgments, preserving an unsupported
scope assertion and all incomplete task outcomes. No arm meets every declared
gate. A separate [invoice campaign registration](invoice-campaign.md) now
freezes the existing four policies, protected rubric/contract and all twelve
ordered slots before new measurement. Registration grants no trial capability.

An [ordered invoice controller](invoice-campaign-execution.md) now binds each
slot to one recoverable trial, preserving failed/uncertain outcomes and inclusive
accounting. A [separately frozen measured campaign](invoice-campaign-measurement.md)
now records all twelve fresh trials and their participant/resource accounting.
A [campaign-bound review-input command](invoice-campaign-review-inputs.md)
now binds all twelve original slots, including rejected responses and uncertain
broker outcomes, without running participants or grading advice.

A [campaign-bound claim-review command](invoice-campaign-claim-review.md)
now creates explicitly pending records and checks supplied anchored judgments
under the unchanged rubric, preserving failed/uncertain trials and historical
errors. A [complete campaign claim inspection](invoice-campaign-review-results.md)
now reviews all 521 units and 72 criteria, preserving unsupported assertions,
interpretive uncertainty and every failed/missing answer. No trial satisfies
every declared review gate. The [paired invoice report](invoice-campaign-results.md)
now preserves all twelve original trials, inclusive resources and distinct
quality/timing/usage denominators. Its bound, read-only comparison selects no
winning architecture or routing promotion; Milestone 4 acceptance remains open.

## Revised invoice evaluation

A [structural protocol diagnosis](invoice-protocol-follow-up.md) now identifies
recorded read/citation and completion gaps and defines prospective changes.

A pure [structural readiness inspector](invoice-readiness.md) now reports
missing/gapped reads and citable page IDs from supplied metadata, while preserving
version 1 behavior. A separately admitted [prefix catalogue](invoice-prefix-catalogue.md)
now supports bounded, counted navigation over the same capture. A pure
[v2 decision/context contract](invoice-v2-contract.md) validates owned captured
pages, explicit public requirements and scheduling disclosures. A separately
identified [v2 runtime/broker boundary](invoice-v2-admission.md) now admits
explicit scoped grants under the existing ceilings; old factories remain closed
to v2 protocols. A separate [single-context v2 investigator](invoice-single-agent-v2.md)
now uses owned-read context, prefix lookup and host-validated structural finishes.
A separate [independent-worker v2 adapter](invoice-independent-workers-v2.md)
now runs both role contexts with shared scheduling, owned readiness and verbatim
partial outputs. A pure [v2 coordinator review boundary](invoice-team-review-v2.md)
now preserves original claims and missing work, validates owned references and
selects inert questions under the existing stage arithmetic. A separate
[coordinator v2 admission path](invoice-team-v2-admission.md) now binds scoped
worker/review grants, broker routing and retained recovery. A separate
[durable v2 runner](invoice-team-runner-v2.md) now executes original workers,
seals their histories and records coordinator review under the same trial limits.

A pure [follow-up v2 contract](invoice-follow-up-v2-contract.md) now binds
selected role questions and exact anchors to fresh owned-read contexts and
structural finishes. A separate [follow-up v2 admission path](invoice-follow-up-v2-admission.md)
now binds original, review and fresh role permissions with strict broker routing
and retained recovery. A [durable follow-up v2 runner](invoice-follow-up-runner-v2.md)
now authenticates original/review stages and executes only selected fresh questions
with owned histories and shared limits. A pure [final reconciliation v2 contract](invoice-reconciliation-v2-contract.md)

now preserves original/fresh lineage and unresolved conflicts, validates owned
joint context and checks advisory finishes. A separate [final-review admission path](invoice-reconciliation-v2-admission.md)
now binds scoped grants, strict broker routing and retained recovery under the
same whole-trial limits. A [durable full v2 team adapter](invoice-team-comparison-v2.md)
now authenticates sealed source stages, executes owned final review and closes
inclusive accounting with one unreviewed comparison output. A separately bound
[deterministic v2 adapter](invoice-diagnostics-v2.md) uses the unchanged fixed
rules under the current task and read limits, reconstructing reports from owned
runtime pages. A separate [v2 campaign registration](invoice-campaign-v2.md)
now freezes the common task, contract/policy identities, unchanged rubric and all
twelve ordered slots without participant dispatch. An [ordered v2 controller](invoice-campaign-v2-execution.md)
now routes each slot to its scoped adapter, binds the selected runtime and retains
recovery and inclusive accounting. A [transient v2 review inspector](invoice-review-inputs-v2.md)
now authenticates four selected retained arms and inventories their available
answers, original/fresh lineage and broker outcomes without dispatch or grading.

A separate [v2 campaign review publisher](invoice-campaign-review-inputs-v2.md)
now seals all twelve slots, the frozen task/rubric and available review units with
explicit campaign and inspector runtime identities. Separate [v2 claim-review records](invoice-campaign-claim-review-v2.md)
now retain pending work and verify supplied anchored judgments, nested final
coverage and conservative gates with a separately selected review engine.

A separate [bound v2 paired comparison](invoice-campaign-comparison-v2.md)
now exports completed supplied reviews without altering original trials, retaining
failed/unknown outcomes and exact evaluator identities. Revised measurement and
semantic inspection remain pending; mechanical bindings do not establish quality.
