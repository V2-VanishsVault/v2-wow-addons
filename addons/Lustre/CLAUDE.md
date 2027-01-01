# Lustre

A plugin for DaylightUI: "Lustre (DaylightUI Plugin)" in the AddOn list, folder `Lustre`. The build plan, with the shared `ns` fields, is [docs/plan/lustre.md](../../docs/plan/lustre.md).

## ADRs that govern it

| ADR | What it fixes for this AddOn |
| --- | --- |
| [0103](../../docs/decisions/ADR-0103-lustre-a-daylightui-plugin.md) | A companion plugin, and DaylightUI's rules for plugins |
| [0104](../../docs/decisions/ADR-0104-v2-gradients-in-daylightuis-gradient-settings.md) | Which V2 gradients, and gradient palettes through a guarded internal |
| [0106](../../docs/decisions/ADR-0106-a-gradients-page-that-applies-v2-gradients.md) | The Color page: places, live example, writes, None, Invert, Undo |
| [0107](../../docs/decisions/ADR-0107-border-styles-portrait-rings-and-portrait-images.md) | Border styles, portrait rings and images: the internals they use, and the fallback |
| [0109](../../docs/decisions/ADR-0109-borders-and-portraits-get-pages-of-their-own.md) | The Borders and Portraits pages, the looks added later, the AI-made images |
| [0110](../../docs/decisions/ADR-0110-flat-and-3d-bar-textures.md) | The flat bar textures (51 now), and the slices of bars in three or more colors |
| [0113](../../docs/decisions/ADR-0113-arrows-in-lustre.md) | The arrows: the art, the list, off means off, what is not certain |
| [0116](../../docs/decisions/ADR-0116-3d-looks-as-light-over-the-bars.md) | The 3D looks as light over the bars, the internals they use, the Textures page, the texture budget |
| [0118](../../docs/decisions/ADR-0118-borders-by-place-gem-colors-and-finishes.md) | Borders by place, the gem color, finishes, which box belongs to which place |
| [0119](../../docs/decisions/ADR-0119-one-portrait-look-at-a-time-and-metal-rings.md) | One portrait look at a time, metal rings and images, any circle for any class |
| [0120](../../docs/decisions/ADR-0120-3d-looks-by-name-in-the-texture-menus.md) | 3D looks by name in DaylightUI's texture menus |
| [0126](../../docs/decisions/ADR-0126-arrows-that-show-the-way-lie-tilted.md) | Arrows that show the way seen from the side; the arrows of Zygor, Guidelime and Azeroth Pilot Reloaded |
| [0127](../../docs/decisions/ADR-0127-borders-for-more-places.md) | Borders for small icons, other AddOns and the minimap: how each is told, the order, its part on thickness is superseded by 0147 |
| [0132](../../docs/decisions/ADR-0132-a-shine-that-runs-over-the-border.md) | The shine that runs over a border: how it is made, who gets one, when it runs |
| [0135](../../docs/decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | The fonts: which, where each comes from, their names, the budget |
| [0147](../../docs/decisions/ADR-0147-borders-as-wide-as-their-box-allows-and-on-action-buttons.md) | How wide a border is, the width for each place, action buttons, which bars keep DaylightUI's width |
| [0148](../../docs/decisions/ADR-0148-circles-with-new-sparks-a-direction-and-a-narrow-version.md) | The circles' sparks, direction, narrow version, and circles by specialization |
| [0149](../../docs/decisions/ADR-0149-place-direction-and-name-of-a-bar-and-who-gives-prices.md) | The Info Bar: a bar's place, direction and name, free bars, and who is asked for prices |
| [0150](../../docs/decisions/ADR-0150-day-and-night-wears-the-border-of-frames.md) | Day and Night wears the border of frames; no rims |
| [0155](../../docs/decisions/ADR-0155-the-cursor-page-replaces-daylightuis-ring.md) | The Cursor page: animations, trails, and a ring that stands in for DaylightUI's |
| [0157](../../docs/decisions/ADR-0157-the-spec-item-and-one-bar-at-a-time.md) | The Spec item, and never two data bars at a time |
| [0158](../../docs/decisions/ADR-0158-what-players-share-party-xp-and-activity.md) | Party XP and Activity: the one channel, what may be sent and when |
| [0159](../../docs/decisions/ADR-0159-banners-and-scenes.md) | Banners and Scenes: how DaylightUI's banners are taken over and given back |
| [0160](../../docs/decisions/ADR-0160-the-cast-bar-page.md) | The Cast Bar page: top or bottom, and what DaylightUI lacks |
| [0161](../../docs/decisions/ADR-0161-the-pack-as-built-and-circles-that-follow-the-talents.md) | The pack Lustre Circles, and circles that follow the talents |
| [0162](../../docs/decisions/ADR-0162-realistic-gray-bar-textures.md) | The realistic gray bar textures |
| [0163](../../docs/decisions/ADR-0163-weather-and-festive-decorations-on-one-layer.md) | Weather and festive decorations, and the layer they share |
| [0164](../../docs/decisions/ADR-0164-day-and-night-borders-follow-its-shape.md) | The border of Day and Night along the arch, the low arc and the ring |
| [0165](../../docs/decisions/ADR-0165-cursor-looks-that-circle-in-space.md) | Smaller cursor animations, and four looks that circle in space |
| [0166](../../docs/decisions/ADR-0166-spec-and-character-in-one-item.md) | Spec and character as one item, and real buttons in a tooltip |
| [0167](../../docs/decisions/ADR-0167-photoreal-scenes-and-the-gradient-rule.md) | The photoreal scenes, and never fading a texture with a gradient |
| [0168](../../docs/decisions/ADR-0168-weather-and-festive-find-frames-by-their-border.md) | How frames for weather and decorations are found, and lights that go out |
| [0169](../../docs/decisions/ADR-0169-the-cast-bar-example-is-daylightuis-preview.md) | The Cast Bar example, drawn by DaylightUI |
| [0170](../../docs/decisions/ADR-0170-gems-set-into-the-tilted-arrow.md) | The gem set into the tilted arrow, and the texture budget |
| [0171](../../docs/decisions/ADR-0171-every-circle-is-seen-to-turn.md) | How fast a circle must turn |
| [0175](../../docs/decisions/ADR-0175-day-and-night-follows-the-sky-of-the-game.md) | Sun and moon follow the signal of the game, and how the hours are learned |
| [0176](../../docs/decisions/ADR-0176-the-arrows-page-lists-only-loaded-guides.md) | The Arrows page lists only loaded guide AddOns |
| [0177](../../docs/decisions/ADR-0177-raised-scenes-give-way-only-to-real-windows.md) | What counts as a window for a raised scene |
| [0178](../../docs/decisions/ADR-0178-a-larger-spell-icon-on-the-cast-bar.md) | The larger spell icon on the cast bar |
| [0179](../../docs/decisions/ADR-0179-3d-portraits-that-step-out-of-the-frame.md) | 3D portraits that step out of the frame |
| [0180](../../docs/decisions/ADR-0180-the-lake-has-its-own-float-and-trout.md) | The float, the splashes and the trout of the fishing scene |
| [0182](../../docs/decisions/ADR-0182-the-cast-bar-by-school.md) | The cast bar by school |
| [0186](../../docs/decisions/ADR-0186-shape-and-border-of-the-spell-icon.md) | Shape and border of the spell icon |
| [0187](../../docs/decisions/ADR-0187-presets-are-lists-of-settings.md) | Presets |
| [0188](../../docs/decisions/ADR-0188-class-pictures-on-tooltips-as-built.md) | Pictures on tooltips |
| [0189](../../docs/decisions/ADR-0189-combat-text-adds-to-daylightuis-lines.md) | Combat Text |
| [0190](../../docs/decisions/ADR-0190-lustreapi-items-of-other-addons.md) | LustreAPI, the items of other AddOns |
| [0193](../../docs/decisions/ADR-0193-an-end-for-each-side.md) | Frame ends, one for each side |
| [0195](../../docs/decisions/ADR-0195-quiet-decorations-on-the-cast-bar.md) | How small and sparse the decorations on the cast bar are |
| [0196](../../docs/decisions/ADR-0196-our-plugins-follow-daylightuis-conventions.md) | Our pages and rows behave like DaylightUI's. "Rows of a page" below |
| [0197](../../docs/decisions/ADR-0197-how-the-two-halves-of-a-3d-portrait-are-laid.md) | The levels and models of 3D portraits that step out |
| [0198](../../docs/decisions/ADR-0198-one-window-for-welcome-news-and-overlaps.md) | One window for the welcome, the news and the overlaps, the same generated file in each AddOn |
| [0199](../../docs/decisions/ADR-0199-flights-with-pictures-and-a-postcard.md) | Flights: the window, the postcard, and how DaylightUI's timer is taken over |
| [0203](../../docs/decisions/ADR-0203-ring-and-pill-for-the-arrows-that-show-the-way.md) | Ring and Pill around the arrows that show the way, and where their words come from |
| [0204](../../docs/decisions/ADR-0204-border-styles-on-buff-and-debuff-icons.md) | Borders on buff and debuff icons: what we claim, and never a debuff's line |
| [0208](../../docs/decisions/ADR-0208-own-looks-keep-the-bar-colors.md) | Own looks keep the colors of health, power and cast bars |
| [0209](../../docs/decisions/ADR-0209-how-the-end-shapes-are-built.md) | The end shapes: our pictures on DaylightUI's masks, one function decides |
| [0210](../../docs/decisions/ADR-0210-own-presets-can-hold-the-layout.md) | Look only and Full presets; positions only through `Presets/Layout.lua` |
| [0211](../../docs/decisions/ADR-0211-our-borders-follow-the-end-shapes-in-pieces.md) | Our borders go round an end in pieces, without another mask |
| [0212](../../docs/decisions/ADR-0212-lustre-postcards-as-built.md) | The flight paintings are the pack Lustre Postcards |
| [0214](../../docs/decisions/ADR-0214-a-banner-of-our-own-for-achievements.md) | The achievement banner is ours, in its own file; the game's pop-up is never hidden |
| [0215](../../docs/decisions/ADR-0215-the-presets-example-is-the-players-own-frame.md) | The Presets example is the player's own frame; a new setting seen on it needs a place in `Presets/Picture.lua` |
| [0216](../../docs/decisions/ADR-0216-the-tooltip-look-in-pieces.md) | Tooltips: strength, portraits, dragon, bars, round corners and colors, in pieces that stop alone |
| [0217](../../docs/decisions/ADR-0217-presets-hold-the-tooltip-look.md) | Presets hold the tooltip settings; a new one needs a rule in `Presets/Rules.lua` |
| [0218](../../docs/decisions/ADR-0218-icons-on-objects-and-a-mark-for-quests.md) | Tooltips: an icon on objects, a gold ! behind quests, told by the game's marks on the lines |
| [0219](../../docs/decisions/ADR-0219-three-photoreal-banners.md) | Three banner styles are cut from pictures in `tools/banner-art/` |
| [0205](../../docs/decisions/ADR-0205-the-welcome-window-as-built.md) | The welcome window as built. Only `Welcome/Overlaps.lua` writes settings that are not ours there, in the click |
| [0024](../../docs/decisions/ADR-0024-v2-palette-data-keeps-its-own-license.md), [0033](../../docs/decisions/ADR-0033-ship-a-sampler-of-the-v2-gradient-packs.md) | The V2 data in `Data/` keeps its own licenses |
| [0016](../../docs/decisions/ADR-0016-combat-taint-and-secret-value-rules.md) | Taint and secret rules |

## Layout

| File | Holds | Written by |
| --- | --- | --- |
| `Core/Version.lua` | `ns.VERSION` | hand, release-please |
| `Core/Plugin.lua` | The API check, the plugin, its Overview page and seven options pages (Color with its cards at the top), the shared fields, `ns.Guard`, `ns.Internal`. Our one color (violet 70), for the sidebar and the name in chat (`ns.Say`), and `/dui lustre` | hand |
| `Data/` | `Palette.lua`, `Gradients.lua`, `ArrowColors.lua`, the V2 licenses, `NOTICE.md`. The whole folder is generated | `bun run lustre:build` |
| `Textures/` | The textures and `Manifest.lua`, from `scripts/textures.ts`: the drawings in that file (TGA: 15 bars and 19 animation textures, small tiles as 256 x 32 repeats), and the pictures of the files it imports (PNG): 22 more bar textures (14 of 256 x 32 in `scripts/bar-textures.ts`; of 512 x 64 four in `scripts/sharp-textures.ts` and one each in `wisps.ts`, `futhark-runes.ts`, `arcane-circle.ts` and `moonscript-strip.ts`), the light of the 3D looks (`scripts/bar-lights.ts`), border shading (`scripts/border-textures.ts`), portrait rings (`ring-textures.ts`) portrait images (`ornament-textures.ts`), glass, metal and studs. `circles/` (drawn by `scripts/circles/`) and the realistic images (`-real`, fitted by `tools/lustre-art/`) and `arrows/` (made by `tools/lustre-arrows/`) are pinned by hash (`scripts/pinned-textures.ts`); `infobar/look-*.blp` are the Info Bar's realistic looks, made by `tools/info-bar-art/build.ts` and not in the manifest, like `scenes/` from `tools/day-arc-art/build.ts`, `photo/` from `tools/scene-art/build.ts` and `flight/` from `tools/flight-art/build.ts`; `metal/` has its own license | `bun run textures:build` |
| `Media.lua` | Registers the bar textures with LibSharedMedia: all are flat; `ns.Media` | hand |
| `Fonts/` | 20 font families, each with its license and `NOTICE.md`, and `Catalog.lua` | `bun run fonts:fetch`, `bun run fonts:build`, from `tools/fonts/` |
| `Fonts.lua` | Registers the fonts with LibSharedMedia; DaylightUI's font menus list them | hand |
| `FillSlices.lua` | Lays the slices of bars in three or more colors again after a new bar texture | hand |
| `Finishes.lua` | The 3D looks: finds DaylightUI's bars and lays one texture of light over each; `ns.Finishes` | hand |
| `Gradients.lua` | Registers the gradient palettes | hand |
| `GradientPlaces.lua` | Where a gradient can go, what each place has now, writing, None, Invert, Undo | hand |
| `GradientLooks.lua` | How a place looks now, and why the player may not see its gradient; only reads | hand |
| `Overview.lua` | The Overview page: the mascot and words (ADR-0128). Loads before `Core/Plugin.lua` and reads nothing of ours | `bun run overview:build`, from `tools/overview/` |
| `PageKit.lua` | What our pages with settings are made of: the pinned live example with its line, dropdown, switch, tiles. `Kit.SwitchRow` measures its name, starts the words after it, and puts them on a second line where they do not fit. Also the reset arrow, `Kit.Record` (DaylightUI's Undo), `Kit.ChangedRow`, and `Kit.Toggle`, `Kit.Slider` and `Kit.Dropdown` for DaylightUI's own rows. How to use it stands at its top | hand |
| `GradientPage.lua` | The gradient cards of the Color page | hand |
| `LookEdits.lua` | What a click on a page saves, all or nothing, its own Undo, and DaylightUI's through `Kit.Record`. `page.Resets` gives a row its arrow | hand |
| `LookColors.lua` | The color rows of our pages: accent, V2 colors, shades, Invert, gradients. One arrow for all of them, over the first tiles: `LookColors.Rows(page.Resets({ ... }, key))` | hand |
| `Tints.lua` | The saved color words, the drawing of color strips | hand |
| `Metal.lua`, `Glass.lua` | The drawing of Brushed metal and of Glass; `Borders.lua` calls them | hand |
| `Shine.lua` | The light that runs over a border: a white copy of its shape behind a moving mask. `Borders.lua` and `Glass.lua` call it after each layout | hand |
| `Borders.lua` | The border styles: shading, the band's color, nameplates, portraits set into a frame, Neon's glow | hand |
| `BorderWidth.lua` | How wide a border is: the rule by size, our options before the maker's, and contents that did not ask for the width | hand |
| `ActionBorders.lua` | The borders of action buttons, in every shape | hand |
| `AuraBorders.lua` | The borders of buffs and debuffs, through DaylightUI's `Paint` | hand |
| `PortraitRings.lua` | Our pictures on DaylightUI's portrait rings | hand |
| `PortraitPop.lua` | 3D portraits that step out of the frame: two models of ours, one under and one over the ring. DaylightUI's own stays shown but empty, and in charge (ADR-0197) | hand |
| `Ornaments.lua` | The dragon in our colors, or our images in its place, by rank | hand |
| `CircleDesigns.lua`, `Circles.lua` | The animated circles: the designs as data, and what draws them | hand |
| `BorderPage.lua`, `PortraitPage.lua` | The Borders and the Portraits page | hand |
| `TexturePage.lua` | The Textures page: a 3D look for all bars or one kind, and its strength | hand |
| `ExampleColors.lua` | "Color of the example" on that page: the colors DaylightUI gives a bar, their menus, and what stands in without an internal | hand |
| `ArrowTilt.lua` | The arrow seen from the side: four flat facets, a stacked edge, and the stone let into a round, level setting (ADR-0170). `tools/lustre-arrows/tilt.ts` runs this file and draws it. Only `FIT` must match `tools/lustre-arrows/seat.ts` | hand |
| `ArrowArt.lua` | Draws one arrow, colors and turns it. Its top explains the calls | hand |
| `Arrows.lua` | The list of arrows, their switches and looks. Its top says what a target is | hand |
| `ArrowLayout.lua` | The Ring and the Pill around an arrow that shows the way. Its top explains the calls. Art: `Textures/arrow-layout/`, not in the manifest; change `scripts/arrow-layout-textures.ts`, run `build`, then look at the `sheet` | hand |
| `MapArrows.lua` | The player's own arrow on both maps | hand |
| `NavArrows.lua` | The arrows of DaylightUI, Polestar, RestedXP, Zygor, Guidelime and Azeroth Pilot Reloaded: ours on theirs. Its top explains `register` | hand |
| `ArrowPage.lua` | The Arrows page, made from that list | hand |
| `InfoBar/` | The Info Bar and its page, one file for each item in `Items/`. "The Info Bar" below | hand |
| `DayArc/` | Day and Night and its page. `Time.lua` also serves the Info Bar's Clock. Its fade is registered with `page`, a field that is not in DaylightUI's `API.md`, so that it shows while its page is open. The settings button of its handle goes to the row `dayArc.on`. "Day and Night" below | hand |
| `Cursor/` | The Cursor page. "Cursor" below | hand |
| `Banners/` | Banners and Scenes and its page. "Banners and Scenes" below | hand |
| `Flights/` | The flight window, the postcard on landing and their page. `Flights.lua` takes DaylightUI's timer over, `Arrival.lua` its welcome, `Card.lua` draws the card. DaylightUI's holders only get alpha 0, never `Hide`, and only while its timer is shown. Only `Banners.lua` touches the zone banner: use `Banners.Quiet`. The pictures are in Lustre Postcards; `Places.lua` has the row and the dark of each, and a place without one shows a landscape. `POOL` in `tools/flight-art/build.ts` is also in `Window.lua`: change both. Plan: `docs/plan/flights.md`, ADR-0199 | hand |
| `CastBar/` | The Cast Bar page. "Cast Bar" below | hand |
| `Presets/` | The Presets page: whole looks, Undo, the player's own looks, looks as text, and Full presets, which have the layout too. `Rules.lua` lists every setting a look may hold, `LayoutRules.lua` every position and size; a new one goes in there. `Picture.lua` draws the example, the player's own frame, only from the other pages' examples: `Borders.Picture`, `Borders.RingPicture`, `Rings.Picture`, `Circles.Picture`, `Pop.Figure`. What a look does not hold it takes from the frame of now. After a change run `bun scripts/presets-example-sheet.ts` and look at it. `Layout.lua` is the only file that uses DaylightUI's `Movers` and `DB`, behind `Layout.CanMove`. "Save over", "Delete" and a Full preset from a text ask for a second click by DaylightUI's rules, drawn by us, because its `confirm` field is not in `API.md`. Plan: `docs/plan/presets.md` | hand |
| `Tooltips/` | What Lustre adds to DaylightUI's tooltip card, and its page. The top of `Tooltips.lua` explains a **piece**: each has its own error field, so an error stops that piece alone. `Tooltips.lua`: the one painter, who a card is about, late portraits, the picture behind the text. `Card.lua`: the line, the corners, the words. `Bars.lua`: bars like the unit frames. `Portraits.lua`: the corner, 3D, the dragon (`bun scripts/tooltip-card-sheet.ts` draws it). The page has no Undo row: its rows are DaylightUI's. Plan: `docs/plan/lustre-tooltips.md` | hand |
| `Packs.lua`, `PackRow.lua`, `TalentTree.lua` | Finds and loads Lustre Circles and Lustre Postcards; the row about a pack on a page; which talent tree leads | hand |
| `FrameArt/` | The layer that hangs art on frames. Its top explains the calls. `Sources.lua` finds the frames DaylightUI does not tell of: meters, plugins, Polestar's window, Day and Night | hand |
| `Weather/`, `Festive/` | Two features on that layer, each with a page. "Weather and Festive" below | hand |
| `Shapes/` | The ends of the unit frames and cast bars. `Profiles.lua`: the outlines and where a border's line lies; `scripts/shape-textures.ts` has the same numbers. `Shapes.lua`: holds DaylightUI's settings and gives its masks our pictures (`maskOf` is the one place that says how); `ns.Shapes.EndAt(frame, side)` is for what draws along an end. `Pieces.lua` (`ns.EndPieces`): our borders along an end that is no straight line, in pieces with moved corners, without a mask; `bun scripts/shape-border-sheet.ts` draws them. `CastShapes.lua`: the cast bars; `CastBar.lua` owns the change to `CB.Middle` and asks it first. `Page.lua`: the page. Plan: `docs/plan/unit-shapes.md` | hand |
| `Animations/` | Bar animations, window animations, button glows | hand |
| `Swatches.lua` | The panel beside the color picker | hand |
| `Media/icon.png` | The AddOn-list icon: a photorealistic gem (ADR-0130) | `bun scripts/icons.ts build` |

## Rules

- **Never copy** DaylightUI's code, art, text or color values. Read its files only to learn what to call.
- **Public calls first** (its `API.md`). An internal is type-checked and called through `ns.Try` or `ns.Guard`, never a bare `pcall` (ADR-0117). It is listed in ADR-0104, ADR-0107, ADR-0110, ADR-0113 or ADR-0116, and its failure is reported, kept in a field (`ns.gradientsError`), and never raised into DaylightUI's code.
- **Write the player's DaylightUI settings only from the player's click**, only with `me.SetSetting`, and only in `GradientPlaces.lua` (ADR-0106) and `LookEdits.lua` (ADR-0109: Shell style, and the buttons beside the line). Never at load, and never `general.gradients.colors`.
- **The order of the writes matters:** color mode, count, colors. The later rows are hidden until the earlier ones are set. Putting back runs the same list backwards. A new place goes in the list there; read the exact setting names from DaylightUI's `Options.lua`, and check that its `.count` and `.c1` to `.c5` rows are on a page (the raid pages leave them out).
- **Every write redraws a DaylightUI module and its options page**, so many writes go through `run`, which spreads them over frames, puts all back after a refusal and lets no second change start.
- **What a place has is read, never saved.** The checkmark compares the saved colors with ours, both ways round. So no two gradients may have the same colors, or the same two ends, forward or reversed (`gradient_page_spec.lua` checks it).
- **The line under the example must be true and its button must work.** Name a bar only when `Places.Writable` allows its setting: one refused write takes the whole fix back. A color a plugin cannot know is outlined (`look.unknown`), never guessed.
- **None never overwrites the player's color.** `gradientBefore` holds what was there before our first gradient, and counts only while the place still has one of ours. It also holds the bar palette from before ours, under `general:gradients.palette`. "Reset page" on Color puts all of it back (`ns.ResetColors`). Keep its keys and `gradientInvert`'s: they are in the player's saved settings.
- `API.GetSetting` gives DaylightUI's own saved table, not a copy. Copy it before you keep or change it.
- **The page redraws on every setting change:** use `API.GetSetting` there, never `API.SettingRows`, which walks every row. `GradientPlaces.lua` keeps the rows by scope and drops only the scope that changed; ask it with `Places.Writable`. A row's `height` must be right on the first ask, from the parent's width: DaylightUI does not ask again. The search shows the same row on a second frame, so keep a view's frames by the row it was built in. No `OnUpdate`.
- **Off means off** (ADR-0107): with no choice on the Textures, Borders and Portraits pages, no hook, no claim, no held setting and no frame of ours exists. Switching a choice off undoes all four. The specs check it.
- **Code on internals runs through `ns.Guard(field, stop)`**: the first error is kept in `ns[field]`, `stop` puts DaylightUI's look back, and nothing under that field runs again.
- **A held setting the player changes is theirs.** DaylightUI drops our hold on it, but may tell us before it does so. So never call `API.Off` or `me.Override` from that event: note the name (`borderGlowKept`), and leave it out of the next hold.
- **Never hold or let go inside a change of a setting.** DaylightUI then names the one who made the change as the source, not "hold", and its Undo drops the click or saves the held values as the player's. Wait for the next frame (`Looks.SettleGlow` in `Borders.lua`). Nor write one setting twice in a click or a "Reset page": that costs the step too.
- **Only a band color means threat.** The focus look and a tooltip's quality color the outline alone; our band stays then.
- **Our color lists start at the top (or left).** DaylightUI's vertical pairs start at the bottom: turn them with `Tints.Reversed`.
- **A new setting of the Textures, Borders, Portraits or Arrows page** also goes in `ns.ResetTextures`, `ns.ResetBorders`, `ns.ResetPortraits` or `ns.ResetArrows`. DaylightUI's "Reset page" knows only the sliders.
- **Threat can be secret.** Never test `frame.threatFlag` or a classification; hand a flag to `SetAlphaFromBoolean` or `SetVertexColorFromBoolean`. Set a dragon's alpha last, because a color sets it to 1.
- **DaylightUI resizes windows without a new layout**: anchor every piece to the shell, never to a stored size. A portrait can leave its frame: hide what hung on its old join.
- **Another plugin can claim a part at any time**: ask at each paint, not once.
- **A new border, ring, image or circle** is one entry in its `STYLES` list (circles: `CircleDesigns.lua`), plus its textures; the page and `media_spec.lua` follow. Its `id` is saved in the player's settings, so keep it once shipped. The ratios at the top of `Borders.lua` must match `scripts/border-textures.ts`.
- **Circles:** the owner approved all twelve as drawn, so change no art, layer, strength, turn or gradient without asking. Every class has one; the first in the list is what other players of that class get while you have picked none for it (warlocks: `warlock-smoke`). At most eight layers and three masks a texture (art, wedge, veil). Something bright goes round in 100 seconds or less, or the circle seems to stand still (ADR-0171; a spec in `tests/LustreCircles/` holds the pack's circles and these to it). A veil turns with the group of a turn that takes as long: the blades' shadow depends on it. The "every design" specs in `circles_spec.lua` run over the whole list. `tests/Lustre/approved_circles.txt` holds the approved data: change a line there only after the owner has said yes, and add the lines of a new design (the failing spec prints them).
- **Narrow circles** (ADR-0148) are drawn from the full ones by `scripts/circles/narrow.ts`; `ns.NarrowCircle` in `CircleDesigns.lua` places them. The hole (1.1), the squeeze (0.56) and each design's size are in both, and `narrow.test.ts` compares them. After a change to a design's art, draw and pin its `-narrow-` layers too.
- **Sparks:** a `C_Timer.NewTimer` shows and hides each one; the animations only soften it. Keep it so: a spark must be seen even where an animation does nothing.
- **Circles and talents** (ADR-0161): `tree = 1..3` on a design names its talent tree. `TalentTree.lua` is the one reader of talent points; never match a tree by its place in the game's list. `Packs.lua` loads the packs, never in a fight. A picked circle that is missing stays saved.
- **Border width** (ADR-0147): our options lie before the maker's in `s.opts` and hold nothing themselves but `lustreChanges`. DaylightUI's modules write into `s.opts` at any time and all of it must reach the maker's: never give ours a plain key of the same name. Bars that measure by General's number (cast bars, swing, druid bars) keep DaylightUI's width. Action buttons are touched only while a style is picked for them.
- **A new place for borders** goes in `PARTS`, `PLACES`, `PARENT` and `IS` of `BorderLooks.lua`, in `borderDefaults` of `Core/Plugin.lua`, and in the sizes and words of `BorderPage.lua`. `Borders.lua` is at Lua's limit of 200 local variables: add no new one at the top level.
- A function made with `ns.Guard` answers nothing. Write its result into a local outside.
- **No script, prompt or source picture goes in this folder:** they live in `scripts/` and `tools/`, never here. `check:addons` refuses script and source file types, but it cannot tell a stray `.png` or `.md`. After a change to `scripts/circles/`, `tools/lustre-art/` or `tools/lustre-arrows/`, run its `check` (the commands are in the root `CLAUDE.md`).
- **A new arrow** is a file with `ns.Arrows.Register({ ... })`, before `ArrowPage.lua` in the `.toc`, and its id in `ARROWS` in `Core/Plugin.lua`. Its scripts, hooks and events run through the `Guard` that `Register` gives back. `off` must undo everything, also after half an `on`.
- **Another AddOn's arrow** is changed by alpha only: no `Show`, `Hide` or scale. Check the type of everything of theirs before use, and when it differs, stand aside with a short reason. Add each internal to the table in ADR-0113 or ADR-0126, with file and line. Never open Zygor's `Licence.lua`.
- **An arrow's angle and place can be nil or secret.** Hand an angle to `SetAngle` as it is; never compare or add to it. Make no table, function or string in what runs every frame. `GetPlayerMapPosition` makes a table, so it is asked 20 times a second.
- **Two textures that overlap need two levels.** On one layer and sublevel the game promises no order, and the specs cannot see it. Pass `under = true` to `Tints.Blend` for the lower one.
- **`PageKit.lua` draws all our pages with settings.** After a change there, `gradient_page_spec.lua` must pass unchanged. DaylightUI builds and updates hidden rows too, so make pictures in `paint` or `Draw`, never in `make`: hidden rows are not drawn. Nothing may move while a page is closed.
- **DaylightUI's checks on a page:** a page needs a card when it is registered, and a slider or toggle from `me.AddOptionsGroup` needs its own `default`. It leaves out what fails, with one line in chat.
- Every file after `Core/Plugin.lua` that calls DaylightUI starts with `if not ns.me then return end`: that is how the AddOn stays quiet without a DaylightUI it knows.
- **Names:** no "Vault", "Daylight" or "Bar" in a name the player sees. Two exceptions, the owner's wish: the first tile on Borders is "Daylight Default", and "Color of the example" on Textures has DaylightUI's own words, "Daylight gradient" among them. Do not rename them. Bar textures are "Lustre <Name>" in LibSharedMedia (ADR-0103).
- Register at file load. DaylightUI reads the player's saved palette before it paints, so a palette registered later would show the default first.
- Which V2 family stands for which DaylightUI key is `GROUPS` in `scripts/lustre.ts`. Its tests keep threat, casts and reactions apart from each other.
- **Gradients must be vivid** (the owner's wish, ADR-0104). `accentProblems` refuses gray, washed-out and too dark stops, and two ends that mix to gray, because glows and buttons show only the ends; `keepsMeaning` and `pairScore` pick the bar pairs. Before you change a pick or a limit, draw the result and look at it: numbers alone chose dull ones before.
- **Palette ids are saved in the player's DaylightUI settings.** One that disappears leaves the player with DaylightUI's own colors, without a message. From the first release on, keep every shipped id. An applied gradient is saved as plain colors, so changing one later leaves the old colors in place.
- **Glow styles** (`Animations/Glows.lua`): `draw` runs every frame, so it makes no tables, functions or strings. An `Edge` can't turn a corner, and DaylightUI cuts it off where a rounded corner's curve begins, so nothing important may lie only in a corner's strips. At most 24 pieces, or 32 if nothing moves. Colors come from `lo` and `hi`. `animations_spec.lua` checks jumps, flashes, piece counts and that each style shows both colors.
- **Swatches** (`Swatches.lua`): the panel offers only the steps in `SHOWN_STEPS`, by name (the owner's wish: nobody picks the very light and very dark ones). Keep all 19 steps in `Data/Palette.lua`: a color on a step that is not offered is still named and selects its family.
- Texture budget: `BUDGET_MIB` in `scripts/textures.ts`, 7.84 MiB for the files as shipped (ADR-0170). Nearly all of it is used, so a new texture needs it raised. A TGA that is not a bar ships only when an animation draws with it (`EFFECTS` there).
- **A new bar texture** is one drawing in `DRAWINGS` in `scripts/sharp-textures.ts` (512 x 64, crisp on a large unit frame) or `scripts/bar-textures.ts` (256 x 32), or a file of its own that `PICTURES` lists: gray and opaque, because DaylightUI stretches it over the bar and never tiles. Leave room above for the light: an average gray of 0.74 or less. Name it in `LIGHTS` when it is only light and shade (then the page says that a 3D look gives it two lights), and in `ONE_WAY` (or leave `tile` out) when its two ends do not meet. The owner keeps soft and crisp ones side by side, and refuses what is too bright and busy or looks like something else: look at it at 760 x 76 and 120 x 12. `Smoke` is the file `bar-smoke`, because `smoke` is a cloud of the animations; `Media.lua` leaves the `bar-` out. Then `bun run textures:build`, and the hashes and counts in `bar-textures.test.ts`, `sharp-textures.test.ts`, `pictures.test.ts`, `texture_page_spec.lua`, `media_spec.lua` and the README. `Media.lua` and the page follow the manifest.
- **A new 3D look** is one light in `LIGHT_DRAWINGS` in `scripts/bar-lights.ts` and one in `FINISH_LIGHTS` in `scripts/bar-textures.ts` that it is measured against, plus its entry in `FINISHES` in `Finishes.lua`. Then `bun run textures:build`, and the counts in `pictures.test.ts` and `media_spec.lua`. The page follows.
- **The light on a bar** is a texture of the bar itself, tied to its fill by DaylightUI's own calls. Never ask a bar for its value, and call nothing on a frame DaylightUI does not know. Ask `IsForbidden` first: a nameplate can be closed to AddOns later. A new kind of bar is one entry in `KINDS` and in `KIND_OF` or `KIND_BY_START`, and its default in `Core/Plugin.lua`.
- **Bar texture names are saved in the player's DaylightUI settings,** as "lsm:Lustre Fire", the ids of the looks and kinds in ours. From the first release on, keep every name, file and id.
- **LibSharedMedia cannot take a texture back,** so Lustre registers the same ones every time.
- **Pictures** are PNG, so read a texture's extension from `ext` in the manifest. Their `kind` says how to lay them: `relief` with BLEND, untinted, over a colored band; `tinted` takes the color or gradient; `highlight` goes over a tinted one in a light tint. A new style is one entry in `BORDER_STYLES`, `RING_STYLES` or `ORNAMENTS`, plus its drawing. Every ring needs three shapes and three widths, every portrait image three shapes.

## Rows of a page

ADR-0196. The model is `Weather/Page.lua`, and the top of `PageKit.lua` has the calls.

- **A plain setting is a row of DaylightUI's:** `Kit.Toggle`, `Kit.Slider` (with its `unit`), `Kit.Dropdown`. Then raise the sum in `load_spec.lua`, which counts them.
- **A row of the kit** is for pictures to pick from, for settings of a picked thing, and where a click does more than save one value.
- **The first row is `Kit.ChangedRow(PAGE)`.**
- **Each row of the kit that holds a setting gets its arrow** with `page.Resets`. A "Settings for" picker gets none: it is no setting.
- **Words beside a control only say why it cannot be used.** What it does is `desc`, a tooltip.
- **Save with `page.Save` or `page.Around`,** or inside `Kit.Record`, so that Ctrl+Z takes back the whole click. Not what writes over several frames (`GradientPlaces.lua`, `Presets/`): those have an Undo of their own. Draw again with `Kit.Refresh`.
- **What loses something asks for a second click:** 3 seconds, amber words without a period, and a second click within 0.25 seconds does not count.
- **A click that waits for the end of a fight says so:** `tip:Click` in the Info Bar's tooltips adds "(after combat)".

## The Info Bar

Brief, file list, shape of an item: [docs/plan/info-bar.md](../../docs/plan/info-bar.md). Decisions: [ADR-0112](../../docs/decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md), [0137](../../docs/decisions/ADR-0137-how-the-info-bar-is-laid-out.md), [0138](../../docs/decisions/ADR-0138-gloweys-recipes-gives-the-profession-details.md), [0139](../../docs/decisions/ADR-0139-the-info-bars-art-and-its-budget.md), [0140](../../docs/decisions/ADR-0140-helper-addons-fill-what-the-game-does-not-tell.md), [0141](../../docs/decisions/ADR-0141-realistic-looks-for-the-info-bar.md). The top of each file in `InfoBar/` says how to call it.

- **Off means off:** no event, timer, hold or room while `infoBar.on` is false. An item's events and timer run only while it stands on a shown bar. The example on the page reads an item once at each refresh, without its `start`, so `cells` must work then too.
- **Every list in the defaults stays empty.** DaylightUI takes default values out of saved lists. `IB.Seed` fills the first layout once: when the bar goes on, or when the page is first looked at.
- **Places change only through `IB.Add`, `Move`, `MoveBefore` and `Remove`.** An item stands in one place at a time. An id nobody registered stays saved.
- **No secure button is a child of a bar or anchored to one.** The hearthstone uses DaylightUI's caster, out of a fight.
- **Buttons in a tooltip** (ADR-0166): `tip:Buttons` gives one or two, and the tooltip then stays while the pointer is on it. They only press the game's own buttons, through DaylightUI's secure button laid over ours outside a fight. In a fight the item shows a line of words instead.
- **`Items/Stats.lua` is no item:** it supplies the character part of Spec's tooltip (`IB.Character`). An item that goes into another one is named in `MERGED` in `Settings.lua`, so that saved bars follow.
- **A new item** is a file in `Items/`, before `InfoBar\Page.lua` in the `.toc`. Keep its id and its setting keys once shipped. An error in it stops that item alone until a reload.
- **Items of other AddOns** come through `LustreAPI` in `InfoBar/Public.lua` ([API.md](API.md), [plan](../../docs/plan/info-bar-sdk.md)). Nothing of theirs reaches `View.lua` or `Tip.lua` unchecked: an error there stops all bars. A promised name is never changed or taken away within a major. A new one goes into `infobar_api_v1.txt`, `API.md` and `types/lustre-api.lua` together, with a new minor.
- **An item's `options` are DaylightUI's rows with short keys:** `worst` is saved as `infoBar.items.<id>.worst`, the default comes from the item's `defaults`, and `hidden(get)` and `disabled(get)` get the item's own `get`. The page asks once, at login. A switch for a part of the tooltip is called "Tooltip: ...".
- **The page:** one bar or one item in focus, kept until a reload, never saved. A new setting of a bar goes in `infoBarDefaults` in `Core/Plugin.lua`, `IB.Bar` and `Page.lua`. "Reset page" is `IB.Reset` and puts back all of `infoBar`.
- **Messages to other players go only through `InfoBar/Share.lua`,** with the item's switch as the last argument of `ns.Share.Send`: it is asked again right before the message leaves. What was done while a switch was off is never kept (ADR-0158).
- **Saved variables of our own:** `LustreActivityDB`, the history of Activity, and `LustreLedgerDB`, gold and what was told once. Both are repaired when damaged. Settings stay in DaylightUI's profile.
- **Dragging in the list** moves a ghost on `UIParent`. DaylightUI has no public call to scroll its page, so the list does not scroll by itself; the mouse wheel does, and the up and down buttons reach every place.
- **Place and direction are two settings** (ADR-0149): `place` and `way` ("auto", "flat", "upright"). Read them only through `IB.Bar`; change them only with `IB.SetPlace` and `IB.SetUpright`, which also set a thickness that fits. The old `edge` is moved by `IB.Migrate`; never write it.
- **A bar with an edge stands on it.** Dragged off it in unlock mode it becomes free (`pull` in `Bars.lua`); left off it by a change of ours it goes back (`settle`). A free bar takes no room and no part in the stack.
- **`FramePlaced` also fires for our own calls.** Whatever makes DaylightUI place a bar runs with `ours = true`, or the bar counts as dragged by the player. Never call `ResetMover` for a new place: it throws away the size set with the mouse wheel.
- **Room is made at the bottom only,** and only by bars that run along it.
- **A bar's name** comes from `IB.BarName`, never from the setting: it takes codes out.
- **A helper AddOn has an `id`,** saved in `infoBar.helpers.<kind>`: keep it once shipped. `IB.FollowHelper` names a setting of DaylightUI that Automatic follows.

## Day and Night

Plan and settings: [docs/plan/day-arc.md](../../docs/plan/day-arc.md). Decisions: [ADR-0143](../../docs/decisions/ADR-0143-day-and-night-is-a-part-of-its-own.md), [ADR-0150](../../docs/decisions/ADR-0150-day-and-night-wears-the-border-of-frames.md) and [ADR-0164](../../docs/decisions/ADR-0164-day-and-night-borders-follow-its-shape.md) for its border. The line wears DaylightUI's own, through `API.Skin`, known by `lustreDayArc = true`. The arch, the low arc and the ring get the same style bent along their outline, by `DayArc/Rim.lua` from what `Borders.Round` answers.

- **Off means off:** no frame is made before it is first on; no event and no timer while it is off.
- `Scene.At` runs every frame in the example: make no table, function or string in it.
- After a change, draw the sheets with `scripts/day-arc-sheet.ts` and look at them. They run the AddOn's own Lua, so no number stands there twice. `WIDEST` and `CELL` of `Rim.lua` are also in `scripts/day-arc-textures.ts`: change both.
- A new border style also needs its strip, `dayarc/rim-<style>`. The script draws it from `PROFILES`; add its name in `media_spec.lua`.
- `Time.Sky` is the one source for the position of the sun. Never draw it from a clock alone: `IsDayTime` decides between sun and moon.
- It takes the mouse's motion, never its clicks. Round the minimap DaylightUI's mover rests.
- A new landscape is an original in `tools/day-arc-art/`, its name in `LANDS` there and in `Scene.LANDS`. Keep the ids once shipped.

## Cursor

Plan: [docs/plan/cursor.md](../../docs/plan/cursor.md). Decisions: [ADR-0155](../../docs/decisions/ADR-0155-the-cursor-page-replaces-daylightuis-ring.md), [ADR-0165](../../docs/decisions/ADR-0165-cursor-looks-that-circle-in-space.md).

- `Around.lua`, `Trail.lua` and `Ring.lua` in `Cursor/` each have New and Set, and draw on the screen, in the page's example and on tiles. A new look is one entry in `LOOKS`; its id is saved, so keep it.
- Nothing in a Step function may make a table, a function or a string.
- `Cursor.lua` decides when each part shows and holds DaylightUI's ring. DaylightUI's modules hear of a changed setting only after a fight, so our ring waits until then.
- The art is in `Textures/cursor/`, not in the manifest: change `scripts/cursor-textures.ts`, run `build`, then look at the `sheet` (`cursor.png`, and `cursor-orbits.png` for the looks in space).
- A look with `space = true` circles in space: `Kit.Depth` and `Kit.Slant` in `Pieces.lua` place it, larger and on top in front. Draw no path.

## Banners and Scenes

Decisions: [ADR-0159](../../docs/decisions/ADR-0159-banners-and-scenes.md), [ADR-0167](../../docs/decisions/ADR-0167-photoreal-scenes-and-the-gradient-rule.md).

- DaylightUI decides when, where and how long. Never hide its banner: `Banners.lua` sets the alpha of its holder to 0 and puts it back at the end, after an error, and by a timer.
- With DaylightUI's own look picked for the banners and the scenes, there is no hook, frame or timer of ours. The banners start so; the scenes start with Photoreal.
- **Never set or animate the opacity of a texture with a gradient:** make it with `Kit.Silk`, and fade the frame it gets.
- `SceneArt.lua` draws the photoreal scenes on a child of DaylightUI's frame, whose alpha is 0 meanwhile and is always given back. `BENCHES` and `GLOWS` are also in `tools/scene-art/build.ts`: change both. Nothing in a step function may make a table, a function or a string. A net of water or fire moves about 30 times a second (`due30`), the nets by turns. Large glows are mixed in behind the objects, never added.
- A new style is one entry in `Styles.lua`; its id is saved, so keep it. Draw with `Pieces.lua`.
- Never raise Last light.
- `Achievements.lua` is the one banner that is wholly ours: DaylightUI has none for achievements. It is no part of `Banners.PARTS`, and a switch turns it on, not its style. It never plays over another banner: a new thing that takes the top of the screen goes into its `busy()`.
- The game's pop-up for an achievement goes on as always. While ours shows the same one, its pieces get alpha 0. Never hide that frame, set its own alpha or touch its animations: its end frees the place for the next pop-up. Turn off its clicks only, never `EnableMouse(false)`: one that came up under the mouse ends only once it hears the mouse leave (ADR-0214).
- Hang a new layer of a scene through `Art.Carry`, or it stays behind when the scene is raised. What is a window is decided in `Scenes.lua` alone (ADR-0177).
- The art of the banners and of the moving layers is in `Textures/banners/`, not in the manifest: change `scripts/banner-textures.ts`, run `build`, then look at the `sheet`. That of War banner, Golden wings and Crystals is in `Textures/banner-art/`, at most 1.75 MiB, from `tools/banner-art/build.ts`. That of the photoreal scenes is in `Textures/photo/`, at most 4.25 MiB, from `tools/scene-art/build.ts`; `scripts/scene-sheet.ts` draws them.

## Cast Bar

Plan: [docs/plan/cast-bar.md](../../docs/plan/cast-bar.md). Decisions: [ADR-0160](../../docs/decisions/ADR-0160-the-cast-bar-page.md), [ADR-0169](../../docs/decisions/ADR-0169-the-cast-bar-example-is-daylightuis-preview.md).

- `CastBar.lua` places the bar after DaylightUI has, only outside combat. Top means no hook of ours. Never call DaylightUI's full refresh from there: it would call us again without end.
- The larger spell icon is DaylightUI's own texture, lent to our frame and given back. It lies 12 levels over the holder of `API.Attach`, above all our border styles.
- `Words.lua` builds the text from its parts each time. Names may be secret: show them, never compare or shorten them.
- `Example.lua` draws the page's example with DaylightUI's own preview code (`PageSample` and `CastBar`, internals). Without them the plain drawing in `Page.lua` stands in. Look at it after each update of DaylightUI.
- Look by school ([ADR-0182](../../docs/decisions/ADR-0182-the-cast-bar-by-school.md), plan: [docs/plan/cast-schools.md](../../docs/plan/cast-schools.md)): `Schools.lua` says which school a spell is, `SchoolArt.lua` draws, `SchoolLook.lua` paints after DaylightUI. Never claim the fill there: that is for every cast bar. A paint is not a new cast, so it must not start the decoration again.
- The decorations stay within the budget of ADR-0195, which `scripts/cast-art.test.ts` measures. The rows and frames in `SchoolArt.lua` (`ROWS`, `LICK`) must match `LAYOUT` in `tools/cast-bar-art/build.ts`.
- What DaylightUI has is not built again; the page points to it. Quartz's code stays unread (GPL).

## Weather and Festive

Decisions: [ADR-0163](../../docs/decisions/ADR-0163-weather-and-festive-decorations-on-one-layer.md), [ADR-0168](../../docs/decisions/ADR-0168-weather-and-festive-find-frames-by-their-border.md).

- `FrameArt.KINDS` alone decides which kinds of frames get art. Hang everything on frames of our own, and leave the edge under a name tab free.
- `Sources.lua` finds the frames DaylightUI does not tell of, by its border shells, never by a list of AddOns. It skips shells with `alwaysLayout`: a script of ours there would raise an error or taint the game's work. `FrameArt.Offer(frame, id, shape)` offers another frame.
- **A light that goes on and off changes itself** and is drawn with BLEND. A glow added over a lit picture is not seen.
- What falls, sways or glows is an animation of the game. A timer runs only while something grows, melts or waits for a date.
- Never trust the weather's intensity or a holiday's number before the game has shown them. Secret calendar values are not read.
- The art is in `Textures/weather/` and `Textures/festive/`, not in the manifest: change `scripts/frame-art-textures.ts` or `scripts/festive-textures.ts`, run `build`, then look at the `sheet`.

## Checks

- `luajit tests/run.lua Lustre`: the specs run against our own fake of DaylightUI, `tests/stubs/daylightui.lua`, written from `API.md`. Nothing in it proves how the real one behaves. `page_labels_spec.lua` opens every page at four widths and refuses names and words that overlap; `frame_sources_spec.lua` has the frames `Sources.lua` finds.
- `bun run check:lustre`, `bun test scripts/lustre.test.ts`, `bun run check:textures`, `bun run check:addons Lustre`.
- Commit scope `lustre`; release tag `Lustre/v<version>`; CI check `Lustre CI`.

## Rules of the newer parts

- `BorderLooks.lua` holds the border styles, their settings for each place, and which place a box belongs to. It loads before `Borders.lua`, which is close to Lua's limit of 200 local variables: put new tables there. A dialog of DaylightUI without its window mark goes in `WINDOWS`, by its global name.
- **Small icons, other addons and the minimap** are parts of windows and frames. A part on "same" is skipped, so its boxes stay a window or a frame: never point it at all borders. Ask a frame's size, file or parent only for a part with a border of its own, and never compare a secret.
- DaylightUI never repaints the borders on aura buttons. When the lights of the places differ, `holdGlow` lays them out again.
- `Shine.lua`: `REACH` there and `SHINE_REACH` in `scripts/border-textures.ts` must be the same. It never lays a picture over the contents. Tooltips, small frames, aura buttons and quiet buttons get none.
- `Metal.lua`: with a tint, the face is on a frame of its own. Fade that frame, never the texture.
- `PortraitLooks.lua` says which of ring, own image and circle shows. A click on one of their tiles also saves `portraitLast`, in the same `page.Save`.
- Names such as "Lustre Fire (Tube)" are never registered in LibSharedMedia. Read a saved texture through `ns.Media.Flat` before you ask LibSharedMedia for its file.
