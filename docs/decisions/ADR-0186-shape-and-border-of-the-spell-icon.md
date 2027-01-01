# ADR-0186: The spell icon on the cast bar can be round, and its border is a choice

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (square or circle, border or not); agent (defaults and details; reversible, open to the owner's veto)
- **Related:** [ADR-0178](ADR-0178-a-larger-spell-icon-on-the-cast-bar.md), [the plan](../plan/cast-bar.md)

## Context

ADR-0178 made the spell icon larger, always square, with a thin dark border once it is larger than the bar and none before. The owner wants players to choose the shape and the border.

## Decision

- **"Spell icon shape": Square or Circle.** Square is the default.
- **"Border around the spell icon": on or off,** at every size. Until the player touches it, it is as today: on for a larger icon, off at Normal. The switch shows what is true now.
- **The border follows the shape.** A round icon gets a round one.
- **They work at every size,** Normal too. With Square and no border at Normal, DaylightUI's icon stays untouched.
- **A click on a shape, or turning the border on, also turns the icon on,** as a click on a size does, with one Undo. Where the cast bar has no icon, both rows are gray and say why.
- **Only the player's bar,** as in ADR-0178.

## Consequences

- The round cut is a mask on DaylightUI's own texture, which is lent to us. It must come off before the texture goes back.
- The page's example shows both choices.
