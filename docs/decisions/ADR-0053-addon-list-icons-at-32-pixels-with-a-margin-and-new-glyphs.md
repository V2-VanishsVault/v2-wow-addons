# ADR-0053: AddOn-list icons are drawn by script, small, and with a margin

- **Status:** Accepted
- **Date:** 2026-12-19
- **Decided by:** The owner, 2026-12-19, for the look (keep the circle, make it less pixelated, make Lightning Bug's icon glow); an agent, on its own proposal, for the technical choices (size, margin, supersampling)
- **Related:** [ADR-0003](ADR-0003-name-the-error-catcher-lightning-bug.md), [ADR-0023](ADR-0023-colors-from-the-v2-palette-with-themes-from-any-family.md), [ADR-0129](ADR-0129-lightning-bugs-icon-and-button-are-a-rendered-bug.md), [ADR-0130](ADR-0130-lustres-icon-is-a-photorealistic-gem.md) and [ADR-0131](ADR-0131-guide-tandems-icon-is-a-photorealistic-arrow.md) (the icons of today), `scripts/icons.ts`, [research 01](../research/01-wow-forever-platform.md) (`## IconTexture`)

## Context

Each AddOn's `.toc` file names an icon with `## IconTexture`; the game shows it in the AddOn list. `scripts/icons.ts` makes the icons, and `bun run check:icons` fails when one is missing or stale.

The owner's feedback on 2026-12-19, after seeing the first ones in the game: the circles "look bad" at that size, one was cut off at the top, and Lightning Bug's icon did not appear to glow.

The causes, found by the agent:

- The AddOn list draws the icon at about 16 pixels. The game shrinks a texture with bilinear filtering, which reads only a 2 x 2 block of texels per screen pixel. A 64-pixel texture shown at 16 skips three texels in four, so a thin ring breaks into jagged steps.
- The old disc touched the texture's edge. Filtering at the edge clamps, which cut the ring where it met the border.

## Decision

- **Every AddOn-list icon is made by `scripts/icons.ts`** into `addons/<AddOn>/Media/icon.png`. The output is deterministic, so `check:icons` can compare it. `check:icons` is part of `bun run check`.
- **Thin lines need a small file:** 32 x 32 pixels, so each screen pixel in the list averages one whole 2 x 2 block, with strokes at least one screen pixel wide.
- **A transparent margin** around the shape, so filtering never reaches the texture's edge.
- **Anti-aliasing** by supersampling: each output pixel is the average of an 8 x 8 grid.
- **Lightning Bug's glow is drawn into the picture,** because the list shows a still image.

The icons this record drew have been replaced since: Lightning Bug's by ADR-0129, Lustre's by ADR-0130, Guide Tandem's by ADR-0131. Those are 64 pixels, because they have no thin ring. The rules about the script, the check and the margin still hold.

## Consequences

- An icon change is a change in `scripts/icons.ts` or its source picture, then `bun scripts/icons.ts build`; the check catches a forgotten build.
- How an icon looks in the game still needs the owner's eye.

## Alternatives considered

- **Keep 64 pixels and thicken the strokes.** The ring still aliases at 16 pixels and the shapes get crude.
- **16-pixel icons.** Exactly the display size, but the list's size is not guaranteed and any scaling would blur.
- **Mipmapped or pre-blurred textures.** AddOn textures have no mipmap control here, and pre-blurring is guesswork.
- **Animate Lightning Bug's glow.** The AddOn list shows a still texture.
