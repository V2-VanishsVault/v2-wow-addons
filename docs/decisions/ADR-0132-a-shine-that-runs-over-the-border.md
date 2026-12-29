# ADR-0132: A shine that runs over the border

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (a light from the top left to the bottom right, on the border and never on the contents); agent (how it is made, the choices, who gets one; reversible)
- **Related:** [ADR-0107](ADR-0107-border-styles-portrait-rings-and-portrait-images.md), [ADR-0118](ADR-0118-borders-by-place-gem-colors-and-finishes.md), [ADR-0127](ADR-0127-borders-for-more-places.md), `addons/Lustre/Shine.lua`, `scripts/border-textures.ts`

## Context

The owner asked for an animated shine that runs diagonally over a dialog but shows only on its border. A bright band drawn over the whole frame would cross the contents. The game cannot clip a picture to a ring.

## Decision

- **How it is made.** The border's shape is laid once more in white light, with the code that lays the shading. A **mask texture** with a slanted soft band hides all of it but the band. An animation of the client moves the mask. Nothing of ours is over the contents, so the light cannot fall there. No code of ours runs each frame.
- **Three textures** of our own: `shine-strip`, `shine-corner` and the mask `shine-band`.
- **The choices:** Off (at the start), When it opens, Every 20 seconds, Every 8 seconds. Each place on the Borders page has its own.
- **The color** is the border's middle color, mostly white.
- **Who gets none:** nameplates and small icons; frames under 100 by 20; frames whose size is secret; aura buttons and buttons DaylightUI wants quiet, which take no script; tooltips, which open at every step of the mouse; portrait rings.
- **Motion effects** off in DaylightUI stops it. The page says so.

## Consequences

- It works on all six styles of ours. Daylight Default has none, because Lustre changes nothing there.
- A frame that changes its size during its first run starts that run again. Later it waits out a full pause first, so a frame that keeps changing its size, such as the threat meter, does not shine at each change.
- Where a portrait is set into a frame, the light stops at the portrait's ring.
- Not yet seen in the game.

## Alternatives considered

- **Four clipping frames,** one for each side, each with a band that moves in step: rounded corners would stay dark.
- **Moving the texture coordinates each frame:** code on every frame of the screen, for the same picture.
- **Always running:** it tires the eye, and many frames would move at once.
