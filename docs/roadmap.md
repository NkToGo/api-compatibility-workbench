# Development roadmap

The milestones below describe planned capabilities and their acceptance criteria.

## Milestone 1 — Establish a trustworthy compatibility case

1. **Implemented:** define supported input shapes and evidence conclusions; implement
   immutable identities and deterministic assessment rules with focused tests.
2. **Curated:** [Stripe customer-sources transition](../cases/stripe-customer-sources-2020-08-27/README.md)
   with source rights, pinned versions and expected behavior reviewed against
   provider and consumer sources separately from the historical repair.
3. **Implemented:** [execute the isolated consumer methods](stripe-case-runner.md)
   against baseline, unrepaired target and upstream reference; retain local
   evidence, exact input identities and derived assessments.
4. **Implemented:** [offline case/result view](case-report.md) showing both
   comparisons, per-scenario coverage, unresolved issues and expandable evidence.

Acceptance: an actual demonstrated difference or an honest unresolved result for
the curated case. Domain unit tests alone do not meet this milestone's acceptance.

The runner demonstrates four failing upgrade scenarios and two remaining failures
in the historical patch, with all five baseline checks passing. The generated
view exposes these recorded outcomes and their coverage limits.

## Milestone 2 — Make execution safe and recoverable

1. **Implemented for the curated case:** [constrained container execution](isolated-execution.md)
   with immutable image inputs, blocked egress, resource limits, bounded output
   and cleanup verification. Arbitrary consumer code remains unsupported.
2. **Implemented locally:** [append-only evidence storage](evidence-storage.md)
   for final execution records, exported artifacts and provenance, with integrity
   verification, atomic publication and explicit retention limits.
3. **Implemented on one host:** [durable attempt registration, cancellation and recovery](execution-recovery.md)
   with ownership leases, orphan cleanup and idempotent finalization without replay.
4. Add credential brokering and test interruptions, expiry and revoked access:
   - **Implemented locally:** [scoped execution permission](execution-authorization.md),
     expiry and persistent revocation, with live-worker stop checks and preserved history.
   - **Implemented for model calls:** a [host-side credential broker](model-credential-broker.md)
     with exact request grants, bounded transport, sanitized results and no automatic
     replay after ambiguous dispatch. Workers never receive the API credential.

Acceptance: interrupted execution and revoked authorization recover or stop without
losing evidence, leaking permissions or repeating unsafe actions.

The current local boundary meets this acceptance for the curated offline worker
and bounded model calls. Tests cover live revocation, expiry and controller death.
Multi-user authorization, managed secret storage and provider-specific action
adapters remain part of their later integration and operational milestones.

## Milestone 3 — Add adaptive consumer investigation

1. **Implemented for the curated case:** [narrow read and test tools](investigation-tools.md)
   over captured registered inputs, with bounded access, deduplicated test requests
   and verified input-to-result identity.
2. **Implemented for the curated case:** [one investigating agent](consumer-investigator.md)
   with adaptive tool selection, cited advisory findings, abstention and bounded
   model requests. Repair-quality evaluation remains part of step 4.
3. **Implemented for the extracted consumer:** [scoped repair candidates](repair-candidates.md)
   in isolated source-only checkouts, with exact replacements, receipt binding and
   unverified artifact manifests. Full repository checkout support remains later work.
4. Verify against protected expectations and establish an evaluation baseline:
   - **Implemented:** [repair evaluation rules](repair-evaluation.md) for three-way
     evidence, with a historical reference baseline and explicit unresolved results.
   - **Implemented for the extracted case:** [isolated candidate execution](protected-repair-execution.md)
     with host-owned observations, adversarial checks and interruption recovery.
   - **Implemented:** an authored complete-repair control using explicit source-list
     retrieval, alongside historical controls. This validates the test adapter's
     ability to observe a complete repair; it does not measure model accuracy.
   - **Implemented:** [controlled evidence-availability trials](investigation-evaluation.md)
     for investigation completion and abstention, with operational failures kept
     separate. These use one case and do not measure semantic or repair accuracy.
   - **Implemented:** bounded unavailable-tool retries with preserved legacy sessions
     and per-trial usage counts for evaluating evidence-handling efficiency.
   - **Complete for the declared exercise:** the [two-case acceptance report](milestone-3-results.md)
     meets the repair and supported-abstention criteria with one investigation
     blocked from acceptance for an unsupported executor-scope explanation.
   - **Implemented:** a distinct [subscription-period case](../cases/stripe-subscription-periods-2025-07-30/README.md)
     with independently declared application expectations and executable authored
     repair controls. Broader generated repair measurement remains pending.
   - **Implemented:** a [host-side subscription result protocol](subscription-period-protocol.md)
     that keeps assertions outside candidate output and rejects invalid exchanges.
   - **Implemented:** subscription consumer compilation and protocol transport inside
     the existing constrained repair container, with host-owned assertions.
   - **Implemented:** durable subscription verification of supplied source pairs,
     including captured identities, three-way evaluation, cancellation, revocation
     and no-replay recovery.
   - **Implemented:** [bounded subscription candidate generation](subscription-candidates.md)
     from retained execution evidence, with abstention, inert source artifacts and
     separate manifest-bound verification. Repair-quality/abstention trials across
     cases remain pending.
   - **Implemented:** [repeated subscription repair trials](subscription-repair-evaluation.md)
     with fixed budgets, durable child mappings, separate operational/behavioral
     outcomes and token counts. These repeat one known case and do not establish
     held-out accuracy or abstention correctness.
   - **Implemented:** [adaptive subscription investigation](subscription-investigation.md)
     over retained source, application policy and baseline/target observations,
     reusing the bounded runtime without exposing previous candidate results or
     dispatching new execution.
   - **Implemented:** subscription investigation-to-generation handoff with captured
     session, findings, context and event identities; changed records stop unfinished
     generation or new verification. Abstained and failed investigations are blocked.
     Advisory findings do not replace protected execution conclusions.
   - **Implemented:** [repeated full subscription workflow trials](subscription-investigated-repair-evaluation.md)
     with fresh retained-evidence investigations, identity-bound one-shot generation,
     separate protected verification and retained model-record inventories.
     Sufficient-evidence findings have bound review and blocked-trial acceptance
     handling in the combined report.
   - **Implemented:** [repeated customer-sources trials](customer-repair-evaluation.md)
     with fresh bounded investigations, one-shot generation and separate protected
     verification. Durable stage mappings retain failed trials and completed-response
     usage; sufficient-evidence findings have bound review in the combined report.
   - **Implemented:** complete registered synthetic response evidence in customer
     repair generation, with pinned SDK source-list implementation evidence and
     expectation/fixture identity checks before and after dispatch. Earlier
     candidate requests and trial outcomes remain unchanged.
   - **Implemented:** [repeated two-case missing-evidence investigations](missing-evidence-evaluation.md)
     with fresh contexts, blocked source/execution aliases, sealed trial inputs and
     retained operational failures. Decision checks do not establish supported
     explanations.
   - **Implemented:** [bound claim-level review of missing-evidence explanations](missing-evidence-review.md)
     with per-summary/finding judgments against recorded tool evidence, complete
     claim coverage and an offline metadata checker. All 12 reviewed abstention
     reasons are supported within the recorded scope. The combined acceptance
     report also completes sufficient-evidence review, retaining rejected claims.

