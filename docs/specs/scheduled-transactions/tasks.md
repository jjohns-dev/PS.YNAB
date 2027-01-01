# Scheduled transactions: tasks

Implements [design.md](design.md). One PR from `feature/scheduled-transactions`, which closes [#34](https://github.com/jjohns-dev/PS.YNAB/issues/34).

- [x] **1. Function, tests and export.** Add `Public/Get-YnabScheduledTransaction.ps1` with comment-based help (including the `.NOTES` `Status:` line and the caching paragraph), add `Tests/Unit/Get-YnabScheduledTransaction.tests.ps1` covering the design's test list, and add the name to `FunctionsToExport`. (AC-1 to AC-9, AC-11, AC-12)
  - Verify: `Build/build.ps1` passes locally, including PSScriptAnalyzer and all Pester tests.
- [x] **2. Open a draft PR.** CI runs on pull requests, not on branch pushes. Title `feat(Public): add Get-YnabScheduledTransaction (closes #34)`, label `enhancement`, assigned to you.
  - Verify: `validate / validate (ubuntu-latest)` passes.
- [x] **3. Raise the test floor.** Set `min-tests` in `.github/workflows/ci.yml` from that run's `Pester Results (ubuntu-latest)` artifact, and record the arithmetic in the comment, per AGENTS.md. Depends on 2. (AC-12)
  - Verify: CI passes with the new floor.
- [x] **4. Live check of split removal.** I give you the script from the design; you run it and change the split in YNAB while it waits. Depends on 1. (AC-10)
  - Verify: the delta marks each removed subtransaction `deleted`. If it sends an empty list, stop and return to the design.
  - Record the result on #34.
- [x] **5. Finish.** Mark the PR ready and tick these tasks. Depends on 3 and 4.
  - Verify: the PR is ready for review with CI green. After you merge it, tick step 4a in #1.
