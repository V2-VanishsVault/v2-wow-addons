# ADR-0173: Moving sparks round the current step

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (sparks as on DaylightUI's main buttons, as an option); agent (how, off at first; reversible, open to the owner's veto)
- **Amends:** [ADR-0151](ADR-0151-polestars-target-list-its-mark-and-who-shows-the-way.md) (the mark of the current step)
- **Related:** [ADR-0121](ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md)

## Context

Two lights circle DaylightUI's main buttons. The owner wants the same round the current step of the guide, as an option.

## Decision

1. **A switch "Moving sparks"** under "Mark of the current step". It goes with all four marks, also with Polestar's own line.
2. **DaylightUI draws them,** with its public `API.GlowAround`. So they match its buttons and follow its later changes.
3. **Off at first.** Constant motion beside the text one reads should be a choice.
4. **They run on a bare frame of ours over the row,** never on Polestar's row itself.
5. **The Outline mark steps back** while sparks run on it, but keeps a contrast of at least 3 to 1.
6. **They rest while DaylightUI's Motion effects is off,** and the page says so.

## Consequences

- The sparks are light added to what lies under them, so on a light window they can be faint. DaylightUI's own buttons have the same limit.
- If they fail, the error is reported and Polestar's own line comes back until a reload.
- Only Polestar has them, because only there we draw the mark.
