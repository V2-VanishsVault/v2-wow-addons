# Lustre's tooltips

Portraits, bars, corners, colors and a picture for each class, on DaylightUI's tooltip card. It is in the first release ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)). Decision: [ADR-0153](../decisions/ADR-0153-our-look-on-daylightuis-tooltips.md). Facts: [note 40](../research/40-media-packs-and-tooltips.md).

**State on 2027-01-01:** the look and its page are built, with the class circles as stand-ins for the nine pictures. Not seen in the game. Open: the nine pictures (steps 4 and 5) and the mount line (step 6).

Checked on 2026-12-31 against the installed DaylightUI 3.5.3 (API 1.33) and the API docs of build 1.60.1.71427. "Proven" means read in that source. Nothing here was seen in the game.

## What the player sees

```text
                                            dragon
.-------------------------------------------.  ~~
| portrait  Name of the player          60  |
| 1 to 2x   class and tree   race   . : picture
|                                 . : : behind
| Guild                           . : : the text
| Zone                              . :   Name
| Item level                               54
| ===== health, like the Player frame =====
| ===== power  ============================
'-------------------------------------------'
```

- The text, its order, the fonts, the place and the scale are DaylightUI's. The player sets them on its Tooltips page.
- **Behind the text:** a square picture at the right, at most half as high as the card is wide, 150 units times its size. Its left and bottom edges are soft.
- **No colored line along the top** and round corners, while the look is on. Both can be put back.
- **The corner picture** is the portrait, flat or in 3D, 1 to 2 times the size.
- **The dragon** sits on the top right corner. Its body comes down the right edge, and its tail hangs outside the card, so it covers no words.
- **Health and power** have the texture, colors and empty part of the Player frame for you and friendly players, and of the Target frame for everyone else. A creature gets no new power bar.

| Tooltip | Behind the text | At the corners |
| --- | --- | --- |
| A player | The class, or the portrait | The portrait, a 3D portrait, or DaylightUI's class icon |
| An elite, rare or boss | Its portrait | Its portrait or a 3D portrait; the dragon in the color of the rank |
| Any other creature | Nothing, or its portrait | Its portrait or a 3D portrait |
| An item or a spell | Its own icon, off at the start | As DaylightUI has it |
| An object in the world | Its icon, off at the start | An icon like an item's: herbalism, mining, fishing or lockpicking by what it needs, else a gear |
| Any of these that counts for a quest of yours | A gold !, unless a portrait is there | An object's icon has a golden edge |
| Anything else | Nothing | As DaylightUI has it |

## Settings

Page "Tooltips" (`Lustre.tooltips`), after Borders. All keys are under `tooltips`. All but `on` are rows of DaylightUI's, each with its reset arrow.

| Key | Words on the page | Choices | Start |
| --- | --- | --- | --- |
| `on` | Lustre's look on tooltips | On, off | Off |
| `opacity` | Strength | 0 to 100% | 50% |
| `pictureSize` | Size of the picture | 0.6 to 1.4 | 1 |
| `picture` | Picture behind players | On, off | On |
| `playerPicture` | Which picture | `class`, `face` | `class` |
| `color` | Color of the class picture | `class`, `accent`, `own` | `class` |
| `creaturePicture` | Portrait behind creatures | `ranks` elites, rares and bosses; `all`; `none` | `ranks` |
| `icon` | Large icon on items, spells and objects | On, off | Off |
| `quest` | Gold ! behind quests | On, off | On |
| `playerCorner` | Corner picture of players | `icon`, `face`, `model` (3D) | `face` |
| `creatureCorner` | Corner picture of creatures | `face`, `model` | `face` |
| `objects` | Icon on objects | On, off | On |
| `cornerSize` | Size of the corner picture | 1 to 2 | 1.2 |
| `dragon`, `dragonSize` | Dragon on elites, rares and bosses; its size | On, off; 0.6 to 1.5 | On, 1 |
| `bars`, `barSize` | Health and power like your unit frames; their height | On, off; 1 to 3 | On, 1.5 |
| `corners` | Rounded corners | 0 to 24 px. 0: DaylightUI's cut corner | 12 |
| `topLine` | Colored line along the top | On, off | Off |
| `nameColor`, `labelColor`, `valueColor`, `smallColor` | Color of the name, labels, values, small text | `daylight` As it was, `accent`, `own`; for the name also `class` | `daylight` |
| `nameTint` and so on | Your color for the name and so on | A color, shown with `own` | White |
| `nameCaps` | Name in capitals | On, off | Off |

