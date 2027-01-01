# ADR-0217: Presets hold the tooltip look

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (that they do), agent (how)
- **Related:** [ADR-0216](ADR-0216-the-tooltip-look-in-pieces.md), which left this open, [ADR-0187](ADR-0187-presets-are-lists-of-settings.md), [ADR-0215](ADR-0215-the-presets-example-is-the-players-own-frame.md), [the plan](../plan/presets.md)

## Context

Lustre's tooltips have their own colors, corners, portraits and dragon now. They are part of how the interface looks, but a preset left them alone.

## Decision

- Presets have a twelfth part, Tooltips, on at first. It holds every setting of Lustre's Tooltips page, also the switch of the look.
- An own look always saves all of them, also those at their default. So using it gives the same tooltips whatever was there before.
- An own look from before this leaves tooltips alone, and the page says so while Lustre's look on tooltips is on. Use the look, then Save over adds them.
- Lustre's ready looks leave tooltips alone, but for one: Plain DaylightUI turns our look on them off, as it is the way back from everything of ours.
- DaylightUI's own tooltip settings (its style, portraits and fonts) are not in a look.

## Consequences

- A preset given to somebody else turns Lustre's tooltips on or off there too. Undo brings theirs back, and the part can be switched off.
- A new tooltip setting needs a rule in `Presets/Rules.lua`. A spec fails until it has one.
