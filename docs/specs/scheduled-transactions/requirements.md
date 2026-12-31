# Scheduled transactions: requirements

Step 4a of the plan in [#1](https://github.com/jjohns-dev/PS.YNAB/issues/1); tracked in [#34](https://github.com/jjohns-dev/PS.YNAB/issues/34), which records the API findings these requirements rest on. Follows the [design rules](../../design.md#design-rules), [ADR-0004](../../adr/0004-output-objects-keep-ynab-shape.md) (output shape), [ADR-0005](../../adr/0005-session-only-delta-cache.md) and [ADR-0006](../../adr/0006-never-cache-filtered-lists.md) (caching).

## Problem / motivation

Scheduled transactions are a plan's known upcoming charges and income. The module can only reach them through `Get-YnabPlan`, which downloads the whole plan. A dedicated read supports bill forecasting and lets the alerter ([#16](https://github.com/jjohns-dev/PS.YNAB/issues/16)) tell an expected charge from a surprise one.

## User stories

- As a module user, I want to list a plan's scheduled transactions, so that I can see upcoming charges and income against account balances.
- As a module user, I want to look up one scheduled transaction by ID, so that I can inspect it without reading the whole list.
- As the alerter's author, I want a single light request for scheduled transactions, so that a daily run can recognize expected charges without downloading the whole plan.

## Acceptance criteria

IDs are stable: new criteria are added at the end rather than renumbering.

### Reading

- **AC-1** WHEN `Get-YnabScheduledTransaction` is called without an ID, THE SYSTEM SHALL return the plan's scheduled transactions from `GET /plans/{plan_id}/scheduled_transactions`, one object per scheduled transaction.
- **AC-2** WHEN called with `-ScheduledTransactionId`, THE SYSTEM SHALL return that one scheduled transaction from `GET /plans/{plan_id}/scheduled_transactions/{scheduled_transaction_id}`.
- **AC-3** THE SYSTEM SHALL accept `-PlanId` as the other plan-scoped reads do: defaulting to `last-used`, overridable with `$PSDefaultParameterValues`, bound from a piped plan object, and rejected before any request when it is not a UUID, `last-used` or `default`.
- **AC-4** Each call SHALL send exactly one request per plan.
- **AC-5** WHEN YNAB returns an error, THE SYSTEM SHALL let the request error surface unchanged.

### Output

- **AC-6** Objects SHALL keep YNAB's property names and values, including `frequency` as YNAB's string and `date_first` and `date_next` as date-only strings.
- **AC-7** `amount`, on the scheduled transaction and on each of its `subtransactions`, SHALL be a `System.Decimal` currency amount; `amount_formatted` SHALL be kept and `amount_currency` removed.
- **AC-8** Scheduled transactions and subtransactions marked `deleted` SHALL be left out, and `subtransactions` SHALL remain an array when one item or none is left.

### Caching

- **AC-9** WHEN the list is read with a plan ID, THE SYSTEM SHALL cache it for the session and send `last_knowledge_of_server` on later calls (ADR-0005). The single-item lookup, and calls with `last-used` or `default`, SHALL NOT be cached.
- **AC-10** A cached call SHALL return the same items, with the same values, as a full request at that moment, including after a split scheduled transaction is changed to a non-split one.
- **AC-11** `Clear-YnabCache`, `Connect-Ynab` and `Disconnect-Ynab` SHALL clear these entries as they do the others.

### Module

- **AC-12** The function SHALL be exported, have comment-based help with a `.NOTES` `Status:` line that says the list is cached and how to clear it, and have `Tests/Unit/Get-YnabScheduledTransaction.tests.ps1`, which never reaches the network. CI SHALL pass, with the `min-tests` floor re-derived per AGENTS.md.

## Out of scope

- Creating, updating and deleting scheduled transactions: step 5 ([#31](https://github.com/jjohns-dev/PS.YNAB/issues/31)).
- Filtering by date, account, category or payee. The list endpoint offers no filters; callers use `Where-Object`.
- Projecting future occurrences from `frequency`, and forecasting or alerting logic.

## Open questions

None.

## Unverified, to settle with a live check during implementation

- When a split is removed, whether a delta marks each subtransaction `deleted` or sends an empty `subtransactions` list. The current merge handles the first; with the second it keeps the old subtransactions, which would break AC-10 and needs a design change.
