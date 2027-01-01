# ADR-0182: The cast bar changes with the school of the spell

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the idea, for all classes); agent (who chooses what, how; reversible, open to the owner's veto)
- **Related:** [ADR-0160](ADR-0160-the-cast-bar-page.md), [the plan](../plan/cast-schools.md)

## Context

The owner saw an AddOn that recolors the cast bar of mages by school and dresses it with flames, ice or runes. They want this in Lustre for every class that casts, and asked whether the player or we should choose the looks.

## Decision

- **We give each school a finished look, and one switch turns them all on.** Off at first.
- **The player can change the color or gradient of each school, and turn its decoration off.**
- **The player cannot swap decorations between schools.** Each is drawn for its colors and movement. Free choice would mean seven times seven pairs to draw and test, most of them wrong in meaning.
- **DaylightUI's bar stays.** We paint it through its API for plugins and do not replace it.
- **The school comes from a table of ours,** because the game has no call for it.

## Consequences

- A spell missing from the table keeps DaylightUI's look on clients that are not in English. New spells must be added.
- Only the player's own bar: other units' spells can be secret.
