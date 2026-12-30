# ADR-0154: Everything up to 2026-12-30 counts as tested and decided

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (that it is closed); agent (what each open question then means; reversible, open to the owner's veto)
- **Related:** [PLAN.md](../plan/PLAN.md), [the test run](../agents/in-game-test-run.md)

## Context

The owner tested in the game, sent 13 points, and said: "Consider everything tested and all decisions have been made up to this point." Many rows of the test run had no written result, and some questions were still open.

## Decision

- **The rows of the test run up to 689 are closed.** They are not asked again. They record no result of their own: what was wrong is in the owner's 13 points, and a new fault is a new point.
- **An open question is settled by how it works today,** or by the proposal where nothing was built:
  - The page gives no warning about red, orange and pink in a circle's own colors.
  - Rings and circles keep their gradient from top to bottom, borders from left to right.
  - Lightning Bug starts clean: nothing is imported from `!BugVault`.
  - Test versions stay on GitHub. The stores get releases only.
  - Lightning Bug keeps no names of recent game events unless switched on, and locals stay off by default.

## Consequences

- New work gets new rows, from 690 on, and a short list in [next-test.md](../next-test.md).
- The rows on colors (688, 689) were not in the version the owner had. The new rows cover them.
