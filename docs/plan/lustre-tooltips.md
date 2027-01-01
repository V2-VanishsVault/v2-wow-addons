# Lustre's tooltips

A rich look with a picture for each class, painted on DaylightUI's tooltip card. It is in the first release ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)). Decision: [ADR-0153](../decisions/ADR-0153-our-look-on-daylightuis-tooltips.md). Facts: [note 40](../research/40-media-packs-and-tooltips.md).

**State on 2026-12-31:** steps 1 to 3 are built, with the class circles as stand-ins for the nine pictures. Not seen in the game. Steps 4 to 6 are open.

Checked on 2026-12-31 against the installed DaylightUI 3.5.3 (API 1.33) and the API docs of build 1.60.1.71427. "Proven" means read in that source. Nothing here was seen in the game.

## What the player sees

```text
+--------------------------------------------------+
| face   Name of the player               60       |
| 38px   class and tree   race        . : picture  |
|                                  . : : of the    |
| Guild                          . : : : class     |
| Zone                             . :   Name      |
| Item level                                  54   |
| Targeting                                 Name   |
| ===== health =================================== |
| ===== power ====================================\
+-------------------------------------------------+
```

- The text, its order, the bars, the place and the scale are DaylightUI's. The player sets them on its Tooltips page.
- The picture has the card's width and half that height, from the top. It starts at a third of the width and is strongest at the right edge.
- It lies behind the words, the bars and DaylightUI's color wash, and in front of the card's background.
- Its left and bottom edges are soft. On a low card it fades out before the card's end, so it never reaches the cut corner.

| Tooltip | Lustre adds | At the start |
| --- | --- | --- |
| A player | The picture of the class | On, with the page |
| An elite, rare or boss | Lustre's dragon at the right, in the color of the rank | On, with the page |
| Any other creature | Nothing | |
| An item or a spell | Its own icon, large and faint, in its own colors | Off |
| Anything else | Nothing | |

DaylightUI already colors its wash and its top light: by class for a player, by quality for an item. So we leave both alone.

## Settings

Page "Tooltips" (`Lustre.tooltips`), after Borders. All keys are under `tooltips`.

| Key | Words on the page | Choices | Start |
| --- | --- | --- | --- |
| `on` | Lustre's look on tooltips | On, off | Off |
| `picture` | Class pictures on players | On, off | On |
| `color` | Color of the picture | `class` Class color, `accent` Accent, `own` Its own colors | `class` |
| `strength` | Strength | Five tiles: 10, 15, 20, 25, 30 percent | 20 |
| `dragon` | Dragon on elites, rares and bosses | On, off | On |
| `icon` | Large icon on items and spells | On, off | Off |
| `mount` | Mount of a player. Not built: only if probe 2 allows it | On, off | On |

- **Strength** is how much of the picture covers the card. The first draft had 10 to 60. That would need pictures so dark that the compressed format shows bands. With 30 as the most, they can be brighter in the file and look the same.
- **All rows but `on` are gray** while `on` is off. `color` is gray while `picture` is off.
- **A text row:** "The border of tooltips comes from the Borders page." Its button opens `Lustre.borders`.
- **Undo and "Reset page"** work as on the Cast Bar page: `ns.LookEdits.New(true)` and `ns.ResetTooltips`.
- A change shows on the next tooltip.

### The example

A real card of DaylightUI's. Six tiles, "The example shows", pick what it is about: a made-up player, an elite, a rare, a boss, an item or a spell. Nine more pick the class of the player. A change on the page moves the example to what that change is seen on: the dragon to an elite, the large icon to an item, a class to the player. Strength and the main switch move it only away from a card that has no picture. Reset page goes back to the player. The picks are kept until a reload and never saved. DaylightUI draws the card with its own code, as [ADR-0169](../decisions/ADR-0169-the-cast-bar-example-is-daylightuis-preview.md) asks for the cast bar. Our own draw function puts the picture on it, so page and game agree.

- **Calls:** `RichPanel.For(holder)`, `Begin`, `Header`, `Gap`, `Row`, `Bar`, `Finish`. DaylightUI's own sample does the same on a plain frame (`Rich/Sample.lua`, `buildRich`; `Rich/Design.lua`, `Design.SAMPLES.player`).
- **Only the page draws it.** DaylightUI counts the example among its cards, and runs our painter on it without a unit when a painter starts or stops. That would take the picture off, so the painter leaves cards of the page alone, and the page draws again after each start and stop.
- **If one is missing, one breaks, or DaylightUI's tooltips are off:** no example, and the line "Point at a player to see it." DaylightUI does not run painters on its own samples, so its Tooltips page never shows our picture.

