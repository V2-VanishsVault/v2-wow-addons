# ADR-0157: The Spec item shows the talent tree with the most points, and only one data bar shows at a time

- **Status:** Accepted; the tooltip and the clicks are amended by [ADR-0166](ADR-0166-spec-and-character-in-one-item.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (the item, the class icon with the spec); agent for the details below (reversible, open to the owner's veto)
- **Related:** [Info Bar plan](../plan/info-bar.md), [ADR-0137](ADR-0137-how-the-info-bar-is-laid-out.md) (the Info Bar takes the place of DaylightUI's Data bar), [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md) (combat and taint)

## Context

Forever has no specializations to ask for, only three talent trees for each class and, for some characters, two sets of talents. The game itself tells the points in each tree; no other AddOn is needed.

A fault was found on the way: DaylightUI saves a changed setting at once, but tells its parts only after a fight. Turning the Info Bar on in a fight showed both bars, and turning it off showed none.

## Decision

1. **The tree with the most points stands for the spec.** With no points, or two trees level at the top, the bar shows the class name alone. Nothing is guessed.
2. **The class icon is the picture.** A setting changes it to the icon of the tree.
3. **The tooltip** lists the points of each tree, what is left to spend, and the second set.
4. **A left click opens the talents through the game's own button**, never through our code, because that would taint the window. In a fight it opens nothing and says why.
5. **A right click changes the set** where there are two, not in a fight.
6. **Names for the two sets** are saved for each character, because characters can share a DaylightUI profile.
7. **One bar at a time.** In a fight the Info Bar waits while DaylightUI's Data bar still shows, and stays while DaylightUI's is still to come back. A line on the page says which one waits.

## Consequences

- "Reset page" on the Info Bar page also removes the names of the sets, for all characters on the profile.
- After a fight DaylightUI's bar slides out, so the two can overlap for a moment.
