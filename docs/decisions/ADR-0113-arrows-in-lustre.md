# ADR-0113: Our own arrows in Lustre

- **Status:** Accepted; the pictures are amended by [ADR-0170](ADR-0170-gems-set-into-the-tilted-arrow.md)
- **Date:** 2026-12-28
- **Decided by:** Owner (Dream Arrows Classic comes into Lustre and also changes the navigation arrows; the art is the owner's own, so all three sets ship); agent (everything else here; reversible)
- **Related:** ADR-0024, ADR-0103, ADR-0109, ADR-0111, [research 31](../research/31-navigation-arrows.md)

## Context

The owner's Dream Arrows Classic changes the player's own arrow on the minimap and the world map. The owner asked for it in Lustre, "but add to it a bit": it should also change the arrows that show the way, those of DaylightUI, Polestar and RestedXP. Research 31 has the facts. Nothing in it was tested in the game.

This record covers the art, the drawing, the page, the player's own arrow, and the three arrows that show the way.

## Decision

- **The art is the owner's.** The owner confirmed on 2026-12-28 that all of it is their own work, so Modern, Gilded and Flat ship: seven shapes each. The sources and the script that makes the pictures are in `tools/lustre-arrows/`. The pictures are pinned by hash. `tools/lustre-arrows/` is Lustre's alone, so it joins the folders ADR-0111 puts under All Rights Reserved. The pictures are the same, pixel for pixel, as in Display Vault; 17 copies of outlines are left out, so 44 files remain.
- **An arrow is three gray pictures**, outline, metal and gem, turned together (`ArrowArt.lua`). Metal and gem each take one color: 8 metals and 14 gems of the V2 Rare Earth pack, the accent, or a V2 color in five shades. No gradients, because a gradient does not turn with the picture.
- **Arrows are a list** (`Arrows.lua`). A file that knows one arrow declares it with a name, whether it is there now and why not, and what to do for on, off and a new look. The switches and the page follow from the list.
- **Every arrow has its own switch, all off at the start.** While one is off, nothing of it runs. After its first error an arrow goes back to how it was, and the others go on.
- **All arrows share one look.** Each can have its own instead, which starts as a copy of the shared one. Once it differs from the shared one, it is kept while it is off.
- **The minimap:** our arrow lies over the game's, which stays underneath. This client has no documented call to change or hide it.
- **The world map:** the game's arrow gets a clear picture by the game's own `SetPinTexture`. Where the game does not tell AddOns the player's position or direction, on a map that shows no icons (`C_Map.GetMapDisplayInfo`), and when the switch goes off, it gets its own name back, `UI-WorldMapArrow`. This should make a reload unnecessary. It is not tested, so the page names `/reload` as the way out after switching off.
- **The arrows that show the way** (`NavArrows.lua`) keep doing the work. Ours is a child of their frame, takes its direction from them, and only the alpha of their picture changes. So their fades, sizes, places and hiding stay as they are. When they give no direction, their own picture shows. The two are never both hidden by us.
  - **DaylightUI:** through its own `me.Hook` on two functions of the Quests module. Its plugin guide forbids `hooksecurefunc` on its frames.
  - **Polestar:** ours shows only in its mode `travel`. Every other sign stays Polestar's: the ring of an arrival, flights, boats, the hourglass, and its own arrow while it looks for a path. The dial is hidden by alpha. A very small scale would make Polestar warn the player that another AddOn hides its arrow.
  - **RestedXP:** ours follows its picture and hides with it. Shortest Path Forever and Daylight SPF hide that picture and remember whether it was shown, so we never call `Show` or `Hide` on it. We stand aside for EUI-RestedXP and FUI-RestedXP, which restyle the same arrow.
- **An AddOn that loads later** is noticed by one frame that listens to `ADDON_LOADED` and `PLAYER_ENTERING_WORLD`, only while a switched on arrow waits for it.
- **When an internal is not as we know it, we stand aside** and the page says so. Nothing is guessed.
- **The code is written new.** The README of Dream Arrows says its first version came from pajlada's pajminimaparrow (MIT). None of that AddOn's code is in Lustre: `MapArrows.lua` was written for this change, with the owner's later Display Vault module as the only model. So no notice is needed.
- **The budget for Lustre's textures is 6.85 MiB**, up from 6.7 (ADR-0110). The arrows take 0.17, and 6.80 is used. (5.98 since [ADR-0116](ADR-0116-3d-looks-as-light-over-the-bars.md).)

## Internals we use

Read on 2026-12-28 in the installed AddOns. After an update of one, check its rows again.

| What | Where | What we do with it |
| --- | --- | --- |
| The Quests module gives its table to others | DaylightUI 3.4, `DaylightUI_Quests/Module.lua:9`, `DaylightUI/Core.lua:1025` | `GetModule("Quests").ns.Arrow` |
| It calls `Arrow.Refresh` and `Arrow.OnStyleChanged` through that table | `DaylightUI_Quests/Module.lua:55` and `:94`, `Arrow.lua:455` and `:475` | Hooked. `OnStyleChanged` is also called once when ours goes, so that DaylightUI paints its own again |
| The frame `DaylightUIQuestArrow` with `arrow` and `glow`, made at the first use | `DaylightUI_Quests/Arrow.lua:260`, `:265`, `:269` | Ours is on `arrow`; both get alpha 0 |
| Painting sets the color and its alpha again | `DaylightUI_Quests/Arrow.lua:310` to `:315` | The alpha is looked at in every frame |
| Its direction is only in the picture | `DaylightUI_Quests/Arrow.lua:394` | `arrow:GetRotation()` |
| Its switch, off by default | `DaylightUI_Quests/Defaults.lua:72`, `Options.lua:180` | The page says where it is |
| `me.Hook` works on DaylightUI's own tables; its frames are not for `hooksecurefunc` | `DaylightUI/API.lua:4272` and `:4325`, `API.md:48` and `:689` | An answer of false counts as an error |
| The global `Polestar`, and in it `Nav.arrow` | Polestar 0.5.1, `Core/Init.lua:11`, `Nav/Nav.lua:25`, `Nav/Arrow.lua:907` | The way to all below |
| `GetMode`, `GetAngle`, `IsBusy` | `Nav/Arrow.lua:2239`, `:2252`, `:2233` | Asked in every frame |
| `frame` and `dial`; `SetBusy` sets the alpha of the dial to 0 or 1 | `Nav/Arrow.lua:800`, `:2216` to `:2226` | Ours is on `dial`; its alpha is 0 in `travel` |
| The warning at a scale under 0.2 | `Core/Init.lua:1470`, `:1474` | The reason for alpha |
| `RXPG_ARROW` with `texture` | RestedXP 4.11.48, `map.lua:41`, `:75`; its size: `SettingsPanel.lua:3204` | Direction, alpha, whether it is shown, height |
| Others hide that picture and set it back with `SetShown` | Shortest Path Forever 1.61.1, `Core/RestedXP.lua:39`; Daylight SPF 1.1.0, `RestedXP.lua:340` | Followed, never changed |

The installed DaylightPolestar 1.1.13 does not touch Polestar's arrow: neither `Nav.arrow` nor `PolestarNavArrow` is in its code. It changes the guide window. So there is nothing to agree on.

## Consequences

- Display Vault showed a ready-made arrow on the world map in places where the game hides the position. Lustre shows the game's own arrow there. That needs 21 pictures less.
- A larger minimap arrow covers more of the game's own. A small one may not cover it at all.
- `SetPinTexture`, the pin's name and `UI-WorldMapArrow` are Blizzard's internals. A patch can change them. Then the world map keeps the game's arrow and the page says so.
- The navigation arrows depend on internals of three AddOns. An update can switch ours off; theirs then shows as before.
- Polestar's arrow changes color as you get close. Ours has the colors the player picked, so that hint is gone while ours shows, and Polestar's own arrow colors and styles do nothing on the way. The page says that ours does not change color. The distance stays.
- When Polestar changes from one sign to another, the wrong one can show for one frame.
- RestedXP's arrow is checked against its installed code, not in the game. The page says that it is not tested.
- The arrow colors are V2 data and keep that pack's license (`Data/NOTICE.md`).
- Research 31 found that one picture in pajminimaparrow comes from OpenGameArt. It was not compared with our art. We rely on the owner's word that the art is theirs.

## Alternatives considered

- **A plugin of its own:** the owner wants it in Lustre, whose colors and page parts it uses.
- **One finished picture for each metal and gem:** 3 x 7 x 10 x 14 pictures, and no V2 colors.
- **Polestar's own skins (its dart API) as a second way:** one more way to keep working for a case that has not happened. Standing aside is simpler and safe. It can be added if an update closes the way we use.
- **`hooksecurefunc` on RestedXP's `UpdateSubTheme`:** not needed. We do not use its picture, only its direction, and a hook cannot be taken away again.
- **A reload after each switch-off, as Display Vault asks for:** kept only as the way out.
- **Tungsten as an eleventh metal:** as dark as the outline, so the arrow's shape would be lost.
