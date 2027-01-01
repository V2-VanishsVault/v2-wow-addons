# ADR-0188: The class picture on tooltips, as built

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Agent (details of ADR-0153; reversible, open to the owner's veto)
- **Related:** [ADR-0153](ADR-0153-our-look-on-daylightuis-tooltips.md) (this changes how it is attached), [the plan](../plan/lustre-tooltips.md)

## Context

ADR-0153 wanted an internal field of DaylightUI and the game's tooltip callback. Neither says when a card is used again for something else.

## Decision

- **Lustre follows DaylightUI's `RichPanel.Begin`** with a hook that can be taken back. Without it nothing starts.
- **Only the picture is ours.** DaylightUI's wash and top light stay as they are.
- **Strength goes from 10 to 30 percent,** so that the text stays easy to read.
- **The class circles stand in** until the nine class pictures exist. They are no choice for the player.

## Consequences

- The owner sees a sheet of the nine pictures before they go in.
- Where the game keeps a player's class secret, no picture shows.
