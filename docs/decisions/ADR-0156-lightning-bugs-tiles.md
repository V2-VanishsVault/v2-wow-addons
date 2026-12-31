# ADR-0156: Lightning Bug shows its numbers and the picked problem as tiles

- **Status:** Accepted; the look of the three filter tiles is amended by [ADR-0172](ADR-0172-lightning-bug-tiles-in-the-color-of-their-kind.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (tiles across the top, for the numbers and for the picked problem); agent for the details below (reversible, open to the owner's veto)
- **Related:** [Lightning Bug plan](../plan/lightning-bug.md), [ADR-0096](ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md) and [ADR-0105](ADR-0105-lightning-bugs-window-takes-daylightuis-look.md) (the window this changes), [ADR-0038](ADR-0038-lightning-bug-trusts-wrappers-that-pass-errors-on.md) (its status line moves)

## Context

The window said how many problems there are in one line of text under the title. The owner found that hard to take in, and liked the row of tiles in another error viewer (idea only, [research 37](../research/37-other-error-viewers.md)).

## Decision

1. **Seven tiles across the top:** Session, Problems, Times seen, Errors, Blocked, Warnings, Catching. The status line is gone. What no tile has room for stands on a line below, only when there is something to say.
2. **Errors, Blocked and Warnings are buttons.** A click shows only that kind, a second click shows all again. Errors, Blocked and Warnings always add up to Problems.
3. **The filter is not saved.** The window opens with all problems, so an old filter cannot hide a new one. While a filter is on, nothing is marked as read, and a line under the list counts what is hidden and what of it is new.
4. **Five tiles for the picked problem:** AddOn, Where, Seen, First, Last, in place of three lines of text. Where shows file and line; the whole path is in its tooltip.
5. **Catching says On, Paused or Off.** Off means that another AddOn holds the error handler. Lightning Bug cannot know that the game paused error reports, only that it may have, and the tooltip says so.
6. **The tiles may fail, the window may not.** They load after the catching part and are called through a guard. If they fail, the old words come back and the failure is listed as a problem.

## Consequences

- With larger text the tiles take two or more rows, and the window gets taller.
- Search, tabs, pinning, Globals and CVars of the plan are still to come.
- Copy and Clear all do not look at the filter: Copy takes the picked problem, Clear all takes everything.
