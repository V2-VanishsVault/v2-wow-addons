# ADR-0139: The Info Bar's art is drawn by our scripts, and the texture budget grows to 6.7 MiB

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (icons in one color or full color, which looks there are); agent (how they are drawn, the sizes, the budget; reversible, open to the owner's veto)
- **Amended by:** [ADR-0141](ADR-0141-realistic-looks-for-the-info-bar.md) (the looks are realistic pictures; new budgets)
- **Related:** [ADR-0048](ADR-0048-texture-budgets-and-a-bar-kind.md), [ADR-0110](ADR-0110-flat-and-3d-bar-textures.md), [ADR-0116](ADR-0116-3d-looks-as-light-over-the-bars.md), [ADR-0137](ADR-0137-how-the-info-bar-is-laid-out.md), [the plan](../plan/info-bar.md)

## Context

The Info Bar needs icons in one color and in full color, a background for rock, metal, wood, glass and each of the nine classes, and a sky for the clock. The texture budget had 17 KiB left. Blizzard's files for Forever name no picture for an anvil, frames per second, latency, memory, the character's stats, a boot or the weapon skills.

## Decision

- **All of it is drawn by code**, in `scripts/info-bar-shapes.ts`, `info-bar-icons.ts` and `info-bar-looks.ts`. No downloads and no image services. One picture is not: the firefly in color is Lightning Bug's own rendered bug (ADR-0129).
- **Full-color icons are the game's own where its files name one**, shown by reference, never copied. `InfoBar/Icons.lua` asks the game whether it has the atlas (a named part of a larger picture). If not, our drawing takes its place. Where we know of no picture we ship a painted one.
- **Each icon ships in 32 and 64 pixels.** The game reads only 2 by 2 texels (pixels of a picture) for each pixel of the screen, so a 64 shrunk to 14 looks torn. The 32 is used unless more than 32 pixels are to be filled.
- **A material is one strip of 512 x 64** that repeats along the bar. Its loud parts sit along the long edges. The middle is dark and quiet: white words have a contrast of 4.5 to 1 on at least 97 of 100 texels. A test holds this.
- **Light comes from exactly the top left.** An upright bar swaps the strip's two axes, which keeps that light where it is. So one strip serves both directions, without a second drawing.
- **The frame round the bar is one small gray picture**, colored for each look.
- **The budget is 6.7 MiB, 0.72 MiB more.** The 181 new files take about 720 KiB: 534 KiB for the 13 materials, 172 KiB for the icons, 14 KiB for the sky.

## Consequences

- Lustre's download grows by about 0.7 MiB. The game loads a file only when it is shown.
- The strips repeat every 256 pixels on a bar 32 pixels thick. A wide screen shows about ten repeats.
- `bun scripts/info-bar-sheet.ts` draws all of it on sample bars, to judge a change before it ships.
- New files need a full restart of the game, not a `/reload`.
- Not yet seen in the game: how the strips repeat, and which of the game's atlases are there.

## Alternatives considered

- **Strips in gray, colored by the player:** a third of the size, but wood, moss or glowing cracks need more than one color.
- **Strips of 512 x 32:** about half the size, but blurred on a thick bar and on a 4K screen.
- **Blizzard's rock and marble backgrounds:** by reference they cost nothing, but there are none for the classes, and theirs are square tiles made for windows.
- **One sheet with all icons:** fewer files, but a caller that forgets the coordinates shows the whole sheet.