Acceptance: useful repairs and correct abstentions measured against curated cases.

The [acceptance checklist](milestone-3-acceptance.md) defines the completed sequence,
fixed trial conditions and exit thresholds. Milestone 3 is complete for that bounded
exercise under the recorded model-assisted review and explicit exclusion. Further
provider families and automatic repair-feedback loops remain outside its scope.

## Milestone 4 — Coordinate multiple investigations

1. **Implemented for the two curated cases:** [isolated consumer tasks](consumer-tasks.md)
   with sealed input snapshots, separate agent/broker/execution stores, exact-model
   admission grants, expiry/revocation and interruption recovery. Subscription
   tasks remain retained-only; customer tasks reuse the constrained container.
   This is a trusted-host boundary, not multi-user or host-process isolation.
2. **Implemented on one trusted host:** [bounded parallel adaptive investigations](parallel-investigations.md)
   with fixed membership, at most two concurrent investigators, shared durable call
   reservations, root admission/revocation and no-replay child recovery. Aggregate
   completion is an orchestration outcome, not a semantic or compatibility verdict.
3. Add coordinator follow-up and explicit contradiction handling:
   - **3a implemented on one trusted host:** [adaptive coordinator review](coordinator-review.md)
     of captured completed investigations, cited inert follow-up proposals and
     unresolved possible-conflict records. The coordinator cannot grant execution
     access, dispatch work or turn model agreement into a compatibility verdict.
   - **3b1 implemented on one trusted host:** [dispatch selected follow-up questions](follow-up-dispatch.md)
     in fresh tasks with independent permissions, a shared bounded call budget,
     controlled child ownership and retained proposal/response lineage. Recorded
     child outcomes do not resolve earlier claims or conflicts.
   - **3b2 implemented on one trusted host:** [read-only follow-up reconciliation](follow-up-reconciliation.md)
     with cited question-coverage advice, original/fresh claim links and preserved
     uncertain comparability and unresolved conflicts. Semantic acceptance remains
     separate from valid citations and model agreement. A recorded live review
     completed in eight calls; its answer-completeness wording was blocked by
     a separate semantic spot review. This does not measure coordination benefit.