### What the page says when we cannot paint

`API.TooltipStyle()` is asked at login, when the page is drawn, and at `TooltipStyleChanged`.

| Answer | The page says | Button |
| --- | --- | --- |
| `"rich"` | Nothing | |
| `"simple"`, which also stands for Very simple | "This look needs DaylightUI's tooltip style Rich." | Use Rich |
| nil, `PrettyTooltip` is loaded | "PrettyTooltip draws your tooltips. To use Lustre's, switch it off in the AddOns list." | |
| nil, `DaylightAurora` is loaded and `DaylightUI_Tooltip` is not | "Aurora draws your tooltips. To use Lustre's, switch off Enable Aurora Tooltip on Aurora's Tooltip page and reload." | |
| nil otherwise | "DaylightUI's tooltips are switched off." | |

"Use Rich" writes the style through `ns.LookEdits`, from the click only, so Undo takes it back. If DaylightUI refuses, the chat says "DaylightUI did not take that change" with the reason.

The page also has a line for a DaylightUI without the parts we need, for an error of ours, and for a change that waits for the end of a fight.

## How it works

### DaylightUI's side, all proven

Paths are in `DaylightUI_Tooltip/Rich/` unless named. Line numbers are of 3.5.3 and will move; the function names matter.

| Fact | Where |
| --- | --- |
| Painters run at the end of a build that made a real card | `Rich.lua` 794 `Rich.Build`, 929 |
| `info` has `kind`, `unit`, `link` or `spellID`. Secret ones are left out | `Rich.lua` 636 `Rich.Painted` |
| A painter also runs once for each card when it starts, and when a card is first made. Then `info` may be nil | `DaylightUI/API.lua` 803 `startPainter`, 261 `Report.Made` |
| A refill with the same lines does not build, so it does not paint. The card stays as it was, with our picture | `Rich.lua` 861 |
| Every new layout, and the frame-only look, starts with `Panel.Begin(p, ...)` | `Panel.lua` 479; 1547 `Panel.Chrome` |
| The card, its background and its words are on three levels: background below the card, words above it | `Panel.lua` 262 `Panel.Level` |
| The wash is on the card itself, layer `BACKGROUND`, sublevel 1 | `Panel.lua` 210 `Panel.For` |
| The wash is painted in `Finish`, before the painters. Nothing paints it again in between | `Panel.lua` 1319, 1404 |
| The card is a child of the tooltip, hides with it, and is lent whole to the fading copy | `Panel.lua` 210, 1700; `Ghost.lua` |
| DaylightUI makes strange children of the tooltip invisible. Ours hang on the card, so they are not touched | `Panel.lua` 1651 |
| The fight pill is another frame | `Rich.lua` 794; `Pill.lua` |

### The painter

1. `me.Paint("tooltip", paint)`, without claims. Any other plugin keeps what it claimed.
2. `me.Hook(ns.Internal("Tooltip", "RichPanel"), "Begin", clear)`. It runs after `Begin` and hides our layer of that card. `paint` shows it again if the new card gets one.
3. The paints that come while the painter starts are skipped: their `info` is that of an older tooltip, or nil.
4. Both start at login if `on` is set and the style is Rich. Both stop with `API.Off(handle)` and `me.Unhook(handle)`, and every layer hides.
5. If `RichPanel` or `Begin` is missing, or `me.Hook` answers false, nothing starts and the page says that it does not work with this version of DaylightUI. Without the hook an old picture could stay on a card that is only a frame.

**The hook replaces the first draft's way.** That was `TooltipDataProcessor.AddTooltipPostCall` and the field `panel.chrome`. It would have failed: DaylightUI only marks the card in that call (`Rich.Filled`, line 48) and builds it later, at Show or at the next update. We would have read the state of the card before. The hook also can be taken back, and needs no code of Blizzard's. It is the same tool as in `PortraitPop.lua`.

### One paint

```text
paint(panel, parts, info)
  no info, or kind "other"                 -> nothing
  kind "unit":  UnitIsPlayer(unit)         -> UnitClassBase(unit) -> class picture
                else UnitClassification    -> elite, worldboss, rare, rareelite -> dragon
  kind "item":  C_Item.GetItemIconByID(info.link)          -> icon, if switched on
  kind "spell": C_Spell.GetSpellTexture(info.spellID)      -> icon, if switched on
```

