# ADR-0189: Combat text adds to DaylightUI's lines

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (icons and animations); agent (the design)
- **Related:** [ADR-0181](ADR-0181-what-the-first-release-holds.md), [the plan](../plan/combat-text.md)

## Context

DaylightUI already shows combat text on the player. The owner wants icons and new animations. Amounts are secret, and the combat log is closed to AddOns.

## Decision

- **Lustre adds icons and animations through the promised painter** and claims no part of a line.
- **Amounts are never read.** Only the game's own calls write them, and sizes come from the font height.
- **The spell of a hit is worked out** from recent casts and their school, only when one spell fits. Otherwise the school's icon shows, never a guess.
- **The page shows only what works.** The stream on the target stays hidden until it is built, after the probes.

## Consequences

- DaylightUI's "School colors" must be on for the icons of spells. The page says so.
- Lines for buffs have no icon yet.