4. Compare the team with deterministic, single-agent and independent-worker
   configurations, then route workloads according to observed benefit.
   - **4a implemented:** [frozen comparison contract and offline evaluator](coordination-comparison.md)
     with all planned paired slots, separate semantic review, inclusive usage,
     immutable reports and unresolved missing/ambiguous records. Registration and
     evaluator implementation establish no routing conclusion.
   - **4b implemented on one trusted host:** arm adapters with shared inputs and end-to-end budgets.
     **4b1 implemented on one trusted host:** [common captured inputs and trial runtime](coordination-runtime.md)
     with policy-bound registration, whole-trial deadlines, shared durable call
     reservations and trace accounting.
     **4b2 implemented:** [deterministic diagnostics](coordination-diagnostics.md)
     through the shared runtime, with recorded outcomes, synthetic projection
     checks, retained partial/unresolved results and no model calls. Source
     control-flow analysis and semantic acceptance are not established by these rules.
     **4b3 implemented:** [one multi-case adaptive agent](coordination-single-agent.md)
     through the shared runtime, with bounded page disclosure, a full-budget loop,
     same-case citations, retained no-replay recovery and unreviewed final dossiers.
     **4b4a implemented:** [independent case workers](coordination-independent-workers.md)
     with concurrent fair rounds, isolated case contexts, a shared full-budget
     pool, sealed no-replay recovery and deterministic partial-output aggregation.
     **4b4b implemented:** coordinated-team comparison adapter under the
     same pool. **4b4b1 implemented:** [captured-team review boundary](coordination-team-review.md)
     with case-bound inert question selection, retained original claims, unresolved
     conflicts and cumulative stage-allocation arithmetic.
     **4b4b2 implemented:** [durable original-worker and coordinator-review execution](coordination-team-runner.md)
     through the shared runtime, including sealed stage transitions, cumulative
     budget enforcement and no-replay recovery. The retained result is a prefix;
     its pending stages remain visible in historical prefix reports.
     **4b4b3 implemented:** [fresh scoped follow-ups, reconciliation and unreviewed
     comparison export](coordination-team-comparison.md), with original/fresh lineage,
     unresolved conflicts and a complete implementation policy. No paired campaign
     or semantic acceptance is established by adapter completion.
   - **4c implemented for the known-case campaign:** fixed paired measurement and bound semantic acceptance review.
     **4c1 implemented:** [frozen campaign registration](coordination-campaign.md)
     with four compiled policies, the exact rubric/input snapshots, common limits,
     all twelve ordered slots, sealed metadata and explicit interruption recovery.
     **4c2 implemented:** [ordered fresh-trial execution](coordination-campaign-execution.md)
     with retained mappings, no-replay recovery, inclusive participant accounting
     and sealed unreviewed records. **4c3a implemented:** [sealed review-input inventories](coordination-review-packets.md)
     for every final dossier and all original/fresh team lineage, preserving conflicts
     and uncited claims. **4c3b implemented:** [bound claim-level semantic reviews](coordination-semantic-review.md)
     of all 24 outputs under the unchanged rubric, preserving unsupported earlier
     claims, unresolved assertions and incomplete criteria. **4c3c implemented:**
     [report paired outcomes, latency and resource use](coordination-results.md)
     with bound reviewed exports and preserved unresolved claim gates.
     Review inventories alone establish no quality or coordination benefit.
   - **4d implemented:** [scoped diagnostics-first routing](coordination-routing.md)
     for matching supplied conditions, with mandatory review, out-of-scope rejection,
     preserved uncertainty and no automatic adaptive escalation or execution grant.
   - **4e in progress:** separately identified acceptance work, preserving simpler
     baselines and unchanged historical evidence. **4e1 defined:**
     [invoice subscription identity across webhook/reconciliation consumers](../cases/stripe-invoice-subscription-2025-03-31/README.md),
     with primary-source provenance, rights and an authored business oracle held
     independently from future candidate implementations. No executable new case
     or coordination benefit exists yet. **4e2a1 implemented:** [normalized host
     assertions and a pure renewal ledger](invoice-renewal-host-checks.md), preserving
     incorrect outputs, duplicates, both arrival orders, conflicts and incomplete
     execution. **4e2a2 in progress:** versioned synthetic fixtures, independently
     held expectations and integrity/coverage checks. **4e2a2a implemented:**
     [pinned raw fixtures and separate answers for the four rollout vectors](invoice-renewal-fixtures.md),
     with each path alone, both arrival orders and a blocking partial-coverage gate.
     **4e2a2b implemented:** the remaining eleven scenario families, required edge
     variants and admission/incomplete-execution controls, then full coverage checks.
     **4e2a2b1 implemented:** separately pinned association fixtures for expansion
     on either path, multiple subscriptions, standalone and quote origins in both
     versions, with each path alone and both whole-path arrival orders. The original
     rollout corpus remains unchanged. **4e2a2b2 in progress:** missing and
     contradictory association, duplicate/conflicting delivery, unavailable state,
     unpaid invoices and old-delivery variants, split further as needed.
     **4e2a2b2a implemented:** separately pinned missing/contradictory association
     fixtures, including absent versus null fields, guarded parent rejection and
     forty-four per-path/both-order sequences. Shared variant registration preserves
     all prior association identities. **4e2a2b2b implemented:** separately pinned
     duplicate delivery and preexisting/fresh association conflicts in both versions,
     with twenty-four ordered sequences, retained receipts and preserved first ledger
     values. Prior association and refusal identities remain unchanged.
     **4e2a2b2c implemented:** separately pinned unavailable subscription-state
     variants in both versions, distinguishing absent and failed lookup evidence,
     inactive state and wrong customer/subscription. Forty ordered sequences
     preserve known associations and specific reasons without inventing active
     state. All prior fixture identities remain unchanged.
     **4e2a2b2d implemented:** separately pinned open-invoice variants with fresh
     and preexisting ledgers in both versions. Sixteen ordered sequences preserve
     `NOT_PAID` facts, known associations and prior effects. The webhook open-invoice
     snapshot is an authored rejection control, not an alleged provider event.
     All prior fixture identities remain unchanged.
     **4e2a2b2e implemented:** separately pinned old-delivery variants with an
     Acacia event and declared Basil endpoint/request upgrade. Declared legacy
     adapter coverage retains the original event version; an absent adapter blocks
     the webhook without inventing a consumer result, preserving reconciliation
     facts. All prior fixture identities remain unchanged.
     **4e2a2b3 implemented:** [host admission and incomplete-execution controls](invoice-renewal-boundary.md)
     with separately pinned source/version/identity and authored verification-state
     conditions. Blocked inputs have no oracle or consumer observation; admitted
     incomplete exchanges retain `NOT_EVALUATED` observations and no effects.
     Protocol failures and wrong/unbound facts remain distinct, preserving successful
     evidence from the other path. Signature/adapter verification and actual consumer
     execution remain pending. **4e2a2b4 implemented:** a
     [combined registry and complete variant/control coverage gate](invoice-renewal-registry.md)
     binds all 47 business variants, 188 ordered sequences and 34 boundary controls
     with exact corpus/variant/delivery/order coverage, preserving constituent
     identities and blocked paths. This closes fixture registration; every partial
     corpus still rejects full-case use. It establishes no consumer execution,
     authentic signature/adapter verification or campaign acceptance.
     **4e2b in progress:** versioned Java consumers and baseline/target execution.
     **4e2b1 implemented:** [pinned consumer sources and SDK build matrix](invoice-consumer-builds.md)
     with independently selected webhook/reconciliation identities and a registered
     six-artifact runtime closure. Actual compilation retains four successful builds
     and two unchanged-source upgrade failures. The host compiler executes no
     consumer code and supplies no behavioral observation or worker permission.
     **4e2b2 implemented:** [constrained invoice execution and host-owned transport](invoice-consumer-execution.md)
     run both registered roles across the four rollout vectors, retaining eight
     actual synthetic exchanges and both unchanged-source target compiler failures.
     Authored admission states establish no cryptographic authentication. Real
     signature/legacy-adapter verification and full business/joint execution follow
     in separate changes. **4e2b3a implemented:** [host-owned webhook signature verification](invoice-webhook-signatures.md)
     authenticates exact bytes, bounded delivery age and active rotating keys, with
     scope-bound receipts at admission and host-only execution evidence. Existing
     authored states retain their authority; no historical fixture is reclassified.
     **4e2b3b implemented:** [observed version-specific and legacy SDK parsing](invoice-webhook-adapters.md)
     runs fixed isolated parsers after actual authentication, preserving the main
     SDK and explicit companion selection with bound receipts. Missing adapters,
     parser refusal and incomplete execution stay distinct. This adds no mixed-version
     business consumer to the frozen build matrix. **4e2b4 in progress:** explicit
     version-aware business execution and full business/ordered joint coverage.
     **4e2b4a implemented:** a separate [versioned business source catalog](versioned-invoice-business-builds.md)
     captures and compiles the Basil main consumer and Acacia companion on separate
     SDK classpaths, importing the unchanged pinned policy. Compiler facts grant no
     dispatch authority and leave the original six-build matrix intact.
     **4e2b4b implemented:** [protected mixed-version business execution](versioned-invoice-business-execution.md)
     requires both observed verifier receipts, retains separate compiler facts
     and SDK runtimes, and checks the authenticated old-delivery business fact
     through the host oracle. Missing adapters remain pre-dispatch blocks;
     incomplete or poisoned execution cannot become a passing observation.
     **4e2b4c implemented:** business delivery, ordered ledger and boundary
     coverage components. Shared full-case capture follows separately.
     **Business deliveries implemented (4e2b4c1):** the [business coverage driver](invoice-business-coverage.md)
     executes the 100 distinct deliveries across 47 variants, with observed
     webhook verification, protected consumers, typed host observations and
     create-only records. The absent companion remains a separate block.
     **Ordered host-ledger replay implemented (4e2b4c2):** the [ordered runner](invoice-ordered-coverage.md)
     applies captured typed observations through all 188 orders and 312 positions,
     retaining intermediate receipts, initial/final effects and missing-adapter
     blocks. Replay does not dispatch consumers per position or promote serialized
     verdicts into observations. Boundary execution controls follow separately;
     business and ordered coverage still cannot satisfy the full-case gate.
     **Runtime admission controls implemented (4e2b4c3a):** the
     [boundary admission driver](invoice-boundary-admission-coverage.md) checks all
     24 rejection controls and two healthy admissions using actual signature and
     SDK parser receipts, with separately identified derived schema refusal,
     independent runtime expectations and create-only records. The eight consumer
     execution controls and all 102 boundary placements remain pending; this
     admission-only stage cannot satisfy the full-case gate.
     **Runtime execution controls implemented (4e2b4c3b):** the
     [consumer execution driver](invoice-boundary-execution-coverage.md) runs the
     eight admitted fault controls and two healthy consumers through actual
     verification, compilation and protected transport. Fixed source wrappers
     retain the original consumer computation; actual interruptions, protocol
     errors and incorrect facts stay distinct from the control verdict. All 102
     boundary placements and combined boundary coverage remain pending.
     **Ordered boundary coverage implemented (4e2b4c3c):** the
     [boundary replay](invoice-boundary-coverage.md) binds the original typed
     admission/execution runs and checks all 102 placements and 170 positions,
     retaining 98 receipts, 72 blocks and actual failed/incomplete assertions.
     Replay dispatches no additional consumers; matching final effects cannot
     hide gaps or interruption. Shared full-case capture remains separate work.
     **4e3 in progress:** joint captured evidence, comparison adapters and quality
     review, split into reviewable changes. **4e3a implemented:** a
     [shared full-case execution capture](invoice-case-coverage.md) binds all five
     component runs to one captured registry, source/build closure and image,
     preserving original typed replay sources and failed/incomplete evidence.
     Full-case execution coverage requires every component and no capture stop;
     comparison-adapter integration and semantic review remain pending.
     **4e3b implemented:** [shared invoice comparison inputs](invoice-comparison-inputs.md)
     bind original typed case evidence and captured sources to one immutable
     identity, with bounded catalog/text pages and independently checked disk
     integrity. Protected expected values and grading verdicts stay outside the
     shared view; actual failures, untrusted input claims and incomplete work
     remain available. **4e3c implemented:** a [shared invoice read boundary](invoice-comparison-runtime.md)
     reuses the trial runtime with an immutable opened bundle, separate namespace,
     fixed participants, counted metadata/catalog/text pages and one persistent
     deadline. Invoice model access and unpaged reads remain blocked. This is
     read-tool registration, not a participant adapter run. **4e3d implemented:**
     a [single-context invoice investigator](invoice-single-agent.md) selects
     bounded catalog/text reads, retains cited advisory dossiers or abstention,
     and charges every model operation to the shared trial. Stable requests and
     completed responses survive restart without redispatch. Read-only entry
     points remain closed to model access. **4e3e implemented:** a
     [deterministic invoice baseline](invoice-diagnostics.md) uses the same
     100-read boundary, fixed whole-file selection and disclosed recorded facts,
     retaining unsupported/incomplete evidence, conflicts and unread inventory.
     It makes zero model calls or new consumer dispatches. Operational completion
     does not establish semantic acceptance. **4e3f implemented:**
     [independent invoice workers](invoice-independent-workers.md) investigate
     webhook and reconciliation roles in separate contexts with common input
     availability, fair concurrent rounds and inclusive call/read/deadline limits.
     Verbatim aggregation preserves partial dossiers and missing worker output;
     no manager, cross-worker message or semantic acceptance is introduced.
     **4e3g1 implemented:** an [invoice coordinator review boundary](invoice-team-review.md)
     preserves original role outcomes and every claim, validates bounded
     role-targeted inert questions and retains unresolved possible conflicts.
     Its strict broker protocol requires an explicit participant grant and reuses
     the existing cumulative team-budget arithmetic. **4e3g2 implemented:**
     [durable invoice original investigations and coordinator review](invoice-team-runner.md)
     enforce cumulative stage limits, the sealed original-outcome barrier and
     recovery under one unchanged trial deadline. The retained report is a prefix,
     preserving missing/uncertain work without finalizing or exporting a whole
     team trial. **4e3g3 implemented:** a [complete invoice team adapter](invoice-team-comparison.md)
     registers every stage up front, runs only selected depth-one fresh role
     questions, reconciles one joint advisory dossier and exports inclusive
     trial accounting. Original claims, failed/missing work and unresolved
     conflicts remain visible. **4e3g4 implemented:** [bound invoice review inputs](invoice-review-inputs.md)
     preserve four explicitly selected operational trials, protected rubric/contract,
     final/partial role outputs, all team claims and rejected model responses.
     Existing pilots remain post-hoc review inputs; no paired campaign or
     coordination benefit is established. **4e3g5 implemented:**
     [bound invoice claim-review records](invoice-semantic-review.md) preserve
     pending units/criteria and supplied anchored judgments, reviewer provenance,
     historical errors and conservative descriptive gates. Mechanical validation
     does not establish semantic truth or complete claim inspection.
     **4e3g6 completed:** the [descriptive invoice review](invoice-review-results.md)
     covers all 217 units and 24 criterion judgments, with independent structured
     fact recomputation and retained historical errors/failures. No arm satisfies
     every declared gate. It remains post-hoc and establishes no paired benefit,
     routing change or Milestone 4 acceptance.
     **4e4 completed:** separately freeze/execute ordered paired trials and complete
     bound semantic review/reporting. Do not select workloads or criteria to
     guarantee a team winner; do not promote routing without reviewed benefit.
     **4e4a implemented:** [frozen invoice campaign registration](invoice-campaign.md)
     binds the unchanged four policies, captured input, protected contract/rubric,
     common budgets and all twelve ordered slots, with sealed orphan recovery
     and a separate current-policy admission check. It dispatches no participant.
     Ordered invoice execution, campaign-bound review and paired reporting follow.
     **4e4b implemented:** the [ordered invoice controller](invoice-campaign-execution.md)
     binds fresh slots to exact runtime/adapter records, retained independent
     receipt identities and dispatch-code snapshots, with no-replay recovery and
     inclusive participant accounting. Synthetic controller completion establishes
     no model quality. The measured campaign, campaign-bound review and paired
     reporting remain separate work.
     **4e4c completed:** the [measured invoice campaign](invoice-campaign-measurement.md)
     seals all twelve fresh slots under the unchanged frozen conditions, retaining
     every failed/missing/abstained answer and inclusive participant accounting.
     Credential-free completed replay and mechanical source/trace/usage checks
     establish retained-byte integrity only. Campaign-bound semantic review and
     paired quality/resource conclusions remain next; no routing promotion or
     Milestone 4 acceptance is established.
     **4e4d implemented:** [campaign-bound invoice review inputs](invoice-campaign-review-inputs.md)
     bind all twelve original measured slots and their source/claim lineage,
     preserving rejected model responses, partial worker output and uncertain
     broker outcomes. Independently pinned campaign/packet identities, exact
     publication recovery and credential-free inspection preserve the original
     records. Historical four-arm packets stay post-hoc; campaign claim grading
     and paired quality/resource reporting remain separate next steps.
     **4e4e implemented:** [campaign-bound claim-review records](invoice-campaign-claim-review.md)
     preserve all twelve original slots, pending units and 72 frozen criterion
     entries. The host revalidates independent campaign/packet/review identities
     around shared anchored-claim checking, preserving the legacy post-hoc path.
     Supplied judgments establish binding/gate results only; actual semantic
     inspection and paired quality/resource conclusions remain next.
     **4e4f completed:** the [campaign-bound semantic inspection](invoice-campaign-review-results.md)
     reviews all 521 units and 72 frozen criterion entries, including rejected
     responses, partial reports and uncertain broker outcomes. Independent
     reconstruction checks all three deterministic selections and their recorded
     diagnostic facts. Unsupported assertions, ambiguous scope and omitted
     explanations remain distinct. No trial satisfies the full review gate;
     paired quality/resource reporting remains next, without replacing runs or
     promoting routing or Milestone 4 acceptance.
     **4e4g completed:** a [bound paired invoice report](invoice-campaign-results.md)
     revalidates the exact complete review and all twelve original slots, exports
     version 2 metadata for provided outputs without inventing absent answers,
     and reuses the comparison evaluator through a read-only file mode. Separate
     create-only artifacts retain publication recovery, historical judgments,
     incomplete usage and inclusive resources. The two unestablished quality
     blocks stay outside win/tie counts; their recorded costs and durations stay
     included. No accepted bundle or useful coordination is established.
     **4e5 in progress:** prospectively revise the investigation protocol without
     rewriting the negative campaign. **4e5a completed:** a [structural protocol
     diagnosis and follow-up design](invoice-protocol-follow-up.md) reconstructs
     all fifteen original adaptive investigation contexts, including three
     rejected finishes and all six original-team budget stops. It defines
     candidate readiness, bounded lookup, scheduling and public-task changes;
     these are not a registered new campaign. **4e5b implemented:** a [pure
     versioned readiness boundary](invoice-readiness.md) reports required-read
     gaps and citable own text-page IDs, rejects mixed subjects and conflicting
     artifact metadata, and keeps structural access separate from quality.
     It is not wired into version 1 investigators and grants no access.
     **4e5c implemented:** [bounded prefix catalogue navigation](invoice-prefix-catalogue.md)
     filters the same captured aliases with stable pagination through a separately
     admitted read-only boundary. Prefix queries share the existing read pool,
     retain exact retry identity, reject old-policy/tool expansion and cannot
     dispatch models. **4e5d implemented:** a [pure v2 decision/context contract](invoice-v2-contract.md)
     versions strict actions and public requirements, validates owned captured read
     wrappers, derives bounded readiness/context and distinguishes shared scheduling
     from private turns. **4e5e implemented:** [separately identified v2 runtime/broker
     admission](invoice-v2-admission.md) binds exact policy/build references,
     enforces the unchanged ceilings, routes strict v2 functions and preserves
     charged/uncertain work across interruption. Old factories reject v2 grants
     during registration and recovery. **4e5f implemented:** a [single-context v2
     investigator](invoice-single-agent-v2.md) selects bounded prefix/text reads,
     builds owned readiness/context and validates cited structural finishes.
     Exact replay, rejected candidates and uncertain work remain retained; v1
     records are unchanged. **4e5g implemented:** [independent v2 workers](invoice-independent-workers-v2.md)
     use separate owned contexts, scoped readiness/finish checks, shared fair-round
     scheduling and verbatim partial outputs. Rejected candidates, uncertain work
     and exact recovery remain visible. **4e5h implemented:** a pure
     [v2 coordinator review boundary](invoice-team-review-v2.md) binds declared
     role/task/contract identities, validates owned captured histories, retains
     all claims/outcomes and selects inert anchored questions with unresolved
     conflicts. Its context exposes cumulative stage scheduling without new
     grants or dispatch. **4e5i implemented:** [dedicated coordinator v2 admission](invoice-team-v2-admission.md)
     binds exact worker/review policy references and scoped broker functions in
     a separate namespace, preserving shared ceilings, uncertainty and recovery.
     Earlier factories reject these grants. **4e5j implemented:** a
     [durable v2 original-worker/review runner](invoice-team-runner-v2.md) retains
     owned histories, seals the original-outcome barrier and executes coordinator
     review under one cumulative budget and deadline. Inspection reconstructs
     sealed stages without dispatch; the retained result remains a prefix.
     **4e5k implemented:** a pure [scoped follow-up v2 contract](invoice-follow-up-v2-contract.md)
     recomputes role-bound questions and exact anchors, separates fresh ownership,
     derives cumulative follow-up context and validates advisory finishes without
     granting access or dispatch. **4e5l implemented:** [dedicated follow-up v2
     admission](invoice-follow-up-v2-admission.md) binds original, review and fresh
     role grants with exact broker routing, namespace isolation and retained
     recovery under the common ceilings. **4e5m implemented:** a
     [durable selected follow-up runner](invoice-follow-up-runner-v2.md) authenticates
     sealed original/review sources, dispatches only selected fresh roles with
     owned contexts and finishes, and retains interruption recovery under the
     unchanged cumulative pool and deadline. **4e5n implemented:** a pure
     [final reconciliation v2 contract](invoice-reconciliation-v2-contract.md)
     recomputes question/finish lineage, preserves all outcomes/claims/conflicts,
     validates owned joint context and checks structural advisory finishes.
     **4e5o implemented:** [dedicated final-review admission](invoice-reconciliation-v2-admission.md)
     binds all six allowed contracts, scoped broker routing and retained recovery
     in a separate namespace while keeping earlier hosts closed to final grants.
     **4e5p implemented:** a [durable full v2 team adapter](invoice-team-comparison-v2.md)
     pre-registers fixed six-member scope, authenticates sealed source stages,
     retains owned final review and recovery, and closes inclusive accounting with
     one unreviewed comparison output. **4e5q implemented:** a separately bound
     [deterministic v2 adapter](invoice-diagnostics-v2.md) supplies the current
     public task, preserves the fixed selection/extraction rules and reconstructs
     its output from counted owned runtime pages with durable recovery.
     **4e5r implemented:** a separately identified [v2 campaign registration](invoice-campaign-v2.md)
     freezes the common public task and seven contracts, exact four-arm policies,
     unchanged rubric, protected sources, limits and twelve ordered slots.
     Sealed inspection/recovery creates no trial permission; current-policy checks
     also require the independently expected receipt. **4e5s implemented:** an
     [ordered v2 controller](invoice-campaign-v2-execution.md) binds an explicitly
     selected runtime, routes the three runtime namespaces and four adapters,
     validates task/slot ownership and retains original-clock recovery and inclusive
     participant accounting. **4e5t implemented:** a [transient v2 review inspector](invoice-review-inputs-v2.md)
     authenticates the four retained arms, nested final advice, original/fresh
     lineage and rejected/uncertain responses without writes, dispatch or grading.
     **4e5u implemented:** [campaign-bound v2 review packets](invoice-campaign-review-inputs-v2.md)
     seal all twelve slots, task/rubric identities, frozen chronology and available
     review units with distinct campaign/inspection runtimes and create-only
     recovery. **4e5v implemented:** [v2 claim-review records](invoice-campaign-claim-review-v2.md)
     bind task/campaign/packet identities, initialize all pending units and 72
     criteria, validate supplied nested final coverage and preserve historical
     errors under unchanged gates. Host inspection revalidates full packets and
     selected review binaries. **4e5w implemented:** a separate
     [v2 paired comparison publisher](invoice-campaign-comparison-v2.md) binds
     completed reviews to all twelve original trials, preserves failures and
     incomplete usage, and retains exact evaluator binaries with create-only
     recovery. Revised measurement and semantic inspection remain separate work.
     Existing ceilings, baselines, six review
     criteria and historical failures remain unchanged.