- Every answer goes through `issecretvalue` before anything else is done with it. Secret, nil or an unknown class means nothing is drawn.
- `UnitClassBase` may return nothing at all.
- **Colors:** the class with `API.ClassColor(class)`, the softened color DaylightUI's own cards use; the accent with `Tints.Accent()`. For both the picture is made gray with `SetDesaturated(true)` and tinted with `SetVertexColor(r, g, b)`, then `SetAlpha(strength)`. An accent with several colors gives one, its middle (`Tints.At(stops, 0.5)`): a texture with a gradient turns gray when its alpha is set ([ADR-0167](../decisions/ADR-0167-photoreal-scenes-and-the-gradient-rule.md)). The dragon is gray already: gold for an elite, red for a boss, silver for a rare.
- **Cost:** one layer for each tooltip frame, at most six, made at its first picture. A few calls for each new card. No timer, no work on each frame, nothing asked of the server.

### The layer

- **One texture** on `parts.panel`, layer `BACKGROUND`, sublevel 0: over the card's background, under the wash and the words.
- **Inset** by the border's width: `DUI.Pixel.Px(panel, DUI.Style.BorderPx(panel))`, as `DayArc/Scene.lua` does, and 1 when that is missing.
- **Size:** anchored at the top left and the top right, so its width is the card's. Its height is half of `panel:GetWidth()`. That can be secret when the tooltip hangs on something secret; then 150, half of DaylightUI's 300.
- **Two masks from one file,** wrapped with `CLAMPTOBLACKADDITIVE`. The first covers the picture. The second covers the whole card. Where both are white the picture shows. So a tall card has no hard line below the picture, and a low card fades before its end. Nothing has to be measured. Lustre already puts two masks on one texture (`Metal.lua`, `DayArc/Scene.lua`).
- **Dragon, icon and the stand-ins** use the same texture, square, at the right, half the card's width and 150 units at most. A picture without `square` in `PICTURES` fills the width, as the nine will.

## The art

### What exists already in Lustre

| Art | For classes? | Use here |
| --- | --- | --- |
| 12 class circles in `Textures/circles/`, white lines, main parts 512 x 512. All nine classes have one; mages have three, warlocks two | Yes | The stand-in until the nine pictures are there, and in the specs. They need no new file |
| 17 more circles in the pack Lustre Circles | Yes, by talent tree | None. The pack is optional |
| The images round portraits: drake, phoenix, serpent, thorned rose, crystal crown, 256 x 256 | No | `ornament-drake-round` is the dragon on elites |
| The photoreal scenes, bar textures and looks of the Info Bar | No | None |

The circles are not offered as a choice: [ADR-0153](../decisions/ADR-0153-our-look-on-daylightuis-tooltips.md) turned down drawn emblems. They are made to turn round a portrait, and lines behind text disturb more than a soft photo.

The stand-ins, `Textures/circles/<name>.png`: `warrior-swords`, `oathbound-knot`, `wildhunt-bows`, `rogue-daggers`, `vesper-wings`, `stormcall-bolts`, `astral-star`, `warlock-hex-star`, `wildgrove-antler`.

### What is new

| File | Count | Size | Bytes |
| --- | --- | --- | --- |
| `Textures/tooltip/<class>.blp`, DXT1 | 9 | 512 x 256 | 66,708 each, 600,372 together (0.57 MiB) |
| `Textures/tooltip/edge.png`, the mask | 1 | 256 x 128 | A few KB |

The budget is 0.6 MiB. The pictures hardly shrink in the zip. A picture takes 64 KiB of graphics memory once it was shown, all nine 0.56 MiB. Dragon and icons cost nothing new.

| Class | Picture |
| --- | --- |
| Warrior | A notched sword and a dented helmet on dark steel |
| Paladin | A war hammer laid on an open book, a low gold light |
| Hunter | A longbow and fletched arrows on wolf fur |
| Rogue | Two daggers and a hood in smoke |
| Priest | A candle, prayer beads, a folded white stole |
| Shaman | Carved totems in rain, one flash behind them |
| Mage | A staff's crystal over open pages, dust in the light |
| Warlock | A horned skull with candles, thin green smoke |
| Druid | Antlers, moss and leaves in moonlight |

- **Kind of art:** realistic still lifes, AI-made from our own text, like the Info Bar's looks. No faces, no faction signs, no signs of the game, no writing.
- **Shape:** the subject lies in the right half, and its main part in the upper 60 percent, because a low card hides the rest. The left third is almost black.
- **It must work in gray:** in the class's color only light and dark are left. The sheet shows both.
- **Light:** the build limits the brightest spot, at about 150 of 255. The test puts each picture on DaylightUI's background at 95 percent over white snow, with the wash, at strength 30. Ordinary text in DaylightUI's tan must keep 4.5 to 1. Names in class or warning colors can be lower: some have less than that on the plain card too.
- **Sources** go in `tools/tooltip-art/`: originals, `prompts.json`, `build.ts` (`build`, `check`), `shipped.json`, a README. `build.ts` also draws the mask. So far it draws only that, and `prompts.json` is a proposal. The pattern is `tools/scene-art/`.

