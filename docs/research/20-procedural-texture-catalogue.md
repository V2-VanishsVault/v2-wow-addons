# A procedural texture catalogue, TrueTextures as inspiration, and the texture budget

Research note 20. Status: desk research, with prototype measurements in a scratch folder; nothing was run in the game. Date: 2026-12-18; fact-checked the same day (see Verification). Checked against the pinned Blizzard UI source (Gethe/wow-ui-source, branch `forever`, commit `28a0b34`, build 1.60.1.71427).

Scope: what the third-party AddOn TrueTextures does with textures and motion (read to learn, not to copy); a proposed catalogue of 48 original textures (49 before the fact-check; see Verification) drawn by code; and which file format is smallest on WoW: Forever. It was written for an earlier project; the parts about that project's own texture set and its size budget are left out here. Lustre's textures come from `scripts/textures.ts`, under the budget of [ADR-0048](../decisions/ADR-0048-texture-budgets-and-a-bar-kind.md).

## Summary

- **TrueTextures has no licence.** It has no licence file, nothing in its `.toc`, and no copyright header in any file. With no licence, all rights are reserved by default, so **its art and code must not be copied into the repository**. Reading it to learn is allowed under ADR-0019 and ADR-0021. Its generator script (named in a comment) is not included, so its method can only be guessed from the pictures. verified (local)
- **Its art is the opposite of our approach.** All 34 files are 512 x 64, uncompressed 32-bit TGA, fully opaque. 24 of them have the color baked in and 10 are gray so they can be tinted. 131,116 bytes each, 4.46 MB in all. The set this note compares them with is white, keeps its shape in alpha, and is tinted at run time. verified (local)
- **A catalogue of about 50 textures costs about 1.6 MB as TGA and about 235 KB as PNG.** The TGA figure is arithmetic (1,575,776 bytes for the 48 below; corrected). The PNG figure is an estimate from prototypes that were not kept, so it cannot be re-run; re-measured examples suggest it is on the high side. PNG is about 10 times smaller than our TGA for smooth shapes (10.5 times for today's set, unfiltered) and about 4 to 7 times smaller for noisy ones (a 5-octave fbm re-drawn at 128 x 128 came out 6.7 times smaller; corrected from "3 to 4"). measured
- **WoW: Forever loads TGA, BLP and PNG.** TGA is proven in game by our own masks. Blizzard's pinned UI tree ships four RGBA PNG masks as loose files, though no XML or Lua in the tree names them by path (the talent masks in use are atlases), so they show that the client knows PNG files, not that an AddOn's PNG draws. PNG is the smallest on disk for our use. BLP (DXT) is only smaller in video memory, which does not matter at these sizes, and we would need our own encoder.
- **Recommendation:** make every texture seamless, so motion is an engine animation. Start in TGA, and switch to RGBA PNG only after one in-game probe. Load-on-demand gains nothing for textures.

## TrueTextures: what it is (read to learn only)

Location: `~/Downloads/TrueTextures/` (`TrueTextures.toc`, `TrueTextures.lua` 117 lines, `Motion.lua` 409 lines, `Options.lua` 114 lines, `Textures/` 34 TGA files).

### Licence and reuse

- No `LICENSE`, `README` or `.md` file. The `.toc` has no licence field. No source file has a copyright or licence line. verified (local)
- So: **do not copy any texture, code or text from it**, not even a lightly edited texture. This matches how [research 02](02-wowforeverguides-and-ai-prompts.md) treated wowforeverguides, which also has no licence. Our catalogue below uses our own generators and names. Where a texture covers the same idea (fire, frost, arcane), it is drawn from first principles, never traced or sampled from their files. unverified (a reading of default copyright, not legal advice)

### What the AddOn does

- It is a companion to another AddOn, True Colors (`RequiredDeps: TrueColors`). It publishes a global table of texture paths, keyed by spell school, theme and profession. True Colors reads it on every cast and gives the path to `SetStatusBarTexture`. prior art (`TrueTextures.lua`)
- Settings are one saved table: a sub-table of art keys that are turned off, plus `still` and `slow` flags for motion. A function rebuilds the published tables in place, so the reader keeps the same table references. prior art
- `Options.lua` is a canvas panel in the Settings window with checkboxes (`Settings.RegisterCanvasLayoutCategory`). prior art

### What the art looks like (rendered to PNG in the scratch folder)

| File group | Look | Color |
| --- | --- | --- |
| Fire | Flame tongues rising from a bright base, with scattered sparks | baked orange |
| Frost | Ice cut into large cells with bright crack lines and star sparkles | baked blue |
| Arcane | Nebula clouds (layered noise) with star points | baked purple |
| Storm | Jagged lightning arcs over dark cloud noise | baked blue |
| Steel | Brushed metal: horizontal streaks with diagonal sheen bands | gray, tinted |
| Alchemy and other crafting professions | Soft cloudy noise with small bubble or circle details | gray, tinted (9 files; Fishing, Herbalism and Skinning have baked color) |

- **Almost none of them tile seamlessly.** Re-measured on all 34 files (mean per-channel difference, levels out of 255): between the left and right edge columns it is 6 to 75; between neighbouring columns inside the image it is 0.5 to 21. In 33 files the edge difference is larger than the inner one, often 5 to 25 times larger. The exception is `Crate`, whose edge columns match (0.9, against 5.9 inside), so it does wrap along x. measured (corrected: the first draft said "none" from eight sampled files)

### Motion technique (described in our own words)

- **Drift:** two copies of the art are drawn over the fill. Their texture coordinates are shifted each frame, half a cycle apart. Their alphas crossfade, so each copy jumps back to its start only while it is invisible. The reason: the art does not tile, so wrapping would show a seam. prior art (`Motion.lua`)
- **Glint:** a soft light band sweeps along the fill, drawn as two textures with a horizontal `SetGradient`, clipped to the fill's width and computed every frame. prior art
- **One driver:** a single `OnUpdate` frame runs only while some bar is animating. Settings: normal (the default), slow, or still. Drift periods are 3 s normal and 5.5 s slow; glint periods 3.5 s and 6.5 s. prior art
- **Finding bars:** it posts hooks with `hooksecurefunc` on bar methods and retries with `C_Timer.After(2, ...)`. It maps what `GetTexture` returns back to its paths by setting each path on a probe texture once, because the client may return something other than the path. It skips secret values with `issecretvalue`. prior art

**Lessons for us:** (1) If we generate seamless textures, a single texture can scroll with wrap `REPEAT` or the engine's `TextureCoordTranslation` animation: no second layer, no crossfade, no `OnUpdate`. (2) A glint can be one small `glint-band` texture moved by a `Translation` animation and masked to the fill, run by the engine. Whether a mask clips a translated texture cleanly needs a probe. unverified. (3) The `GetTexture` probe trick is worth knowing if we ever detect our own textures on other AddOns' bars.

## File formats on WoW: Forever

| Format | Evidence it loads | Size for our use | Notes |
| --- | --- | --- | --- |
| TGA (uncompressed 32-bit) | verified (client): our masks draw in game; the owner saw them | 4 bytes per texel + 18 | Deterministic, no codec. What we ship today |
| PNG (RGBA, color type 6) | verified (Blizzard source): the pinned tree ships `Blizzard_SharedTalentUI/talents-{diamond,hexagon,octagon,octagon-half}-mask.png`, listed in `Interface/ui-code-list.txt`, 8-bit RGBA, 64 or 128 square, 822 to 1,586 bytes; no XML or Lua in the tree loads them by path, so this shows the files ship, and loading is inferred. verified (local), [research 08](08-wow-rendering-capabilities.md): DaylightUI's PNGs loaded on Forever on an earlier install. community: PNG since retail 10.0.7, path must include `.png` (Wowpedia SetTexture) | about 10% of TGA for smooth shapes, 15 to 30% for fbm noise | The smallest on disk. Only RGBA PNG is backed by Blizzard's files; grayscale or palette PNG are unverified |
| BLP | verified (Blizzard source): the client's own format | DXT5 = 1 byte per texel, DXT1 = 0.5, palette + 8-bit alpha = 2 | Smallest in video memory, but needs our own DXT plus BLP2 encoder. DXT's 4 x 4 blocks soften crisp mask edges |

- **Research 16 contradicts research 08:** its row "Files are TGA or BLP with power-of-two sides" leaves PNG out. Note 08 and Blizzard's own PNG masks show PNG works. Note 16's row should be corrected when it is fact-checked. verified (local)
- **What to probe in game before using PNG:** an AddOn PNG as a `StatusBar` texture, as a `MaskTexture`, tiled with `SetHorizTile`, and registered through LibSharedMedia with the `.png` extension in the path. unverified
- **New files and restarts:** the repository assumes a new file needs a full client restart (a safe assumption). The wiki says `/reload` has been enough since 9.0.1 (research 08). Still unverified on Forever.
- **Determinism with PNG:** deflate output can change between zlib builds (for example after a Bun upgrade). With PNG, `check:textures` should compare decoded pixels, not bytes, or we should write our own small deflate encoder. unverified (risk)

## Proposed catalogue (original, procedural, for `scripts/textures.ts`)

Generator building blocks to add (all our own code): a periodic value or gradient noise lattice (noise that tiles because its lattice wraps), **fbm** (a sum of octaves whose periods divide the texture size, so it tiles), **ridged fbm** (1 - |n|), **periodic Voronoi** (F1 and F2 with the points copied to the 8 neighbouring tiles; F2 - F1 gives cell edges), **domain warp** (sample fbm at a position moved by another fbm), **polar warp** (swirls), and **SDF** shapes (signed distance functions: circle, ring, rounded box, hexagon, line segment, star). The existing 4 x 4 supersampling, `mulberry32` and determinism carry over. Prototypes of brushed metal, frosted glass, frost cracks, smoke, embers, a star flare, a ring glow, an arcane swirl, carbon weave and cloud noise were drawn in the scratch folder; they confirm the approaches and the sizes. They were not kept, so the PNG column below cannot be re-run; a white-alpha 5-octave fbm re-drawn at 128 x 128 during the fact-check came to 9,773 bytes as PNG, about half the 18 KB estimated for `cloud-noise`, so the column is probably on the high side. In the brushed-metal prototype the stretch axis was swapped: streaks need coarse cells along x and fine cells along y. measured

**Design point: bar fills used as LibSharedMedia `statusbar` textures.** Other AddOns call `SetStatusBarTexture(path)` with one texture and tint it, so for them a pattern needs **opaque gray RGB** (light and dark detail in color, alpha 255). Our rule "fill is white, shape in alpha" would let the background show through. Two options:

- (a) Add a kind such as `bar`: gray RGB, alpha 255, tinted by multiply.
- (b) Keep patterns as white-alpha `highlight` and `shade` layers over a tinted `white` fill, which only our own recipes can use.

We recommend (a) for the strips registered with LibSharedMedia and (b) for everything else. Owner's call ([ADR-0048](../decisions/ADR-0048-texture-budgets-and-a-bar-kind.md)).

Sizes: TGA = 18 + 4 x w x h. PNG is an estimate from the prototypes. Tile = repeats seamlessly. Kinds as in the manifest.

### Bar fills (strips that tile along x)

| Name | Size | Tile | Kind | TGA | PNG est. | Approach |
| --- | --- | --- | --- | --- | --- | --- |
| brushed-metal | 256x32 | yes | fill (bar) | 32,786 | 9.6 KB | fbm with few cells in x and many in y, plus one low-frequency sheen band |
| frosted-glass | 128x128 | yes | fill | 65,554 | 16 KB | fine fbm at low contrast plus sparse bright speckle |
| liquid | 256x64 | yes | fill (bar) | 65,554 | 14 KB | domain-warped fbm in horizontal bands; scroll it with `TextureCoordTranslation` |
| caustics | 128x128 | yes | highlight | 65,554 | 10 KB | ridged periodic Voronoi (thin bright F2 - F1 lines), slightly warped |
| hex-grid | 64x128 | yes | highlight | 32,786 | 2 KB | hexagon SDF outlines, drawn at 1:2 (width to height) and shown at 1:√3 through texture coordinates |
| carbon-weave | 16x16 | yes | fill | 1,042 | 0.15 KB | 4-texel checker of alternating half-sine ramps |
| scales | 64x64 | yes | fill | 16,402 | 3 KB | rows of overlapping circle SDFs, offset by half, shaded by distance |
| runes | 256x32 | yes | highlight | 32,786 | 4 KB | glyphs made from random strokes on a 3 x 4 node grid, seeded, so original by construction |
| circuit | 128x128 | yes | highlight | 65,554 | 5 KB | traces that walk a grid with 45-degree turns, ending in round pads |
| embers | 256x64 | yes | highlight | 65,554 | 6 KB | Gaussian sparks wrapped across the edge, over fbm that fades upward |
| frost-cracks | 256x64 | yes | highlight | 65,554 | 12 KB | periodic Voronoi edges plus faint fbm |
| rime | 256x32 | yes | highlight | 32,786 | 5 KB | branching frost along the top edge, fading down |
| smoke | 256x64 | yes | fill | 65,554 | 14 KB | twice domain-warped fbm (5 octaves), contrast curve |
| arcane-swirl | 128x128 | no | fill | 65,554 | 14.5 KB | polar warp of fbm (angle + k x radius), radial fade |
| lightning-arc | 256x64 | no | highlight | 65,554 | 3 KB | midpoint-displacement polyline drawn as an SDF with a glow falloff, plus 2 or 3 branches |
| stripes-thin | 32x32 | yes | fill | 4,114 | 0.2 KB | 45-degree stripes, 4 on and 4 off (the existing `stripes` is 8 and 8) |
| stripes-wide | 64x64 | yes | fill | 16,402 | 0.3 KB | 45-degree stripes, 16 on and 16 off, soft edges |
| chevrons | 32x32 | yes | fill | 4,114 | 0.3 KB | chevron SDF, period 16 |
| gloss-glass | 8x128 | no | highlight | 4,114 | 0.3 KB | sharp top highlight plus a weak low reflection band |
| gloss-round | 8x64 | no | highlight | 2,066 | 0.2 KB | cylinder profile (sine) for rounded-looking bars |
| pillow-highlight / pillow-shade | 64x64 each | no, slice 16 | highlight / shade | 16,402 each | 0.6 KB each | soft emboss toward the center, paired like the bevels |

### Backgrounds and noise families

| Name | Size | Tile | Kind | TGA | PNG est. | Approach |
| --- | --- | --- | --- | --- | --- | --- |
| cloud-noise | 128x128 | yes | fill | 65,554 | 18 KB | fbm, 5 octaves |
| ridged-noise | 128x128 | yes | fill | 65,554 | 16 KB | ridged multifractal (veins) |
| cell-noise | 128x128 | yes | fill | 65,554 | 14 KB | periodic Voronoi F1 (cobbles, cells) |
| noise-soft | 64x64 | yes | fill | 16,402 | 5 KB | single-octave smooth value noise |
| fibers | 128x128 | yes | fill | 65,554 | 18 KB | fbm plus short random strokes (parchment, paper) |
| pebble | 128x128 | yes | fill | 65,554 | 14 KB | Voronoi F1 bumps, lit as a height field (leather, stone) |
| linen | 64x64 | yes | fill | 16,402 | 6 KB | crossed fine sine threads plus noise |
| dots | 32x32 | yes | fill | 4,114 | 0.3 KB | halftone dot grid (circle SDF) |
| grid-lines | 32x32 | yes | fill | 4,114 | 0.2 KB | 1-texel grid lines (blueprint) |
| vignette | 128x128 | no | shade | 65,554 | 3 KB | darkening toward the edges, rounded-box distance |

### Effects: glows, flares, sparks (for animations and the later Lueur-like features)

| Name | Size | Tile | Kind | TGA | PNG est. | Approach |
| --- | --- | --- | --- | --- | --- | --- |
| glow-core | 64x64 | no | highlight | 16,402 | 1.5 KB | hot exponential core plus a wide Gaussian skirt (`soft-radial` has no hot core) |
| ring-glow | 128x128 | no | highlight | 65,554 | 5.6 KB | Gaussian around a radius of 0.7 (proc rings, targets) |
| shockwave | 128x128 | no | highlight | 65,554 | 3 KB | thin ring with a soft inner tail; pair with a Scale and Alpha animation |
| halo | 64x64 | no | highlight | 16,402 | 1 KB | hollow soft disc |
| flare-4 | 64x64 | no | highlight | 16,402 | 0.6 KB | 4-point star: core plus two thin falloff rays |
| starburst | 128x128 | no | highlight | 65,554 | 3 KB | 8 to 12 rays of random length, angular SDF |
| spark-streak | 64x16 | no | highlight | 4,114 | 0.3 KB | stretched Gaussian with a tail |
| spark-dot | 16x16 | no | highlight | 1,042 | 0.1 KB | tiny Gaussian (particles) |
| edge-glow | 8x64 | no | highlight | 2,066 | 0.2 KB | vertical Gaussian line (the spark at the end of a cast bar) |
| glint-band | 64x8 | no | highlight | 2,066 | 0.3 KB | soft band for sweeps moved by `Translation` |

### Masks

| Name | Size | Tile | Kind | TGA | PNG est. | Approach |
| --- | --- | --- | --- | --- | --- | --- |
| fade-h | 64x8 | no | mask | 2,066 | 0.2 KB | linear alpha ramp |
| mask-hex | 64x64 | no | mask | 16,402 | 0.5 KB | hexagon SDF, supersampled |
| mask-diamond | 64x64 | no | mask | 16,402 | 0.4 KB | rotated square SDF |
| mask-octagon | 64x64 | no | mask | 16,402 | 0.5 KB | octagon SDF |
| mask-squircle | 64x64 | no | mask | 16,402 | 0.5 KB | superellipse (n = 4) |
| mask-ring | 64x64 | no | mask | 16,402 | 1 KB | annulus (ring progress, swipes) |

Totals: 48 textures in 47 rows (the pillow pair counted as two), 1,575,776 bytes as TGA, about 234 KB as PNG, about 580 KB as BLP DXT5 with mipmaps (corrected from 49, 1,641,330 bytes, 238 KB and 590 KB: the draft total had one 128 x 128 texture too many). For comparison, TrueTextures alone is 4.46 MB. Not proposed here: flame flipbooks. A 4 x 4 grid of 64 x 64 frames is 256 x 256, which is 262 KB as TGA; flipbooks for the glow effects are in [research 21](21-glows-alerts-and-lueur.md).

## Revision after review (2026-12-18)

- **Names and provenance.** Some texture names followed the references' wording (`caustics`, `embers`, `frost-cracks`, `arcane-swirl`, `glint-band`, `spark-*`). They were to be renamed. The renders of TrueTextures' art made for this note were deleted from the scratch folder; a generator works from the parameter descriptions above only.
- **More bar strips.** Bar textures registered with LibSharedMedia are what players see in other AddOns' menus. Themes this catalogue lacks: marble, wood, riveted plate, vines (nature), light rays (holy), void smoke (shadow).

## Open questions

2. Does an AddOn RGBA PNG work on Forever as a StatusBar texture, a MaskTexture, tiled, and through LibSharedMedia? (Probe.)
3. Does a new file need a client restart on Forever, or only `/reload`? (Notes 08 and 16 disagree.)
4. Does a mask clip a texture moved by a `Translation` animation (for the glint), and does `TextureCoordTranslation` wrap cleanly on a `REPEAT` texture?
5. Does the client accept grayscale-only TGA or PNG (1 byte per texel)? Unverified, so not proposed.

## Verification

Adversarial fact-check, 2026-12-18. Goal: try to refute each tagged claim. Nothing was run in the game client. Blizzard facts were checked with `bun run api` and `bun run api:grep` against `.cache/wow-ui-source` (pin `28a0b34`, build 1.60.1.71427). TrueTextures was read to learn only; a scratch decoder computed numbers from its files, and nothing was rendered or copied (ADR-0051).

### Confirmed

| # | Claim | Method | Result |
| --- | --- | --- | --- |
| 1 | TrueTextures has no licence, no `README`, no copyright line; generator named in a comment but absent | Folder listing; `grep -i` for licence and copyright; `TrueTextures.lua` line 5 | Confirmed |
| 2 | 34 TGA files, 512 x 64, uncompressed 32-bit, fully opaque; 24 colored, 10 gray; 131,116 bytes each, 4.46 MB | Header bytes, minimum alpha and gray test per file | Confirmed (4,457,944 bytes) |
| 3 | Line counts 117, 409, 114; `RequiredDeps: TrueColors` | `wc -l`; the `.toc` | Confirmed |
| 4 | Drift crossfade, glint with `SetGradient`, one `OnUpdate` driver, `hooksecurefunc`, `C_Timer.After(2, ...)`, the `GetTexture` probe, `issecretvalue`, `Settings.RegisterCanvasLayoutCategory` | `Motion.lua`, `Options.lua`; the same names in the pinned source | Confirmed |
| 10 | Four Blizzard PNG masks: listed in `ui-code-list.txt`, RGBA 8-bit, 64 or 128 square, 822 to 1,586 bytes | Directory listing, IHDR bytes, `grep` | Confirmed. Weakened: nothing in the tree loads them by path (see below) |
| 11 | BLP is the client's own format | `api:grep` finds `.blp` paths in Blizzard Lua (for example raid target icons) | Confirmed |
| 12 | `TextureCoordTranslation` exists and Blizzard XML uses it; `SetHorizTile`, `IsKnownFile`, `IsLooseFile` exist | `bun run api`, `api:grep`, `UIFileAssetAPIDocumentation.lua` | Confirmed |
| 13 | Community: PNG since 10.0.7, path must include `.png`, `/reload` enough for new files since 9.0.1 | warcraft.wiki.gg, API TextureBase SetTexture (successor of the Wowpedia page cited) | Confirmed. The same page says custom images must be power-of-two |
| 14 | Note 16's row leaves PNG out; note 16 says restart, note 08 says `/reload` | Read both notes | Confirmed |
| 15 | Every TGA size in the catalogue equals 18 + 4 x w x h | Script over the table rows | Confirmed (all 47 rows) |

### Corrected

- **Catalogue count and total.** The tables hold 48 textures in 47 rows, 1,575,776 bytes as TGA, not 49 and 1,641,330 (one 128 x 128 texture too many in the draft total). PNG estimate 234 KB, not 238.
- **BLP estimate.** DXT5 with mipmaps and a 1,172-byte BLP2 header per file (148 bytes plus the 1,024-byte palette block) comes to about 583 KB for the 48, not 590 KB.
- **Seams.** Not "none": `Crate` wraps along x (edge difference 0.9 against 5.9 inside). Ranges re-measured on all 34 files.
- **Gray files.** The 10 gray files are Steel and nine crafting professions; Fishing, Herbalism and Skinning are colored.
- **Motion settings.** Normal is the default, with slow and still; the saved table also holds `still` and `slow` flags.
- **Noise ratio.** A re-drawn 5-octave fbm at 128 x 128 (white, shape in alpha) compressed 6.7 times as PNG, not 3 to 4 times. It came to 9,773 bytes against the table's 18 KB for `cloud-noise`, so the PNG column is probably high.
- **Hex grid.** The aspect wording was reversed: 64 x 128 is 1:2 width to height, shown at 1:√3.

### Weakened

- **PNG in Blizzard's tree.** The four masks ship and the client lists them, but no XML or Lua in the pinned tree loads them by path: the talent masks in use are atlases. They show that the client knows PNG files, not that an AddOn's PNG draws. The in-game probe stays the gate (ADR-0048 already requires it).

### Still unverified

- The PNG column per texture (prototypes not kept), and the looks in the TrueTextures table (renders deleted under ADR-0051; only mean colors were re-measured, and they match: Fire orange, Frost and Storm blue, Arcane purple).
- Every in-game question: PNG as StatusBar, mask, tile and LibSharedMedia path; `/reload` against restart on Forever; masks clipping a translated texture; `TextureCoordTranslation` wrapping on `REPEAT`; grayscale TGA or PNG.

## Sources

- prior art, read only (no licence): `~/Downloads/TrueTextures/TrueTextures.toc`, `TrueTextures.lua`, `Motion.lua`, `Options.lua`, `Textures/*.tga` (headers and pixels read by a scratch decoder; 8 rendered to PNG for viewing).
- Research [08](08-wow-rendering-capabilities.md) and [16](16-textures-gradients-animation.md).
- verified (Blizzard source), commit `28a0b34`: `Interface/ui-code-list.txt`, `Interface/AddOns/Blizzard_SharedTalentUI/talents-*-mask.png` (PNG headers read), `Blizzard_APIDocumentationGenerated/UIFileAssetAPIDocumentation.lua` (`IsKnownFile`, `IsLooseFile`), `bun run api SetTexture`.
- community: Wowpedia, Texture:SetTexture (PNG since 10.0.7), as cited in research 08: <https://wowpedia.fandom.com/wiki/API_Texture_SetTexture>; re-checked 2026-12-18 on warcraft.wiki.gg: <https://warcraft.wiki.gg/wiki/API_TextureBase_SetTexture>.
- measured: scratch decoders and prototype generators in the session's scratch folder (not kept in the repository).