Acceptance: useful coordination on heterogeneous consumers under declared budgets;
no permission leakage or unbounded delegation.

**Acceptance remains open.** The [Milestone 4 status](milestone-4-status.md) records
the gap: all comparison machinery and scoped routing are implemented, but the
known-case campaign did not establish useful coordination. The next acceptance
step is separately frozen work, not a replay or reinterpretation of that campaign.

## Milestone 5 — Complete the maintainer workflow

**Local read-only view implemented:** a [maintainer interface](local-maintainer-view.md)
opens one selected customer-sources report and derives scenario comparisons,
repair outcomes and blocking issues from its observations. It exposes only a
bounded metadata projection and exact input identities. Execution authentication,
current-checkout comparison, maintainer approvals and repository integration are
not implemented in this interface. Milestone 4 acceptance remains open; this
entry point does not establish useful coordination or complete Milestone 5.

1. Register selected repositories through a scoped GitHub App installation.
   A [read-only connection probe](github-repository-connection.md) now verifies
   app/installation/account identities, single-repository token scope and an exact
   commit. It returns a metadata snapshot without source execution or writes.
   Installation provisioning and durable registration remain separate work.
2. Inventory provider, SDK, request and webhook versions and configuration.
   A [selected POM inventory](github-source-inventory.md) now reads explicit paths
   at the verified commit, checks tree/blob identities and reports Stripe SDK
   declarations and local property candidates. Missing, rejected and bounded-out
   files remain visible. A [source-bound configuration inspector](migration-configuration.md)
   now checks operator-declared invoice-case baseline/target versions against
   exact repository/POM identities and retains unknowns and out-of-profile settings.
   These declarations do not establish effective runtime settings. Effective
   Maven configuration, request/webhook evidence and workflow integration remain
   separate work. Opt-in [planning input snapshots](migration-input-retention.md)
   now retain selected POM bytes and their configuration binding in the existing
   evidence store, including partial results. Offline reopening revalidates bytes
   and derived metadata. A [durable planning refresh job](maintainer-jobs.md) now
   pins an input ID and rechecks the same repository selection through a finite,
   single-worker queue. Cancellation and local recovery preserve lost read
   outcomes without automatic network replay. [Invoice consumer source capture](consumer-source-capture.md)
   now retains the complete registered base catalog and preserves partial reads
   and mismatches. An [offline preflight](invoice-capture-preflight.md) now checks
   the capture's exact planning parent and maps matching declarations to
   registered synthetic deliveries and builds. A [protected rollout command](invoice-rollout-delivery.md)
   now executes one matched synthetic reconciliation delivery under separate
   authorization. An [offline comparison](invoice-rollout-comparison.md) now
   assesses separately authorized baseline and target reconciliation attempts.
   It preserves unresolved evidence and limits conclusions to the selected
   synthetic delivery. Webhook and companion coverage and effective runtime
   configuration remain separate work.
   The [subscription repair verification](subscription-repository-verification.md)
   binds exact local Git objects and the supported API version declarations to
   the verification record of that separate case.