## In a fight, and under restrictions

| Case | What happens | Known from |
| --- | --- | --- |
| A player's card in a fight | As outside. A tooltip is not protected, so textures may change in combat | Source |
| A dungeon or PvP hides the lines | DaylightUI builds the card from the unit alone and still calls painters. The picture stays | `Rich.lua` 829, 929 |
| The class of a stranger | The docs keep a class secret only when no player controls the unit and it is not in your group. So every player's should be readable. If it is secret: no picture | Docs; probe 1 |
| The rank of a creature | Not marked secret. If it is: no dragon | Docs |
| An item's or spell's lines are secret, or the game put frames of its own in | The card is only a frame. `Begin` has hidden ours | `Rich.lua` 97 |
| The fight pill shows | Nothing of ours is on it | Source |

## Not doable, and why

| Wish | Why not |
| --- | --- |
| A picture on Simple, Very simple, PrettyTooltip or Aurora | DaylightUI calls painters only for the Rich card. Aurora's panels are private |
| Aurora's tooltips and ours together | Aurora switches `DaylightUI_Tooltip` off |
| The class of a creature | It is secret under restrictions, and means little to the player |
| A picture on the fight pill | It is one line high |
| A picture when the game keeps the class secret | We may not read it, and a secret cannot pick a file |
| Our switches on DaylightUI's Tooltips page | A plugin has pages of its own |

Left out by choice: a picture for each talent tree (27 pictures, 1.7 MiB, and the tree of others is only known after an inspect), pictures for creature types, and moving pictures.

## Risks

| Risk | Answer |
| --- | --- |
| **Taint:** our code runs in a tooltip's Show | It runs in DaylightUI's, which hooks after the game. We write nothing on the game's frames and keep layers in a table with weak keys |
| **DaylightUI changes `Panel.Begin`** | The page says that it does not work, and the card is DaylightUI's own |
| **An error in our code** | `ns.Guard("tooltipsError", stop)`: reported once, everything of ours hidden, painter and hook given back |
| **A thick border of ours** covers or misses the picture's edge | The inset follows the border's width. A test row looks at it |
| **Weather or Festive on tooltips** lies on the same card | They hang on `API.Attach`, above the card. Both are off for tooltips at the start |
| **A picture is too weak in a dark class color** | The owner sees a sheet of all nine before they go in |

## Probes

Type each with DaylightUI's style Rich. `/reload` ends probe 1.

### 1. What a card tells, and when a class is secret

```text
/run DaylightUI.API.For("Lustre").Paint("tooltip",function(f,p,i)if i then local c=i.unit and UnitClassBase(i.unit)print(i.kind,i.unit,InCombatLockdown(),issecretvalue(c)and"secret"or c,issecretvalue(f:GetWidth()))end end)
```

Point at yourself, a stranger, a group member, an easy hostile mob in a fight, an item, and a spell in a fight. If you can, do the same in a dungeon and in a battleground.

| Answer | Meaning |
| --- | --- |
| `unit mouseover true MAGE false` | As expected: the picture shows in a fight |
| `secret` for a stranger | No picture for strangers there. Nothing to change; the page gets a line that says so |
| `true` at the end | The width is secret there. The height of 150 is used. Nothing to change |
| No line for a player's card | DaylightUI drew only a frame, or the pill. Nothing of ours shows |

No answer changes the design. So the build need not wait.

### 2. Mounts

Target a player who is riding, outside a fight:

```text
/run for i=1,40 do local a=C_UnitAuras.GetAuraDataByIndex("target",i,"HELPFUL")if not a then break end local m=C_MountJournal.GetMountFromSpell(a.spellId)if m then print(a.name,m,(select(3,C_MountJournal.GetMountInfoExtraByID(m))))end end print("done")
```

| Answer | Meaning |
| --- | --- |
| A name, a number and a source | Build step 6 with both |
| A name and a number, no source | Step 6 shows the name alone |
| Only `done` while riding | The game does not know its mounts there. Step 6 and its setting are dropped |
| An error | The same |

## Files

