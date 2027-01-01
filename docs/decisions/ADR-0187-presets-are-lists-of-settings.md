# ADR-0187: Presets are lists of settings that exist already

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (presets in the first release); agent (the design)
- **Related:** [ADR-0181](ADR-0181-what-the-first-release-holds.md), [the plan](../plan/presets.md)

## Context

The owner wants whole looks with one click. A look touches many settings, ours and DaylightUI's.

## Decision

- **A look names only settings that exist.** `Presets/Rules.lua` is the one list of what a look may hold. What a look does not name goes to its default.
- **Ten looks and Plain DaylightUI.** Ten part switches say what a look may change. Health bars are off at first, because coloring them hides the class colors.
- **All or nothing,** through `GradientPlaces.lua`. Undo takes back one look, also after a reload, and leaves what the player changed since.
- **Own looks are in `LustrePresetsDB`,** for every character, at most 30.
- **A look can be shared as text** (`!LUSTRE1!`). What comes in is checked strictly and never run as code.

## Consequences

- A new look setting needs a rule there.
- Names and colors of the ten looks are open to the owner, in the game.
