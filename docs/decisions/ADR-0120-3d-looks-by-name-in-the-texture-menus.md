# ADR-0120: 3D looks by name in the texture menus

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (the texture menus must show the versions with the 3D look, not only the flat ones); agent (how the names get there, the light in the menu, which places have it, the switch to hide them; reversible)
- **Related:** ADR-0107, ADR-0110, ADR-0117; replaces "The names are gone" in ADR-0116

## Context

ADR-0116 turned the 3D looks into light laid over any bar and took names such as "Lustre Fire (Tube)" out of the bar texture menus. The owner missed them: some of DaylightUI's menus list only our flat textures. The 177 baked pictures must not come back.

LibSharedMedia maps one name to one file. If we registered "Lustre Fire (Tube)" there with the flat file, every other AddOn would list it and draw it flat. The library also cannot take a name back.

## Decision

- **Every flat texture of ours is followed by its six versions** in each menu of DaylightUI for the fill of a bar: Tube, Glass, Bevel, Ingot, Satin and Velvet. That is 37 flat textures and 222 versions.
- **A version is a name, not a picture.** Picking one saves `lsm:Lustre Fire (Tube)` in DaylightUI's setting. The bar gets the flat file, and `Finishes.lua` lays the light of ADR-0116 over it. The six light pictures stay the only ones.
- **LibSharedMedia never hears of these names.** We add them to a menu as it opens, and look up the flat file when DaylightUI asks for one. Both are wraps of DaylightUI's own functions.
- **The name goes before the look on our Textures page.** A flat name follows the page, as before. Which name a bar has is DaylightUI's answer (`Style.BarKey`): its own pick, then that of its parent, then the one for all bars.
- **The open menu shows the light**, over the strip DaylightUI draws in each row, at the picked strength. The closed box has no strip in DaylightUI, only the name, so there is nothing to light.
- **Three more places take a look, only by name:** the bars in DaylightUI's windows (Window bar texture), the shields of the unit frames (Shield texture, Overshield texture) and the execute range of the nameplates (Execute range bar texture, while Execute range texture is Bar texture). The looks picked on our page still leave them alone. A light on a shield is no stronger than the shield itself, which is see-through.
- **The execute range has lights of its own.** Its bands are drawn over the health bar and over the light there. Each gets a light with its shape, no stronger than the band. Whether the enemy is in range is secret, so we never ask: DaylightUI gives that answer as an alpha to everything in `exec.lights`, and our light is in that list. With the style Whole bar, the light of the health bar covers the range already; ours is laid only when the health bar has none.
- **The menus for the empty part of a bar get no versions.** The light lies on the filled part. The page says so.
- **All flat textures get versions, also the six with light of their own** (ADR-0116). A gap in the list would look like a fault, and the page already says that they look best without a look.
- **"3D versions in the texture menus"** on the Textures page: All (the start) or Only the flat ones. A version that is picked keeps working while it is hidden.
- **Old picks work again.** A saved "(Tube)" from before ADR-0116 is lit once more, so the line on the page that called it gone is removed. A name with a look we no longer have shows the flat texture.
- **Off means off.** The menu wrap is there only while the versions are offered. The file wrap is put in as Lustre loads, because DaylightUI makes its bars before it says "Login" and no pick for a single frame can be read earlier. At login it goes again if no pick needs it. The hooks for windows and shields exist only while such a pick does.

### DaylightUI internals used

Read in DaylightUI 3.4 on 2026-12-28. Each is type-checked. Without `Media.Fetch` or `Style.BarKey` no version is offered and none is resolved. The first error stops only its own part, takes its lights away (those on the rows of the menus too), reaches the error handler, and is named on the page: `ns.mediaError` (files), `ns.menuError` (menus), `ns.finishError` (light).

| Internal | Where | For |
| --- | --- | --- |
| `Media.Fetch` (wrapped) | `Media.lua` 64 | The flat file for a name with a look |
| `Media.SLOTS` (read) | `Media.lua` 96 | Which settings hold a texture |
| `Style.BarKey` (called) | `Style.lua` 3962 | The pick a bar follows |
| `Style.BAR.back` (read) | `Style.lua` | Telling a menu for the empty part of a bar: it answers an unknown texture with this file |
| `Widgets.OpenMenu` (wrapped) | `Options/Widgets.lua` 4523 | Adding the versions as a menu opens |
| `opts.over`, `row.swatch` of a menu | `Options/Widgets.lua` 4366 | Laying the light over the strip of a row |
| `item.key` of the row a menu belongs to (read) | `Options/Widgets.lua` | Knowing the two shield menus and the one of the execute range |
| `Widgets.PaintBarTexture` (hooked), `bar.grain` | `Options/Widgets.lua` 3080 | The bars in windows and the round masks of their fill |
| `UF.StylePrediction` of the unit frames (hooked) | `UnitFrames.lua` 4130 | The shields: `absorbs`, its `wedge`, `healAbsorbs`, `overshield` |
| `Plate.LayoutExecute` of the nameplates (hooked), `Plate.UpdateExecute` (called), `plate.exec`: `band`, `lit`, `hot`, `fill`, `hotTex`, `lights` (one of ours added) | `Plate.lua` 1220 to 1590 | The execute range |
| `NotifyStyleChanged` (called when it is there) | `Core.lua` | One repaint when a hook or the file wrap comes in late |

## Consequences

- A fill menu has about 260 names of ours. It shows 12 rows and scrolls with the wheel, its scroll bar and a controller, and it opens at the current choice. DaylightUI's menus have no search. "Only the flat ones" brings the short list back.
- These bars stay flat, whatever the name says: the game's own bars and those of other AddOns that have no slot in DaylightUI, the shield and aura bars DaylightUI's Cooldown Manager draws for itself, and the bars on Rich tooltip cards.
- Without Lustre, DaylightUI does not know such a name and shows its own texture, as for any shared texture that is missing.
- An update of DaylightUI can break this. Then the bars are flat or have DaylightUI's texture, and the menus are DaylightUI's own.
- Nothing here has been seen in the game yet.

## Alternatives considered

- **Register the names in LibSharedMedia:** a flat picture under a 3D name in every other AddOn, for good.
- **Wrap `Media.List`:** menus for the fill and for the empty part ask it in the same way, so both would get the versions, and the light in the menu would need the menu wrap anyway.
- **Bake the pictures again:** 177 files that ADR-0116 removed for good reason.
- **Only a hint in the menus to our page:** the owner wants to pick them where the textures are.
- **A second menu for the look beside each texture menu:** DaylightUI has no place for a row of ours on its own pages next to each of them.