| File | What | Shared |
| --- | --- | --- |
| `addons/Lustre/Tooltips/Tooltips.lua` | The painter, the hook, the layer, who draws | |
| `addons/Lustre/Tooltips/Page.lua` | The page and its example | |
| `addons/Lustre/Textures/tooltip/` | Nine pictures and the mask | |
| `addons/Lustre/Lustre.toc` | Two lines, after `CastBar\Page.lua` | Yes |
| `addons/Lustre/Core/Plugin.lua` | Defaults, and the page after Borders | Yes |
| `tests/Lustre/tooltips_spec.lua`, `tooltip_page_spec.lua` | Specs | |
| `tests/stubs/daylightui.lua` | `API.TooltipStyle` that a spec can set | Yes |
| `tests/Lustre/load_spec.lua` | If it counts pages or files | Yes |
| `tools/tooltip-art/`, `scripts/tooltip-art.test.ts`, `scripts/tooltip-sheet.ts` | Sources, build, test, sheet | |
| `scripts/addons.ts` | The new folder in Lustre's `extraPaths` | Yes |
| `CLAUDE.md`, `addons/Lustre/README.md`, `tools/overview/` | The page and the commands | Yes |
| `docs/` | A new ADR, rows in the test run, work log | Yes |

The ADR records what differs from ADR-0153: the hook instead of an internal field, and the wash left to DaylightUI.

## Build steps

| Step | What | Needs |
| --- | --- | --- |
| 1 | `Tooltips.lua` with the class picture, colors and strength, on the stand-ins; the mask; the specs | Nothing |
| 2 | `Page.lua` with the example, the rows and the lines on who draws | Step 1 |
| 3 | The dragon, and the large icons | Step 1 |
| 4 | The nine pictures, and a sheet of cards with text, tinted and in their own colors | The image service, as for the scenes |
| 5 | The pictures go in, the stand-ins go out | The owner likes the sheet |
| 6 | The mount line: `me.AddTooltipLines("unit", fn)`, out of combat, a row "Mount" and a sentence with its source | A yes from probe 2 |

For step 6, `fn(lines, data)` reads the buffs of `data.unit` and stops at the first mount. In a fight it returns at once. A secret `spellId` is passed over. Buffs are only read for players.

## Specs

`tooltips_spec.lua`:

- Off: no painter, no hook, no texture. On and off again: the same, and `Begin` is DaylightUI's own.
- Each class the game has gets its file, and the file is there.
- A player, then an item, on the same card: no picture. The same for a player and then a frame-only card, which is only `Begin` without a paint.
- No `info`, as at the start of a painter: nothing, and no error.
- A secret class, no class, an unknown class, a secret rank: nothing, and no error.
- A secret width: 150 high.
- Elite, boss, rare and rare elite get the dragon in their color; a normal creature gets nothing.
- Simple, and nil: nothing runs. `TooltipStyleChanged` to Rich starts it, back to Simple stops it.
- No `RichPanel`, or a refused hook: nothing runs, and the page is told.
- An error in the paint: one report, all hidden, painter and hook gone.
- A paint in combat works.

`tooltip_page_spec.lua`:

- Each row of "What the page says" gives its words.
- "Use Rich" writes once, from the click. A refusal is said.
- The example changes with the class tile and the color. It writes no setting, and survives a missing `RichPanel`.
- Undo and "Reset page".

`tooltip-art.test.ts`: the hashes, the budget and the shape of the mask. With step 4 also 512 x 256, a dark left third, and the contrast.

## Test steps for the game

They get their numbers when they go into the test run.

| Do | You should see |
| --- | --- |
| Quit and start the game. Open Lustre, Tooltips | Everything is off. The example shows a card without a picture |
| Turn it on and click the nine classes | Each has its own picture, and all text is easy to read |
| Point at yourself, a friend and a stranger | The picture of the class, in its color, behind the text |
| Point at a player, then at once at an item in your bag, then at a mailbox | No picture is left on the item or the mailbox |
| Keep the mouse on a player for ten seconds | The picture stays and does not flicker |
| Set Strength to 30 and point at a player who stands on snow | You can still read every line |
| Try all three colors | The picture changes with the next tooltip |
| In DaylightUI turn off every piece of the player card but the name | The card is low. The picture ends softly, and the cut corner is clean |
| Point at an elite, a rare and a normal creature | A dragon in gold, in silver, and none |
| Fight an easy hostile mob. Point at it, at yourself and at a spell | No error. The cards look as before the fight |
| Turn on Large icon. Point at an item, hold Shift to compare, point at a spell | A large faint icon on each card |
| Borders page: give the frames a thick border, then point at a player | The picture ends at the border and does not cover it |
| Set DaylightUI's style to Simple, then press Use Rich on our page | The page says why nothing shows. The button brings the look back |
| In a dungeon, point at your group and at strangers | Pictures as outside, or none. No error |
| Turn on Fade out world tooltips in DaylightUI, and look away from a player | The picture fades with the card |
| Turn our look off | DaylightUI's own card at once |
