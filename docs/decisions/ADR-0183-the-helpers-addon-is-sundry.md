# ADR-0183: The AddOn of small helpers is called Sundry

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the name); agent (the order of the build; reversible, open to the owner's veto)
- **Related:** [ADR-0145](ADR-0145-the-helpers-addon-repeats-nothing.md), [ADR-0181](ADR-0181-what-the-first-release-holds.md), [the plan](../plan/helpers-addon.md)

## Context

The plan for the AddOn of small helpers used Sundry as a working name and listed four others. The owner chose Sundry.

## Decision

- **Name and folder `Sundry`, commit scope `sundry`, release tag `Sundry/v<version>`,** check `Sundry CI`, saved per character in `SundryCharDB`.
- **Eight helpers, each off at the start,** as the plan lists them.
- **What does not wait for a test in the game is built first.** Unwanted buffs, muted sounds and the battleground timer wait for the probes, because the game may refuse them.

## Consequences

- The name must be looked for on CurseForge and Wago before it is reserved there.
- The ids and setting keys of the helpers stay once they have shipped.
