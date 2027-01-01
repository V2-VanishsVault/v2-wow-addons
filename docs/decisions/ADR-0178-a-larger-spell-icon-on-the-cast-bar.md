# ADR-0178: The spell icon on the cast bar can stand out of it

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the icon is too small to see); agent (sizes, where, how)
- **Related:** [ADR-0160](ADR-0160-the-cast-bar-page.md), [ADR-0169](ADR-0169-the-cast-bar-example-is-daylightuis-preview.md)

## Context

The icon is as tall as the cast bar, which is low. The owner cannot see which spell it is and asks for a larger icon that leaves the bar.

## Decision

- **"Spell icon size" has Normal, 125, 150, 175 and 200 percent** of the bar's height. Normal is the default and changes nothing.
- **A larger icon is a badge** with a thin border, over the bar's own border. The fill, the spell name and a centered text begin after it.
- **DaylightUI's own icon is lent to our frame** and given back, so the picture stays DaylightUI's work and is never read.
- **A click on a size also turns the icon on,** ours between the frames or DaylightUI's elsewhere, whichever the bar's place needs. Undo takes both back. The owner asked why they had to find the switch (2026-12-31). The switch "Spell icon between the frames" stays, to turn it off.
- It takes at most half of the bar's width.
- **Only the player's bar.** The bars of target and focus hang their name on text whose place can be secret.

## Consequences

- Under the player's frame, DaylightUI shows no icon. The row is gray there and says why.
- From about 150 percent the badge touches the frame when the bar stands above it, and it covers the start of a swing timer right below.
