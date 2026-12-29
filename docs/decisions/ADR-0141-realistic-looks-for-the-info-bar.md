# ADR-0141: The Info Bar's looks are realistic pictures in long strips, shipped as BLP

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (realistic, true to each class, no separators, as little repetition as possible, credits may be used); agent (how they are made, cut and stored; reversible, open to the owner's veto)
- **Related:** amends [ADR-0139](ADR-0139-the-info-bars-art-and-its-budget.md) (its strips of 512 x 64, "no image services" and the budget), [ADR-0048](ADR-0048-texture-budgets-and-a-bar-kind.md), [the plan](../plan/info-bar.md)

## Context

The owner saw the drawn looks of ADR-0139 and turned them down: the separators and the repetition stood out. Asked for were realistic backgrounds that fit each class, such as green and purple smoke over scaly skin for the warlock, moon script for the mage, moss on wood for the druid, and stone with furry hides for the hunter.

A strip of 512 pixels repeats about ten times on a wide screen. A long strip as PNG would take about 700 KiB for each look.

## Decision

- **We will use AI-made pictures**, two for each look, made from text. The originals, their texts and the script are in `tools/info-bar-art/`.
- **Each look is one loop of 4096 x 64 pixels** without a seam, cut from the two pictures and blended. It repeats only after 2048 units of the interface. Each bar begins at another place in the loop, so two bars of one look differ.
- **It is never squeezed.** A bar up to 32 units thick shows a slice of the strip's middle. A thicker one shows it larger. An upright bar swaps the strip's two axes.
- **It ships as two BLP files of 2048 x 64**, Blizzard's own texture format, with DXT1 compression. `scripts/blp.ts` writes them. A file is 66,708 bytes. All 26 take 1.65 MiB.
- **These files have a budget of their own, 1.7 MiB.** The budget for our other textures becomes 6.2 MiB, which holds the Info Bar's icons, its sky and its frame.
- **The words stay readable.** The build presses bright parts down behind the text. A test holds white words at a contrast of 4.5 to 1 on 97 of 100 pixels in the middle. Text can be plain, outlined, shadowed or both. On these looks it is both unless the player picks something else.
- **A test guards against repetition.** It compares the 64 stretches of each loop with each other. It found that nine of the second pictures, made with the first as reference, were nearly copies. They were made again from texts of their own.

## Consequences

- Lustre grows by about 1.7 MiB for the looks. The game loads a file only when it is shown.
- The pictures can't be made again from their texts: a lost original is lost.
- Cutting them needs ImageMagick, so `bun tools/info-bar-art/build.ts check` is not part of `bun run check`. The checks compare the shipped files' hashes instead.
- DXT1 stores 4 colors for each block of 4 x 4 pixels, so very fine color steps get coarser. We measured 32 to 41 decibels against the original, and saw no blocks at the size of a bar.
- Our BLP header matches that of installed AddOns' files. The game itself has not loaded one of ours yet.
- The same way can make realistic gray textures for DaylightUI's bars ([the plan](../plan/lustre.md)).

## Alternatives considered

- **Better drawings by code:** they stay stylized. The owner asked for realistic ones.
- **One picture for each bar without any repeat:** a screen can be wider than any strip we would ship, and the files would double.
- **PNG or TGA:** 5 to 10 times the size on disk or in memory for a difference nobody sees at this height.
- **The strips in one tall sheet:** the game could not repeat a part of a sheet, and all looks would load at once.
