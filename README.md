# API Compatibility Workbench

See what breaks when an integration changes and check whether a fix works.

> [!TIP]
> [![Try it yourself Interactive Demo](docs/interactive-demo.svg)](https://api-compatibility-workbench.handycove32768.chatgpt.site/)
>
> **5 interactive cases · No&nbsp;installation · No&nbsp;sign-in**<br>
> Choose a case, try a fix and see which checks pass.

The demo uses recorded Stripe checks and four simulations based on documented
changes to Slack, GitHub, Shopify and Google Drive.

[Case gallery](docs/case-gallery.md) · [Build and test](#build-and-test) · [Operator guide](docs/operator-runbook.md)

## What it does

1. **Find what broke.** Run the same checks before and after the change.
2. **Check a repair.** Rerun the checks against a proposed fix. Optional agents
   can investigate failures and suggest changes.
3. **Review the evidence.** See what passed, what failed, and what still needs
   a decision. The subscription workflow can publish a draft pull request after
   approval.

The workbench runs locally on curated Stripe cases with synthetic test data.
See [product scope and limits](docs/product.md) and the
[implementation notes](docs/implementation-notes.md) for technical details.

<picture>
  <source media="(max-width: 640px)" srcset="docs/workbench-comparison-mobile.svg">
  <img src="docs/workbench-comparison.svg" alt="If an update breaks a feature, customers may notice first. With Workbench, your team can catch the error and test a fix before release.">
</picture>

## Build and test

Requirements: JDK 21, PowerShell 7, Git with `--no-lazy-fetch` support, and
network access for the first dependency download.
The included Maven Wrapper selects Maven 3.9.16 and checks its distribution digest.
Run these commands from the repository root.

Windows PowerShell:

```powershell
./scripts/Prepare-StripeCase.ps1
./scripts/Prepare-InvoiceConsumers.ps1
.\mvnw.cmd -B -ntp -f backend/pom.xml clean verify
```

Linux/macOS:

```sh
pwsh -NoProfile -File ./scripts/Prepare-StripeCase.ps1
pwsh -NoProfile -File ./scripts/Prepare-InvoiceConsumers.ps1
sh ./mvnw -B -ntp -f backend/pom.xml clean verify
```

The default tests use local records, loopback HTTP fixtures and synthetic provider responses; they do not
call OpenAI, Stripe or GitHub. They need no Docker, database or credentials. The
container integration tests are skipped unless their image IDs are supplied;
Linux CI builds both worker images and runs them explicitly. Preparation downloads
checksum-pinned artifacts from Maven Central; execution then uses an offline fixture
transport. The build produces a library JAR and runtime dependencies. The optional
local maintainer view runs from those classes; it is not a hosted product service.

After building, run `./scripts/Run-StripeCase.ps1` in PowerShell to produce a new
local report. Open the printed `report.html` path in a browser; no server or account
is required. The [runner documentation](docs/stripe-case-runner.md) explains the
results, artifacts and isolation limits.

To inspect that run through the local interface, select its `report.json`:

```powershell
./scripts/Start-MaintainerView.ps1 -Report ./backend/target/case-runs/RUN_ID/report.json
```

Replace `RUN_ID` with the printed run directory, then open the loopback address.
See [local maintainer view](docs/local-maintainer-view.md) for supported inputs,
access boundaries and snapshot limitations.

For container isolation, start a Linux Docker engine with cgroup v2 and default
seccomp support, then run these commands after building the backend:

```powershell
./scripts/Build-IsolatedWorker.ps1
./scripts/Run-IsolatedStripeCase.ps1
```

Preparation may download the pinned base image. Execution has no external network
and never falls back to the local process runner. This supports the curated case
only. Generated repairs use the separate verifier described above; arbitrary
repositories remain unsupported.

## Configuration

The domain library and offline runner need no credentials. The opt-in model broker
uses `OPENAI_API_KEY`, documented in `.env.example`. If `.env.local` is present,
keep it local; Git ignores it. The Java tests neither read nor transmit its contents.
Never put credentials in case inputs, recorded observations or diagnostic output.

The isolated-run script accepts `-EvidenceDirectory` to select a local evidence
store. Its default is the Git-ignored `.workbench/evidence/` directory. Maven
`clean` does not remove that directory. It needs filesystem access, not credentials.
`-ExecutionDirectory` selects the attempt journal, default `.workbench/executions/`.
Keep both directories on a trusted local filesystem and preserve them together.

## Documentation

- [Install, update and operate the workbench](docs/operator-runbook.md)
- [Product scope and boundaries](docs/product.md)
- [Install the offline operations bundle](docs/operations-bundle.md)
- [Compatibility and evidence contract](docs/compatibility-contract.md)
- [Stripe customer-sources case](cases/stripe-customer-sources-2020-08-27/README.md)
- [Local case execution and evidence](docs/stripe-case-runner.md)
- [Reading the offline result view](docs/case-report.md)
- [Container execution boundaries and verification](docs/isolated-execution.md)
- [Evidence retention, integrity and export](docs/evidence-storage.md)
- [Execution status, cancellation and recovery](docs/execution-recovery.md)
- [Expiring execution permission and revocation](docs/execution-authorization.md)
- [Host-side model credential broker](docs/model-credential-broker.md)
- [Registered investigation tools](docs/investigation-tools.md)
- [Bounded consumer investigator](docs/consumer-investigator.md)
- [Isolated consumer tasks and admission permissions](docs/consumer-tasks.md)
- [Bounded parallel investigations and shared call accounting](docs/parallel-investigations.md)
- [Coordinator evidence review and inert follow-up proposals](docs/coordinator-review.md)
- [Host-authorized follow-up dispatch and retained responses](docs/follow-up-dispatch.md)
- [Read-only follow-up reconciliation and preserved claim/conflict history](docs/follow-up-reconciliation.md)
- [Coordination comparison contract and offline reports](docs/coordination-comparison.md)
- [Shared captured inputs and comparison trial runtime](docs/coordination-runtime.md)
- [Durable captured-team investigations and review](docs/coordination-team-runner.md)
- [Scoped repair candidates](docs/repair-candidates.md)
- [Repair evaluation rules and historical baseline](docs/repair-evaluation.md)
- [Protected candidate execution and recovery](docs/protected-repair-execution.md)
- [Investigation evidence-availability evaluation](docs/investigation-evaluation.md)
- [Repeated two-case missing-evidence evaluation](docs/missing-evidence-evaluation.md)
- [Claim-level review of missing-evidence explanations](docs/missing-evidence-review.md)
- [Runtime invoice admission controls](docs/invoice-boundary-admission-coverage.md)
- [Runtime invoice execution controls](docs/invoice-boundary-execution-coverage.md)
- [Ordered runtime boundary coverage](docs/invoice-boundary-coverage.md)
- [Milestones and reviewable steps](docs/roadmap.md)
- [Milestone 3 acceptance criteria and remaining work](docs/milestone-3-acceptance.md)
- [Development workflow](CONTRIBUTING.md)
- [First-step review guide](docs/reviews/m1-step-1.md)

## License

Apache License 2.0; see [LICENSE](LICENSE) and [NOTICE](NOTICE).
