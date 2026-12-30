# Lustre's tooltips

A rich look with a picture for each class, painted on DaylightUI's tooltip card. Decision: [ADR-0153](../decisions/ADR-0153-our-look-on-daylightuis-tooltips.md). Facts: [note 40](../research/40-media-packs-and-tooltips.md). Not built.

## Layout

```text
+--------------------------------------------------+
| face   Name of the player               60       |
| 38px   class and tree   race        . : picture  |
|        <Guild> rank              . : : of the    |
| Zone                           . : : : class     |
| Item level                                  54   |
| Targeting                                 Name   |
| ===== health =================================== |
| ===== power ====================================\
+-------------------------------------------------+
```

- The text, its order and the bars are DaylightUI's. The player sets them on its Tooltips page.
- The picture has the card's width and half that height, from the top. A low card cuts it at the bottom.
- It starts at a third of the width and reaches full strength at the right edge.
- One mask of our own gives it soft edges on the left and the bottom, so it never reaches the cut corner.
- It lies behind the text and the colored wash, on the panel itself. `API.Attach` lies above the card and cannot be used for it.

## What shows for what

| Tooltip | Lustre adds | At the start |
| --- | --- | --- |
| A player | The picture of the class; the wash in the class's color | On, with the page |
| A creature | Nothing | |
| An elite, rare or boss | Lustre's dragon, in the color of the rank, at the right | On, with the page |
| An item | Its icon, large and faint, in the color of its quality | Off |
| A spell | Its icon, large and faint | Off |
| Anything else | Nothing | |

A last step adds a line to players, out of combat: the mount they ride and where it comes from, as in the owner's picture. It ships only if a probe shows that the game knows its mounts there.

## The nine pictures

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

- **Kind of art:** realistic still lifes, AI-made from our own text, like the Info Bar's looks. No faces, no faction signs, no signs of the game, no writing. The texts, originals and script go in `tools/tooltip-art/`.
- **Size:** 512 x 256, BLP with DXT1, no smaller copies: 66,708 bytes each, 0.57 MiB for nine. The mask is one PNG of 256 x 128.
- **Shape:** the subject lies in the right half. The left third is almost black.
- **Darkness:** the build lowers the light until text in DaylightUI's tan keeps 4.5 to 1 on the brightest spot, at strength 60 over the card's own background. It fails if a picture cannot reach that.

## Settings

Page "Tooltips", after Borders. All under `tooltips` in Lustre's settings.

| Key | What | Choices | Start |
| --- | --- | --- | --- |
| `on` | The look | On, off | Off |
| `picture` | Class pictures on players | On, off | On |
| `color` | Color of the picture | Class color, accent, its own | Class color |
| `strength` | How strong it is | 10 to 60 percent | 35 |
| `dragon` | A dragon on elites, rares and bosses | On, off | On |
| `icon` | Large icon on items and spells | On, off | Off |

Also on the page:

- A live example: a card for each class, one at a time, drawn by us in the page.
- A line "The border comes from the Borders page", with a button there.
- "Reset page" through `ns.ResetTooltips`.

## Who draws the tooltips

`API.TooltipStyle()` is asked when the page opens and at `TooltipStyleChanged`.

| Answer | What we do | What the page says |
| --- | --- | --- |
| `"rich"` | Paint | Nothing |
| `"simple"` | Nothing | "Your tooltips have the style Simple. This look needs Rich." Button: Use Rich |
| nil, Aurora draws them | Nothing | "Aurora draws your tooltips. To use Lustre's, switch off Enable Aurora Tooltip on Aurora's Tooltip page and reload." |
| nil, PrettyTooltip draws them | Nothing | The same, with its name: "switch it off in the AddOns list" |
| nil otherwise | Nothing | "DaylightUI's tooltips are switched off." |

- Who draws them, when the answer is nil: `PrettyTooltip` if `C_AddOns.IsAddOnLoaded` says it is loaded; else `DaylightAurora`, if it is loaded and `DaylightUI_Tooltip` is not.
- "Use Rich" calls `me.SetSetting("Tooltip", "style", "rich")`, from the click only. If it is refused, the page says so.
- Another plugin that paints the Rich card keeps what it has claimed. We claim nothing: the picture is an extra layer, and the wash (`parts.banner`) is only recolored, again after each layout. If a probe shows that DaylightUI paints over it in between, the wash stays its own. If a second plugin adds a picture too, both show, and the player switches one off.

## In a fight

| Case | What happens |
| --- | --- |
| The class is secret | `issecretvalue` is asked first. No picture, and the wash stays DaylightUI's |
| `UnitClassBase` returns nothing | The same |
| The rank is secret | No dragon |
| The card is only a frame | DaylightUI does not call us. After each fill we read `parts.panel.chrome`. True, or not there any more: the picture is hidden |
| The small bar in place of the card | Nothing of ours is on it |
| A size is secret | The picture is held by anchors and never measured; its height is a share of DaylightUI's known card width |

A tooltip is not a protected frame, so painting it in combat is allowed. Nothing here asks the server or runs each frame.

## Calls

| For | Call |
| --- | --- |
| Painting | `me.Paint("tooltip", fn)`, undone with `API.Off(handle)` |
| Style | `API.TooltipStyle()`, event `TooltipStyleChanged` |
| Class | `UnitIsPlayer(unit)`, then `UnitClassBase(unit)`, both through `issecretvalue` |
| Color | `C_ClassColor.GetClassColor(class)` |
| Rank | `UnitClassification(unit)` |
| Icons | `C_Item.GetItemIconByID(info.link)`, `C_Spell.GetSpellTexture(info.spellID)`, each after `issecretvalue` |
| Drawing | `panel:CreateTexture`, `panel:CreateMaskTexture`, `AddMaskTexture`, `SetDesaturated`, `SetVertexColor`, `SetAlpha` |
| After each fill | `TooltipDataProcessor.AddTooltipPostCall` (Blizzard's code, not in the docs), type-checked |
| The mount line | `C_UnitAuras.GetAuraDataByIndex`, `C_MountJournal.GetMountFromSpell`, `GetMountInfoExtraByID` |

`AddTooltipPostCall` cannot be taken back. So it is added once, the first time the look is switched on, and returns at once while the look is off. After a reload with the look off it is not added.

All code runs through `ns.Guard("tooltipsError", stop)`: the first error is reported, and `stop` hides our layers and gives the painter back.

## Order

| Step | What | Files |
| --- | --- | --- |
| 1 | Probe: kinds, `panel.chrome`, what is secret in a dungeon, the layers of the panel | A test build only |
| 2 | The painter with one plain test picture | `addons/Lustre/Tooltips.lua`, `Lustre.toc`, `Core/Plugin.lua`, `tests/Lustre/tooltips_spec.lua`, the tooltip parts in `tests/stubs/wow.lua` |
| 3 | The nine pictures, shown to the owner as a sheet on cards with text first | `tools/tooltip-art/`, `scripts/tooltip-art.ts` and its test, `Textures/tooltip/`, a budget in `scripts/textures.ts`, `scripts/addons.ts` (extra paths) |
| 4 | The page with its example and the lines on who draws | `addons/Lustre/TooltipPage.lua`, `Core/Plugin.lua`, `tests/Lustre/tooltip_page_spec.lua` |
| 5 | Dragon and large icons | `Tooltips.lua` |
| 6 | The mount line, if the probe allows it | `Tooltips.lua` |

The specs check: off means off; an item after a player has no picture; a secret class gives none and no error; Simple, Aurora and none give no painter; every class has a file.
