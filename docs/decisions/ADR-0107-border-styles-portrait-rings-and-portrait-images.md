# ADR-0107: Border styles, portrait rings and portrait images

- **Status:** Accepted
- **Date:** 2026-12-27
- **Decided by:** Owner (which styles, from drawn sheets; colors from the accent, the palette or a gradient; a choice of their own for elites and for rares); agent (the method, the page, the fallbacks; reversible)
- **Related:** ADR-0103, ADR-0104, ADR-0106, ADR-0109 (the pages, and the looks added later), [research 30](../research/30-daylightui-borders-portrait-rings-and-the-elite-dragon.md)

## Context

The owner wanted borders, portrait rings and images round the portrait in V2 colors, picked from sheets we drew. DaylightUI lets a plugin add a "shell style" and paint a claimed part of a frame, and both are public. But a shell style does not color the band of the border, does not reach nameplates, and does not run round a portrait set into its frame. A claimed dragon is claimed on every frame at once, for every rank.

## Decision

- **Styles.** Borders: Bezel, Neon tube, Double line, Jeweled. Portrait rings: Bevel, Twin, Rope, Gem. Images: Drake, Phoenix, Serpent, Thorned rose, Crystal crown. DaylightUI's own dragon can take our colors too. Engraved and Runes are dropped. ADR-0109 adds Glass, Brushed metal, Studs, realistic images and animated circles. Each part has one `STYLES` list, and its options page is built from it. The pages are Borders and Portraits (ADR-0109).
- **Off by default.** Lustre looks as before until the player picks something, and the first choice, None, gives DaylightUI's look back.
- **Colors** are saved as one word each: `accent`, `daylight`, `color:<family>:<step>` or `gradient:<key>`, with `:invert` at the end for the other direction (`Tints.lua`). A word we do not know is kept and counts as the default.
- **The border style is DaylightUI's own setting**, `general.shellStyle`, which a second setting of ours could only contradict. Our page writes it with `me.SetSetting`, on the player's click. This is an exception to ADR-0106's rule that only `GradientPlaces.lua` writes DaylightUI's settings.
- **Borders lay shading over DaylightUI's border** and hide none of it, so threat, quality colors, angled ends and secret flags go on working. We replace only DaylightUI's own dark band color. A Border color the player set there goes first. The hooks for this exist only while one of our styles is picked.
- **Neon tube holds DaylightUI's border glow on** (`me.Override`) while it is picked. The player's own glow settings come back afterwards.
- **Rings are claimed** (`me.Paint` with `owns = { "ring" }`), because DaylightUI sets the ring's picture again at every change of threat. If another plugin holds the ring, ours stays away and the page says so.
- **The dragon is not claimed.** If another plugin claims it, before or after us, ours lets go at the next paint and comes back when that claim ends. We paint after DaylightUI. For an image of ours, its dragon stays shown with alpha 0, so its threat eyes still light. A rank without a choice is never touched.
- **Elites and bosses, rares, and the player's own portrait** each have an image and a color, so rank stays readable. Nameplates take only the color. An image of ours shows on the player's own portrait with DaylightUI's dragon off as well. No other unit gets an image without a rank, because it would look like an elite. A party button that shows the player gets none either.
- **DaylightUI's Elite outline stays as it is:** gold or silver on a frame without a portrait and a name tab. It is as dark as a threat border, so we recognize it and do not paint it like threat.
- **The page says** that red, orange and pink are easy to confuse with the threat warning, under a color that has one of them. It does not forbid them.

## Internals used

`API.md` does not list these. Functions and tables are checked when Lustre loads or before a call. Fields of DaylightUI's frames, shells and joins mostly are not: a renamed one raises an error in our code, which `ns.Guard` catches, and that part goes back to DaylightUI's look for the session.

