# Scheduled transactions: design

Implements [requirements.md](requirements.md).

## Approach / overview

One new public function, `Get-YnabScheduledTransaction`, built like `Get-YnabAccount`: the list goes through `Invoke-YnabCachedRequest`, the single item through `Invoke-YnabRequest`, and both through `ConvertFrom-YnabData`. No private function changes.

## Architecture

```mermaid
flowchart LR
    F[Get-YnabScheduledTransaction] -->|list| C[Invoke-YnabCachedRequest] --> R[Invoke-YnabRequest]
    F -->|"-ScheduledTransactionId"| R
    F --> H[ConvertFrom-YnabData] --> U[Caller]
```

### `Get-YnabScheduledTransaction`

| Parameter set | Parameters | Request | Response property |
|---|---|---|---|
| `_list` (default) | `-PlanId` | `GET /plans/{plan_id}/scheduled_transactions`, cached | `scheduled_transactions` |
| `_id` | `-PlanId`, `-ScheduledTransactionId` (mandatory, not empty) | `GET /plans/{plan_id}/scheduled_transactions/{id}`, not cached | `scheduled_transaction` |

- `-PlanId` has the same default, alias (`plan_id`), pipeline binding and validation as in the other reads (AC-3).
- Both IDs are escaped with `[System.Uri]::EscapeDataString`.
- The list is written to the pipeline one object at a time (AC-1).

### What existing code already covers

| Criterion | Covered by |
|---|---|
| AC-5, errors | `Invoke-YnabRequest` |
| AC-6, names, `frequency` and date strings | `ConvertFrom-Json` and `ConvertFrom-YnabData` leave them alone |
| AC-7, amounts | `amount` is in `$ynab_amount_fields`; matching is by name at any depth |
| AC-8, deleted items | `ConvertFrom-YnabData` |
| AC-9, AC-11, caching and clearing | `Invoke-YnabCachedRequest`, `Clear-YnabCache`, `Connect-Ynab`, `Disconnect-Ynab` |

## Affected files / modules

| File | Change |
|---|---|
| `Public/Get-YnabScheduledTransaction.ps1` | New |
| `Tests/Unit/Get-YnabScheduledTransaction.tests.ps1` | New |
| `PS.YNAB.psd1` | Add the export |
| `.github/workflows/ci.yml` | Re-derive `min-tests` |

One PR, which closes [#34](https://github.com/jjohns-dev/PS.YNAB/issues/34).

## Tests

Unit tests mock `Invoke-YnabRequest`: paths for both parameter sets, ID escaping, plan pipeline binding and validation, amount conversion including subtransactions, date and `frequency` strings, deleted items at both levels, `subtransactions` staying an array, the second list call sending `last_knowledge_of_server`, no caching for `last-used` or a single item, and errors surfacing unchanged.

## Live check

You run it, because it needs your session and a change made in YNAB. It settles the one unverified point before the PR is merged:

1. In YNAB, create a split scheduled transaction.
2. A script reads the list through `Invoke-YnabRequest` and keeps `server_knowledge`, then pauses.
3. You change it to a non-split transaction in YNAB.
4. The script reads again with `last_knowledge_of_server` and prints only the number of subtransactions in the delta and how many are marked `deleted`.

- **Each removed part arrives marked `deleted`:** the design stands.
- **`subtransactions` arrives empty:** the merge keeps the old parts, breaking AC-10. I return to this design with a fix for your approval. The fix cannot treat every empty list as a replacement, because an empty top-level list in a delta means nothing changed.

## Alternatives considered

| Alternative | Why rejected |
|---|---|
| Change `Merge-YnabDelta` now to handle an empty list | It guesses at YNAB's behavior and touches every cached read |
| Do not cache this list | Departs from ADR-0005 for an unfiltered list; reconsider only if the live check shows a problem the merge cannot fix |
| Filter scheduled transactions out of `Get-YnabPlan` | Downloads the whole plan |

## Risks / tradeoffs

- **Split removal** is unverified (above).
- **Executed occurrences:** the spec does not say whether a delta reports the new `date_next`, or marks a one-off (`never`) transaction `deleted`, after YNAB enters it. If it does not, the cache would be stale. The live check cannot force this; comparing a cached and a full read after a due date passes would show it.

## ADR check

None. The function follows ADR-0004, ADR-0005 and ADR-0006 and makes no new cross-cutting decision.
