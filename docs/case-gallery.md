# Case gallery

These Stripe cases show how to read a migration result, from the first observed
regression through protected verification and review. All use registered synthetic
responses or events. The results apply to the scenarios and inputs each run records.

| Case | What it checks | What to open first |
| --- | --- | --- |
| [Customer payment sources](#customer-payment-sources) | Whether saved payment sources survive an SDK upgrade when the response omits the collection | HTML comparison with scenario details |
| [Subscription billing periods](#subscription-billing-periods) | Whether a consumer uses the correct subscription item's billing period after an API change | JSON report with four repair comparisons |
| [Invoice renewal events](#invoice-renewal-events) | Whether webhook and reconciliation consumers handle invoice identity, repeated delivery and out-of-order events | Coverage report with execution and replay results |

You can read the results below without an installation. To repeat a case, run
the [preparation and build commands](../README.md#build-and-test) from the
repository root. These commands exercise local fixtures without Stripe, OpenAI
or GitHub credentials. Invoice execution also requires a Linux Docker engine.

## Customer payment sources

The case upgrades Stripe Java from 17.4.0 to 20.33.0 and exercises five payment-source
scenarios under each variant. The original implementation passes five on the
baseline and one on the target. An upstream reference patch passes three on the
target. Both target variants report `REGRESSION_OBSERVED`. The upgrade fails
when the collection is missing. The reference patch avoids that failure but can
deactivate a saved payment method without evidence that it was removed.

```powershell
./scripts/Run-StripeCase.ps1
```

Open the printed `report.html` path to compare the variants and expand individual
observations. The [runner guide](stripe-case-runner.md) explains the results,
and the [case record](../cases/stripe-customer-sources-2020-08-27/README.md)
identifies the historical inputs and fixture provenance.

## Subscription billing periods

The case moves from `2025-02-24.acacia` to `2025-07-30.basil` and uses different
periods for the main subscription item and an add-on. The baseline passes eight
scenarios and the unrepaired target passes four. The repair that binds the period
to the stored item identity passes all eight, including deferring the update when
that identity cannot be resolved safely. Selecting the first item, earliest end
or latest end leaves at least one regression in each variant.

```powershell
./scripts/Run-SubscriptionPeriodCase.ps1
```

Read the printed JSON report for each scenario's assertion and disposition.
The [case record](../cases/stripe-subscription-periods-2025-07-30/README.md) explains
the expected behavior and provenance.

A separate [recorded GitHub exercise](milestone-5-status.md#selected-installation-exercise)
verified committed adapter bytes in a protected worker against these eight
scenarios, published a draft repair and checked the merge and deployment records.
The deployment record belongs to the sandbox exercise. The local command above
repeats the synthetic comparison without making changes on GitHub.

## Invoice renewal events

An API version change can affect what the webhook and the reconciliation request
each see. In this workload they share an authored renewal policy and consume
synthetic Acacia and Basil inputs. The protected runner checks invoice identity
and renewal effects across 100 distinct business deliveries. The recorded complete
run contains 99 passing observations and one expected missing-adapter block.
It replays all 188 registered business arrival orders using those observations.
It also runs admission and execution fault checks and replays their evidence in
102 registered placements.

```powershell
./scripts/Build-InvoiceWorker.ps1
$invoiceImage = (Get-Content -LiteralPath backend/target/invoice-worker-image.txt -Raw).Trim()
./scripts/Run-InvoiceCaseCoverage.ps1 -ImageId $invoiceImage
```

Use the [coverage guide](invoice-case-coverage.md#run-and-retain) to locate the
aggregate report and drill into individual execution and ordering records. The
ordering stages replay retained effects. Passing a fault check means the expected
failure or block was observed. The [original design contract](../cases/stripe-invoice-subscription-2025-03-31/README.md)
documents the inputs and expected business behavior.

The [recorded agent comparison](invoice-campaign-results.md) is a separate
evaluation. None of its 12 planned trials yielded a fully accepted answer under
the recorded rubric, and it did not establish a coordination advantage.
