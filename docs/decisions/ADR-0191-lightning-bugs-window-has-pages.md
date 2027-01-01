# ADR-0191: Lightning Bug's window has pages, tabs, search, Pin and Ignore

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the wishes); agent (the design)
- **Related:** [ADR-0096](ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md), [ADR-0105](ADR-0105-lightning-bugs-window-takes-daylightuis-look.md), [ADR-0146](ADR-0146-lightning-bug-sounds-again-and-copies-finished-reports.md), [ADR-0156](ADR-0156-lightning-bugs-tiles.md) (this amends all four), [the plan](../plan/lightning-bug.md)

## Context

The owner wants the features of bigger error windows: tabs, a search, and what was going on when an error came.

## Decision

- **Three pages:** Bugs, Blocks, Settings. **Four tabs for a problem:** Stack, Locals, Context, Report. The window can be resized.
- **Pin** keeps a problem through Clear all. **Ignore** works for one problem, until the AddOn is updated, or for an AddOn, never for all of Lightning Bug.
- **Zone, fight, time since login and game build are saved** with a problem, never inside the error handler. Copies hold them, and what the player wrote, without names.
- **Problems are grouped by AddOn** from the start.
- **`Look.lua` alone calls DaylightUI.** A page that fails in that look is made again in the plain one.
- **Escape** empties the search first, then closes. Tiles leave out ignored problems.

## Consequences

- "Full / short" is gone. "Only the key lines" on Stack takes its place.
- Copy dialog, reports to other authors, Performance, CVars and Globals are still to build.