- **Strength** is the owner's wish: 20 percent was far too little. The old key `strength` (10 to 30) is not read and not carried over.
- **Undo** is DaylightUI's button and Ctrl+Z. The page has no row "Undo the last change": that row does not know of DaylightUI's rows, and after a slider it would have switched the whole look off.
- **Two settings of DaylightUI's are held, not saved:** its line along the top and its cut corner. When the player changes DaylightUI's own row, that one decides until the next reload. Our page says so, with a button to take it back.
- **Fonts and sizes of text** stay DaylightUI's. A button opens its page.
- A change shows on the next tooltip.

### The example

A real card of DaylightUI's. Twelve tiles pick what it is about: a player, an enemy player, a creature, an elite, a rare, a boss, an item, a spell, a buff, a macro, an object or a quest. Nine more pick the class. A change moves the example to a kind it is seen on. A click on a part of the card leads to its rows. The picks are kept until a reload and never saved. DaylightUI draws the card with its own code, as [ADR-0169](../decisions/ADR-0169-the-cast-bar-example-is-daylightuis-preview.md) asks for the cast bar, and our pieces draw on it as in the game.

- **Calls:** `RichPanel.For(holder)`, `Begin`, `Header`, `Gap`, `Row`, `Bar`, `Finish`. DaylightUI's own sample does the same on a plain frame (`Rich/Sample.lua`, `buildRich`; `Rich/Design.lua`, `Design.SAMPLES.player`).
- **Only the page draws it.** DaylightUI counts the example among its cards, and runs our painter on it without a unit when a painter starts or stops. So the painter leaves cards of the page alone, and the page draws again after each start and stop.
- **While the look cannot run,** for example in the style Simple, the page still shows all of it. Sizes and capitals then go in through `Tooltips.Words`.
- **A made-up creature has no 3D portrait:** there is no unit to load. Its icon says "3D in game", and the line under the example says why ([ADR-0218](../decisions/ADR-0218-icons-on-objects-and-a-mark-for-quests.md)).
- **If a call is missing, one breaks, or DaylightUI's tooltips are off:** no example, and the line "Point at a player to see it."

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

The page also has a line for a DaylightUI without the parts we need, for an error of ours (with the name of the piece that stopped), for a change that waits for the end of a fight, for DaylightUI's Portraits or unit frames that are off, and for a setting that DaylightUI's own row or another plugin decides.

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

### The pieces

Each thing of ours on a card is a **piece**, added with `ns.Tooltips.Add`. The top of `Tooltips.lua` explains it. An error stops that piece alone, and the others go on.

| File | Its piece |
| --- | --- |
| `Tooltips.lua` | The picture behind the text. Also what all share: the painter, who a card is about, late portraits |
| `Card.lua` | The line along the top, the corners, the colors of the words, capitals |
| `Bars.lua` | Health and power like the unit frames |
| `Portraits.lua` | The corner picture, flat and in 3D, its size, and the dragon |

### The painter

1. `me.Paint("tooltip", paint)`, without claims. Any other plugin keeps what it claimed.
2. `me.Hook(ns.Internal("Tooltip", "RichPanel"), "Begin", begin)`. It runs after `Begin` and takes off what is ours on that card. `paint` draws again if the new card gets something.
3. The paints that come while the painter starts are skipped: their `info` is that of an older tooltip, or nil. A card whose unit has left since keeps what it shows.
4. Both start at login if `on` is set and the style is Rich. Both stop with `API.Off(handle)` and `me.Unhook(handle)`, and everything of ours hides.
5. If `RichPanel` or `Begin` is missing, or `me.Hook` answers false, nothing starts and the page says that it does not work with this version of DaylightUI. Without the hook an old picture could stay on a card that is only a frame.