| Internal | Why | Without it, or after an error |
| --- | --- | --- |
| `Style.RestColorsOf`, `RestColors`, `BAND`, `BAND_LIT`, `GRADIENT_SHAPE`, `HEAVY_MIN_PX`, `IsHeavy`, `ShellSweeps`, `PaintShellColors` | The band's color at rest, and DaylightUI's own again on one frame we gave up | Border styles are not offered |
| `Style.ShellColorsFromBoolean`, `JoinBandFromBoolean`, `PaintJoin` | Threat only the client can tell; a portrait's ring in the border | Border styles are not offered |
| `Style.PickedShellStyle`, `GetShell`, `BorderPx`, `LookOf`, `Gradient`, `DUI.Pixel.Px` | Which style, whose shell, sizes | Border styles are not offered |
| `Style.GetSlant`, `GetCut`, `PaintEdge`, `ClipLike`, `DUI.ShellGlow.Lit` | Angled ends, gradients of three colors and more | That detail is left out |
| `Nameplates.ns.Body.Layout`, `.Paint` | Nameplates draw their border themselves | Nameplates keep DaylightUI's border shape, in our band color |
| `UnitFrames.ns.Socket.Layout`, `.Join` | The ring of a portrait set into its frame | That ring has our color without shading |
| `Style.AccentPair`, `AccentStops` | The accent as a gradient | One color, from `API.Accent` |
| A shell: `.opts` (`borderColor`, `bandColor`, `borderPair`, `coveredEnd`, `shellStyle`), `.band`, `.bandCap`, `.bandSlant`, `.lean` | The band's pieces, and what colors them now | The border styles switch off |
| A join (a portrait's ring in the border): `.band`, `.rings`, `.bands`, `.side`, `.color`, `.flag`, `.boolColors` (`on`, `off`, `a`), `.litNow` | The ring's pieces, its end, and threat on it | `.band`: the border styles switch off. The others: that detail is left out, or painted as at rest |
| What `Socket.Layout` is told: `geo.half`, `.wide`, `.shapeArt` | The ring's size and shape | The border styles switch off, or that ring has no shading |
| A nameplate's body: `.geo` (`T`, `R`, `one`, `W`, `H`, `l`, `r`, `heavy`), `.layers.band`, `.bandCap`, `.holder`, `.over`, `.opts`, `.borderColor`, `.bandColor`, `.glow`, `.shellMode` | The same for nameplates | The border styles switch off. Without `.geo`, nameplates get no shading |
| `frame.eliteEdge` | Telling the Elite outline from threat | The outline is painted like threat |
| `frame.ringFile` | The ring's shape and width | The ring takes only the color |
| `APIReport.Owned` | Whether another plugin holds a part | We claim without asking |
| `UnitFrames.ns.UF.PaintElite`, `ELITE_RING_COLORS`, `DRAGON_FILE`, `RING_FILE`, `RING_LIT_FILE`, `RING_COLOR`; `Nameplates.ns.Plate.PaintDragon` | Painting after each of DaylightUI's paints; the rank; the page's pictures | We paint only when DaylightUI tells painters, and ask the client for the rank |
| `Style.EdgePieces`, `PlaceSoftRing` | The clear pane of Glass | Glass is not offered |
| `Style.StopsBetween`, `JoinEdge`, `ShellGlow.PaintRing` | All colors of a gradient in the glow | The glow shows the first and last color |
| `Gradients.PaintRGB` | The player's class colors, as DaylightUI's Class gradient | One class color, from `API.ClassColor` |
| `frame.test.portraitClass` | The class of a sample frame, for the animated circles | A sample shows the circle of your own class |
| `portrait.shapeArt`, `.eliteColor`, `frame.portraitEdge`, `.threatFlag`, `.unitToken`, `.portraitFree`, `.socket` | Shape, side, color and threat of one frame | The round picture, mirrored for the left end, in our own gold or silver |

All of it runs through `ns.Guard`, and every error is reported (ADR-0117). An error about the border of one frame or nameplate costs that one alone: it has DaylightUI's border and band color until another style is picked. The fifth of them, or the first error in any other part, takes that part's hooks and claims out, puts DaylightUI's look back and keeps the message in `ns.bordersError`, `ns.ringsError`, `ns.ornamentsError` or `ns.circlesError`. The page then leaves that part out and says why. The other parts go on.

## Consequences

- Turning Lustre off leaves `Lustre:<style>` in `general.shellStyle`. DaylightUI draws its own border then, and ours is back when Lustre is.
- Our borders need DaylightUI's Heavy border and a thickness of 3 or more. The page says so while they are missing.
- One texture blends two colors. Borders and rings are drawn in slices, so they show all colors of a gradient; an image shows its first and last.
- Every DaylightUI update needs a look at the table above.
- ADR-0109 has the size of the pictures and the budget.

## Alternatives considered

- **A border of our own that hides DaylightUI's:** we would have to draw threat, quality, angled ends, joins and glows again.
- **Claiming the dragon:** then the colors DaylightUI gives every rank and the player's own dragon would have to be painted by us as well.
- **A border setting of our own beside Shell style:** two settings for one thing.
- **A menu per choice:** a name does not show what a border looks like. The page has a picture of each.
