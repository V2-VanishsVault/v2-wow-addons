# ADR-0216: The tooltip look has more parts, and each stops alone

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wishes), agent (how)
- **Related:** [ADR-0188](ADR-0188-class-pictures-on-tooltips-as-built.md), [ADR-0170](ADR-0170-gems-set-into-the-tilted-arrow.md), [the plan](../plan/lustre-tooltips.md)

## Context

The owner tried Lustre's tooltips. The picture behind the text was far too faint at 20%, and the colored line along the top did not fit. They asked for portraits, also in 3D, the dragon on the top right corner, bars like the unit frames, round corners and more settings.

## Decision

- Strength goes from 0 to 100% and starts at 50%. The old setting, 10 to 30%, is not read.
- While the look is on, DaylightUI's line along the top and its cut corner are held off. A switch brings the line back. If the player changes DaylightUI's own row, that row decides.
- Corners are round from 0 to 24 pixels, start 12. They use DaylightUI's border, so a thin border limits the curve.
- Elites, rares and bosses have their own portrait behind the text. The dragon sits on the top right corner, with its tail outside the card.
- The corner picture is a class icon, a flat portrait or a 3D portrait. The flat one is always there first. 3D stays away from a unit the game keeps secret or that is too far away.
- Bars follow the Player frame for the player and friendly players, and the Target frame for everybody else. Creatures get no new power bar.
- Name, labels, values and small text each have a color with a reset. Fonts and text sizes stay DaylightUI's.
- Each part is a piece with its own error field. An error stops that piece alone, and the page names it.
- The page has no row "Undo the last change". Most of its rows are DaylightUI's, which that row does not know of. DaylightUI's Undo button and Ctrl+Z are the way back.

## Consequences

- The texture budget of ADR-0170 goes from 7.82 to 7.84 MiB, for the corner dragon.
- The hold on corners is global, so DaylightUI's own example cards get round corners too.
- An enlarged portrait may look soft, because the game's pictures are small.
- Presets do not hold these settings. That is open for the owner.

## Alternatives considered

- **Keep the limit of 30%:** the picture could not be seen, and the owner wants to choose.
- **Round 3D portraits:** the game masks flat pictures only, not models.
