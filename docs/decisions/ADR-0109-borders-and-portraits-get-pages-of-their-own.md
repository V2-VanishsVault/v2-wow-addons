# ADR-0109: Borders and portraits get pages of their own, and more looks

- **Status:** Accepted
- **Date:** 2026-12-27
- **Decided by:** Owner (a page each, with the Color page's layout; the looks below; gradients of up to five colors on circles, rings and borders); agent (what stands in which row, the line and its buttons, Undo, how a turned gradient is saved, the texture budget; reversible)
- **Related:** ADR-0021, ADR-0033, ADR-0103, ADR-0106, ADR-0107

## Context

ADR-0107 put borders, portrait rings and portrait images on one page of five long lists. The owner asked for a page each, laid out like the Color page (ADR-0106), and approved more looks: two borders, one ring, a realistic version of every image, and animated circles behind a portrait.

## Decision

- **Three pages:** Color, Borders and Portraits. The last two have the Color page's order: "Settings for", a live example, a line only when the choice may not show in game, Undo, the choices as tiles with a checkmark, then color. "None" is the first tile and stands for DaylightUI's own look; on Borders it is called "Daylight Default". Since 2026-12-28 the live example is DaylightUI's page sample, on all pages: it stays above the part that scrolls, as the owner asked.
- **Only what fits the pick is on the page.** Borders shows Glow for Glass, Metal and Finish for Brushed metal, and no colors for None or metal. Portraits is about one thing at a time: the ring, elites and bosses, rares, your own portrait, or the animated circle.
- **"Settings for" on Borders has one entry,** "Windows, frames and nameplates", because DaylightUI has one setting for all three.
- **More looks.** Borders: Glass and Brushed metal. Ring: Studs, a smooth ring with studs of steel, gold, iron or one picked color. Images: each of the five also realistic. Circles: animated designs for all nine classes, three for mages, two for warlocks and one for each other class. The owner approved every one as drawn. All are off until picked. Engraved borders and the rune ring stay dropped.
- **Colors** are tiles too: the accent, the 30 V2 colors with five shades each, and the V2 gradients with all their colors. A realistic image and Brushed metal have their own colors and take none; the page leaves the colors out and, for images, says why.
- **Invert gradient** adds `:invert` to the saved color word. The next gradient keeps the direction, a single color drops it.
- **Undo** takes back the last click on that page (`LookEdits.lua`). It is off when one of those settings was changed since, and after a reload. The sliders for the circle's speed and brightness are not part of it.
- **Reset page** is DaylightUI's own button, and it knows only the two sliders. So each page has a `resetAll` that puts all of its settings back to their defaults, the circles of every class too. Undo is gray afterwards; DaylightUI's own Undo takes the reset back. A border from another addon stays.
- **None for an image gives the dragon its own color back** in the same step. Otherwise None would leave a tinted dragon. A color picked after None still tints it.
- **A border glow setting the player changes while a style holds it is theirs.** `borderGlowKept` remembers its name, over a reload, until the style or its glow is picked again. The page says so when the light is off, with a button.
- **With nothing picked, the example follows DaylightUI's settings:** Heavy border, thickness, Border color and Gradient window borders for the border, Ring color for the ring. Images for your own portrait are turned round, as they are in game.
- **The line's button may write DaylightUI's settings,** such as Heavy border or a portrait that is off. This is a second exception to ADR-0106's rule, beside Shell style: `LookEdits.lua` writes them, only from the player's click, with `me.SetSetting`. If DaylightUI refuses one, all go back and the chat says so.
- **One set of helpers** draws the rows of all three pages (`PageKit.lua`). The Color page keeps its rows, words and behavior.
- **Pictures on the page are the real art,** made when their row is first shown. The circles turn only while their row is seen.
- **Old links:** `Lustre.looks` opens Borders, or Portraits when the link names one of its settings.
- **A class without circles** gets one sentence in place of the tiles. Every class has circles now, so nobody sees it.
- **The order of the designs matters:** without a picked design, another player's portrait shows the first one of their class. For warlocks that is Fumes (the owner's choice), then Hex.
- **Each new circle has its own gradient,** of three to five colors, as "The circle's own". They are not in "Made for the circles", which stays as it was. The colors of the lines are worked out from the gradient, as in the preview the owner approved.
- **A veil**, a turning mask of smoke, makes lines come and go in the new circles. "Two colors only" uses no masks, so it draws the layers that have a veil at 60% (the veils let through 49% to 71% on average).
- **The realistic images are AI-made** from our own drawings of the same five creatures and then fitted to them. They are not drawn by code, so `scripts/pinned-textures.ts` pins each file by its hash. The AI originals, their prompts and the fitting are in `tools/lustre-art/`. The README says how they were made.
- **The circles are our own line art, drawn by code,** and pinned too. `scripts/circles/` draws all twelve again, pixel for pixel.
- **The texture budget is 5.7 MiB**: the 534 files take 5.64 MiB, 1.1 of them for the circles of the eight classes that are not mages.
- **The metal faces hold V2 Rare Earth colors.** They stay under that pack's license, in `Textures/metal/` with a notice (ADR-0033).

## Consequences

- A new border, ring, image or circle needs no change to a page: the tiles come from the `STYLES` lists.
- DaylightUI refuses a page without a card. So both pages are declared with a card that only shows when nothing on the page works.
- DaylightUI leaves out a slider added later without a `default` on its row. `load_spec.lua` checks ours.
- The textures take 5.6 MiB; before any of the looks of ADR-0107 and this one they took 1.1 MiB. The game loads a picture only when it is shown.
- Nothing here has been seen in game yet.

## Alternatives considered

- **One page with a live example above five lists:** still too long, and the example can only be about one thing.
- **A dropdown for each choice:** a name does not show what a border looks like.
- **A separate switch setting for Invert:** two settings for one color, and Undo would need both.
- **Copying the Color page's code:** three copies of the same rows would drift apart.