3. Bind review decisions to exact evidence and invalidate stale approvals.
   A [local invoice review](invoice-rollout-review.md) records acceptance of a
   bounded no-regression result or a hold for a selected rollout comparison.
   It rechecks the supplied inputs and exact journal evidence and preserves
   historical decisions when applicability changes. Remote repository actions
   and their authorization remain separate work.
4. Publish repair PRs with reconciliation after ambiguous external outcomes.
   A [read-only lookup](repair-pull-request-lookup.md) can reconcile a saved
   publication intent against exact same-repository pull request metadata.
   An [offline commit check](repair-commit-binding.md) binds the verified
   subscription adapter to a proposed single-parent commit with the exact source
   replacement. A [read-only remote check](repair-branch-check.md) compares
   GitHub's target and repair branches to that reviewed binding. A
   [local approval](repair-publication-approval.md) records permission for
   one draft operation and checks binding, branch observations, expiry and
   revocation. A [draft publisher](draft-repair-publication.md) checks approval
   at dispatch, journals one create attempt and reconciles ambiguous responses
   through the read-only lookup. GitHub publication requires the selected App's
   pull-request write access.
5. Observe PR/deployment states and support evidence export.
   The [read-only PR status check](published-repair-status.md) opens a confirmed
   publication by number and distinguishes present status and drift from the
   original publication record. A [read-only deployment status check](repair-deployment-status.md)
   reads GitHub deployment records for the exact merged revision and selected
   environment, keeping status gaps visible. A [repair evidence export](repair-evidence-export.md)
   recomputes the subscription repair binding, summarizes retained verification and
   publication evidence, and optionally includes fresh GitHub observations.