**The hook replaces the first draft's way.** That was `TooltipDataProcessor.AddTooltipPostCall` and the field `panel.chrome`. It would have failed: DaylightUI only marks the card in that call (`Rich.Filled`, line 48) and builds it later, at Show or at the next update.

### Who a card is about

- `read` makes one table for each paint, `who`: player or creature, yourself, friend, class, rank, and whose unit frame the bars follow. Every answer of the game goes through `issecretvalue` first. Secret or nil means: draw nothing that depends on it.
- **Rank:** boss if `UnitClassification` says `worldboss` or `UnitIsBossMob` is true, then rare and rare elite, then elite.
- **The icon of a spell** is the one DaylightUI put on the card. `info.spellID` is no help: for a macro it is the number of the macro.
- **Colors:** the class with `API.ClassColor(class)`; the accent with `Tints.Accent()`, one color from its middle, because a texture with a gradient turns gray when its alpha is set ([ADR-0167](../decisions/ADR-0167-photoreal-scenes-and-the-gradient-rule.md)).

### Portraits

- **Flat:** `SetPortraitTexture`. The game may not have it yet, so it is asked for again after 0.1, 0.3, 1 and 2.5 seconds, and whenever DaylightUI draws its own again. The GUID says whether it is still the same unit.
- **3D:** one `PlayerModel` for the game's main tooltip and one for our page. Other tooltips have the flat portrait. The flat one is always there first. Nothing is loaded for a unit whose identity is secret, or until the pointer has stayed 0.1 seconds. The model is cleared before each load, so that the game tells us when it is there, also for the same unit.
- Where DaylightUI shows no picture (its row Portraits is off, and for enemies in a fight), neither do we.

### Bars

- Each is a bar of ours made with DaylightUI's `Style.Bar`, in the slot of the Player or Target frame, over DaylightUI's own, which is clear meanwhile. So textures and our 3D looks follow.
- DaylightUI's painters for the unit frames color it, with a small table in place of a frame. A mirrored gradient of the Target frame is painted by us, with the key of the unit on the card: DaylightUI would take the color of your current target.
- Values are secret in a fight. They go from bar to bar unread.

### Corners

- We give DaylightUI's shell another corner size and have it laid out again after each `Panel.Cut`, when the card has its new size. It limits the curve to about 3.4 times the thickness of the border.
- The pieces over the corners are raised after each `Panel.Level`.

### The layer behind the text

- **One texture** on `parts.panel`, layer `BACKGROUND`, sublevel 0: over the card's background, under the wash and the words.
- **Inset** by the border's width, and 1 when that is missing.
- **Size:** a square at the right. The card's width can be secret when the tooltip hangs on something secret; then it is 150 units high, half of DaylightUI's 300. A picture without `square` in `PICTURES` fills the width, as the nine will.
- **Two masks from one file,** wrapped with `CLAMPTOBLACKADDITIVE`. The first covers the picture, the second the whole card. So a tall card has no hard line below the picture, and a low card fades before its end. For a portrait the clear part of the first ends where the portrait begins.

## The art

### What exists already in Lustre

| Art | For classes? | Use here |
| --- | --- | --- |
| 12 class circles in `Textures/circles/`, white lines, main parts 512 x 512. All nine classes have one; mages have three, warlocks two | Yes | The stand-in until the nine pictures are there, and in the specs. They need no new file |
| 17 more circles in the pack Lustre Circles | Yes, by talent tree | None. The pack is optional |
| The images round portraits: drake, phoenix, serpent, thorned rose, crystal crown, 256 x 256 | No | The drake, in a version for the corner: `ornament-drake-corner` and its shine, from `scripts/ornament-textures.ts` |
| The photoreal scenes, bar textures and looks of the Info Bar | No | None |

The circles are not offered as a choice: [ADR-0153](../decisions/ADR-0153-our-look-on-daylightuis-tooltips.md) turned down drawn emblems. They are made to turn round a portrait, and lines behind text disturb more than a soft photo.

