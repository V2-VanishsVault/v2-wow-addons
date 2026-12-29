# ADR-0129: Lightning Bug's icon and button are a rendered lightning bug

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** The owner, for the look (a glowing yellow abdomen, no circle, one of the lightning bugs of the mascot's picture, on the button too); an agent, for which bug, the rim, the sizes and the pulsing light (reversible)
- **Related:** ADR-0014 (the button), ADR-0053 (amended for this one icon), ADR-0108, ADR-0128, `scripts/firefly.ts`, `scripts/icons.ts`

## Context

The icon was a green beetle on a dark disc with a green ring. The owner wanted the abdomen to glow yellow and the circle gone. We drew that, and the owner then asked for one of the lightning bugs that fly around the mascot (ADR-0128) in its place, in the game's button as well.

## Decision

We will use one flying bug from the mascot's pictures, made for the owner:

- **The art** is `tools/lightning-bug-art/firefly.png`, 400 x 400, a clear background and no halo. `scripts/firefly.ts` adds a thin warm rim, so the dark body shows on a dark screen, and yellow light around the abdomen.
- **The icon,** `Media/icon.png`, is 64 x 64 and has no disc or ring. The AddOn list, the minimap button, broker displays and the bug button all use it.
- **The stores** get `docs/store/LightningBug-icon.png`, 400 x 400, CurseForge's size.
- **The button's light:** while there are unread errors, a soft light (`Media/glow.png`) pulses at the abdomen. It replaces the ring around the whole button.
- **The window** shows the bug before its title, in both looks. The line in the player's accent along the window's top is gone. Both at the owner's request.
- `Media/bug.png` and `Media/ring.png` are no longer shipped.

## Consequences

- The icon, the button and the mascot belong together.
- The picture has fine legs and feelers that fade at 16 pixels. The wings and the light still show.
- The minimap button keeps the round border that LibDBIcon draws, as every AddOn's does.
- Not yet seen in the game.

## Alternatives considered

- **The green beetle with a yellow abdomen,** drawn by code: clearer at 16 pixels, but flat beside the mascot. The owner preferred the rendered bug.
- **The bug from the picture that ships:** its wings are darker and it is lost sooner when small. The one we use is from another of the three pictures made that day.