Acceptance: a maintainer completes an authorized supported migration workflow
without manual database intervention.

**Acceptance met for the supported subscription-period repair.** The
[Milestone 5 status](milestone-5-status.md) records the tested handoffs on a
selected GitHub installation, including the synthetic rollout and evidence export.

## Milestone 6 — Release and operate

1. Establish organization isolation, retention, deletion and security checks.
   The subscription workflow now supports an [installation state directory](installation-state.md)
   bound across verification, approvals, publication, status and export. The
   commands reject conflicting paths. A [Linux permission preflight](installation-state.md#check-linux-installation-permissions)
   checks state ownership and the parent hierarchy, with an option to check
   GitHub App key storage. A synthetic two-account exercise checks actual
   filesystem access in both directions. A read-only [retention inventory](installation-state.md#inventory-retained-verification-and-publication-records)
   reports verification and publication storage metadata. An [operator-selected age review](installation-state.md#review-records-against-a-retention-age)
   surfaces older verification workspaces and preserves holds for incomplete scans,
   incomplete records and publication history. New [publication approvals](repair-publication-approval.md)
   retain the exact verification ID and receipt digest. A [publication dependency scan](installation-state.md#scan-publication-verification-dependencies)
   checks those references offline and identifies unresolved journals. The
   [combined age review](installation-state.md#include-publication-dependencies-in-the-age-review)
   holds linked verifications and surfaces gaps before age-based review.
   A [selected verification check](installation-state.md#check-one-retained-verification)
   separates recorded outcomes from receipt and artifact integrity. The
   [selected retention review](installation-state.md#review-a-selected-verification-for-retention)
   brings these findings together. A [workflow dependency scan](installation-state.md#scan-local-verification-workflow-dependencies)
   also holds verifications named by local investigations, candidates or
   evaluations in the covered stores.
   A [cleanup preview](installation-state.md#preview-cleanup-for-one-verification-workspace)
   binds the age cutoff and receipt to an exact workspace fingerprint.
   [Reversible quarantine](installation-state.md#quarantine-or-restore-a-reviewed-verification)
   rechecks the preview, retains the intent and supports restoration.
   [Explicit deletion of quarantined verifications](installation-state.md#permanently-delete-a-quarantined-verification)
   rechecks dependencies and retains resumable intent and outcome records.
   The [related storage inventory](installation-state.md#include-related-workflow-stores)
   also reports quarantine, investigation, candidate and evaluation storage
   and counts unclassified entries at the installation root.
2. Expose costs, recorded actions, operational metrics and alerts.
   An offline [model usage snapshot](model-credential-broker.md#summarize-retained-usage)
   reports recorded tokens and unresolved usage for one selected broker journal.
   An [operator-supplied rate card](model-credential-broker.md#estimate-recorded-token-cost)
   adds a USD subtotal for completed calls with a matching request and rate.
   The [publication action report](draft-repair-publication.md#review-recorded-publication-actions)
   shows offline approval, attempt, response and reconciliation history with journal gaps.
   The [installation metrics snapshot](installation-state.md#summarize-operational-metrics)
   aggregates verification markers, storage and publication outcomes with scan coverage.
   An [installation alert check](installation-state.md#check-operational-alerts)
   evaluates that snapshot with scan and journal rules and optional operator thresholds.
3. Complete deployment automation, backups and restoration exercises.
   The [operations bundle](operations-bundle.md) packages and verifies offline
   operator tools on Windows and Linux with a separate installation directory.
   The [installation backup command](installation-state.md#back-up-installation-state)
   captures idle state and verifies the copied files offline.
   The [isolated restore exercise](installation-state.md#restore-into-a-separate-installation)
   verifies the backup and reopens its recorded verification and publication history.
4. Document installation, updates and incident handling.
   The [operator runbook](operator-runbook.md) covers installation checks,
   updates and rollback, and recovery of incomplete work.
5. Publish an approved case gallery and complete an external installation trial.
   The [public case gallery](case-gallery.md) documents recorded results and
   commands to reproduce the synthetic checks locally. The
   [installation trial](installation-trial.md) verified downloads from a
   successful CI run and exercised both bundles outside the source checkout.

Milestone 6 acceptance is complete for the supported local workflows. The
installation trial verifies the offline operations bundle. The
[selected installation exercise](milestone-5-status.md#selected-installation-exercise)
records the scoped source workflow, and the operator runbook covers its operating
limits. The [Milestone 4 usefulness criterion](milestone-4-status.md) remains open.