The stand-ins, `Textures/circles/<name>.png`: `warrior-swords`, `oathbound-knot`, `wildhunt-bows`, `rogue-daggers`, `vesper-wings`, `stormcall-bolts`, `astral-star`, `warlock-hex-star`, `wildgrove-antler`.

### What is new

| File | Count | Size | Bytes |
| --- | --- | --- | --- |
| `Textures/tooltip/<class>.blp`, DXT1 | 9 | 512 x 256 | 66,708 each, 600,372 together (0.57 MiB) |
| `Textures/tooltip/edge.png`, the mask | 1 | 256 x 128 | A few KB |

The budget is 0.6 MiB. The pictures hardly shrink in the zip. A picture takes 64 KiB of graphics memory once it was shown, all nine 0.56 MiB. The corner dragon is two files of its own.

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
- **Light:** the build limits the brightest spot, at about 150 of 255. The test puts each picture on DaylightUI's background at 95 percent over white snow, with the wash, at strength 30. The player can go to 100 now, so step 4 has to look at higher strengths too. Ordinary text in DaylightUI's tan must keep 4.5 to 1. Names in class or warning colors can be lower: some have less than that on the plain card too.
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
| A 3D portrait of somebody the game keeps secret, or who is far away | The game refuses the model. The flat portrait or the class icon stays |
| Corners rounder than the border allows | DaylightUI's border limits the curve |

Left out by choice: a picture for each talent tree (27 pictures, 1.7 MiB, and the tree of others is only known after an inspect), pictures for creature types, and moving pictures.

## Risks

| Risk | Answer |
| --- | --- |
| **Taint:** our code runs in a tooltip's Show | It runs in DaylightUI's, which hooks after the game. We write nothing on the game's frames and keep layers in a table with weak keys |
| **DaylightUI changes `Panel.Begin`** | The page says that it does not work, and the card is DaylightUI's own |
| **An error in our code** | Each piece has its own guard: reported once, that piece goes and the others stay. `tooltipsError` stands for all of it |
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
| `addons/Lustre/Tooltips/Card.lua`, `Bars.lua`, `Portraits.lua` | The other pieces | |
| `addons/Lustre/Tooltips/Page.lua` | The page and its example | |
| `addons/Lustre/Textures/tooltip/` | Nine pictures and the mask | |
| `addons/Lustre/Lustre.toc` | Five lines, after `CastBar\Page.lua` | Yes |
| `addons/Lustre/Core/Plugin.lua` | Defaults, and the page after Borders | Yes |
| `tests/Lustre/tooltips_spec.lua`, `tooltip_card_spec.lua`, `tooltip_bars_spec.lua`, `tooltip_portraits_spec.lua`, `tooltip_page_spec.lua` | Specs | |
| `tests/stubs/tooltipcard.lua` | A fake of DaylightUI's card | |
| `scripts/ornament-textures.ts`, `scripts/tooltip-card-sheet.ts` | The corner dragon, and a sheet of it on a card | Yes |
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

| File | What it holds to |
| --- | --- |
| `tooltips_spec.lua` | Off means nothing runs. Each class has its file. No old picture stays. Secret answers draw nothing. Late portraits, and a unit that has left. An error stops one piece |
| `tooltip_card_spec.lua` | The two holds and who overrules them, corners on small and large cards in turn, the colors, capitals |
| `tooltip_bars_spec.lua` | Whose look a bar has, yourself under the mouse, a target's mirrored gradient, secret values, and that DaylightUI's bar comes back |
| `tooltip_portraits_spec.lua` | When a 3D portrait is loaded, shown and left alone; the size; the dragon's place and color |
| `tooltip_page_spec.lua` | The lines and buttons, each row's key, the twelve kinds, Undo, "Reset page" |
| `tooltip-art.test.ts` | The hashes, the budget and the shape of the mask. With step 4 also 512 x 256, a dark left third, and the contrast |

## Test steps for the game

They are in the [in-game test run](../agents/in-game-test-run.md).
