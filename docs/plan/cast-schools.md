# Lustre: the cast bar by school

Owner, 2026-12-31, after seeing [Mage Castbar Recolor](https://www.curseforge.com/wow/addons/mage-castbar-recolor) (All Rights Reserved: the idea only, no code, art or text): the cast bar changes its look with the school of the spell, for every class that casts, with moving decorations. Then: they were too loud, and should go round the bar and look photoreal. Decision: [ADR-0182](../decisions/ADR-0182-the-cast-bar-by-school.md).

That AddOn is for mages only and replaces the cast bar. Ours dresses DaylightUI's own bar, for all classes.

## What the player sees

A part "Look by school" on the Cast Bar page, off at first. One switch turns on everything with our looks.

Below it is a tile for each school, those of your own class first. A click on one plays a cast of it in the page's example, and the rows below are then about that school: its decoration on or off, and its color. The last rows are for all: how strong the decorations are, and what stays as DaylightUI paints it.

| School | Color, light to dark | Decoration |
| --- | --- | --- |
| Fire | Yellow, orange, red | One or two thin strands of flame wind round the bar behind the end of the fill. Single tongues rise on both edges, bend back, break off and go out. Now and then a spark |
| Frost | White, ice blue, deep blue | Two small clusters of clear crystals at each upper corner and two icicles at each lower one, which grow a little. Rime creeps in from both ends and soon fades. Now and then light runs along a facet, and a few flakes fall |
| Arcane | Pink, violet, indigo | A few small Elven runes, far apart, go round the bar: along the top one way, over its front, back along the bottom, and up behind it. Each fades in and out at its own time |
| Shadow | Lilac, purple, near black | One soft wisp of smoke winds slowly round the bar |
| Holy | White, gold, amber | One fine thread of light winds round the bar, and a few motes rise |
| Nature | Yellow green, green, teal | One thin tendril winds on round the bar as the cast goes on, and small leaves unfold behind its tip |
| Nature, lightning spells | White, light blue, blue | One thin arc with its branches, lit less than half of the time, mostly across the front of the bar. The faint web within the fill lights up with it |
| Physical | Steel, gray | A glint runs along the top, slants over the filled part of the front and runs back along the bottom. A few warm sparks fly back from the end of the fill |
| No school (crafts, hearthstone, mounts) | As before | None |

Within the filled part each school has a faint pattern of its own, under the words, and never in the shape of its strand. The end of the fill is a fine bright line: DaylightUI has none of its own.

The decorations are quiet and photoreal ([ADR-0195](../decisions/ADR-0195-quiet-decorations-on-the-cast-bar.md)): cut from pictures and two short films in `tools/cast-bar-art/`, and tinted by the school's colors. Its budget, measured by `scripts/cast-art.test.ts` over whole casts in seven shapes of the bar. It also holds that a strand is clear of the bar where it goes behind it, and that it does not get too faint:

| What | At most |
| --- | --- |
| Reach past the bar | 0.3 of its height; sparks, motes and flakes 0.45 |
| Covered part of the top or the bottom edge, at one moment | A third |
| Covered part of the front, at one moment | A sixth |

Opening, mining and the like stay as DaylightUI paints them.

The game has these seven schools and no others. No class has a school of its own: warlocks cast Shadow (Shadow Bolt, Fear, the drains) and Fire (Immolate, Soul Fire, Searing Pain).

**Where the list comes from** (2026-12-31). No library for Forever gives schools. [LibSpellDB](https://www.curseforge.com/wow/addons/libspelldb) is for Classic Era and TBC. Lustre's own list was checked row by row against two sources: the schools in DaylightAurora (MIT), and the cast times and channels of [Talents Forever](https://talentsforever.com) (CC BY 4.0, which asks for a credit with a link). Both are in [THIRD-PARTY.md](../THIRD-PARTY.md). A library for everyone has [a plan of its own](spell-library.md).

## Who chooses what

- **The player:** the color or gradient of each school, as on our other pages, and for each school whether its decoration shows. Also how strong all decorations are.
- **We:** which decoration belongs to which school. Each is drawn for its own colors and its own movement, and a fire bar with icicles says the wrong thing.

Settings under `castSchool`: `on` (false), `amount` (1; the page offers 40% to 100%), and for each school `color` (`"school"` = ours, else a word as on the other pages) and `art` (true). Undo and Reset page need a word for "ours", so it is not nil. A color picked for Nature also counts for lightning.

Our own colors run on the bar from the darkest to the middle one. The lightest is for the decoration only: white words on near white cannot be read.

### Fel fire, for warlocks

The owner said yes on 2026-12-31. On a warlock the Fire row has one more switch, "Fel fire": their Fire spells burn green, bar and flames. Off at first, because the spell itself burns orange in the game. It is a second pair of colors for the same flames, no new art. A color the player picked for Fire wins over it. Other classes do not see the switch. Setting: `castSchool.fel` (false). The switch shows while Fire is the picked tile.

## How it works

1. DaylightUI's API lets a plugin paint cast bars ("castbar"). Every paint ends in `CB.Painted` (`CastBar.lua`), which gives the frame, the unit, the spell ID and whether the cast was interrupted. Only `unit == "player"` is ours. The spell ID of one's own cast is never secret; it is checked with `issecretvalue` all the same.
2. **The school of a spell:** the game has no call for it. A table in Lustre holds the spells with a cast time or a channel of all nine classes, by the ID of one rank. At login their names are asked from the game, so every rank and every language matches. For a spell that is not in the table, an English client looks for the school's name in the spell's text. Else the bar stays as it is.
3. **Colors** go on the fill as a gradient, over DaylightUI's own paint. Lustre does not claim the fill: a claim counts for every cast bar, the target's too, and DaylightUI then paints no interrupted color. A color the player picked in DaylightUI for one spell (`casts.spellColors`) wins, and the decoration takes it. Interrupted casts, casts that cannot be interrupted, test mode and a batch of crafts keep DaylightUI's look. When another plugin claims the fill, only the decoration is ours.
4. **Decorations** are textures on a frame of ours that hangs on the bar. They follow slanted ends, move with the end of the fill (also past a spell icon, and on a bar that fills from right to left), take no mouse, and are made for a school only when it is first cast. They fade out with the bar. DaylightUI paints the bar many times during one cast (a key pressed, a hit, a layout): the decoration goes on and does not start again.
5. **Round the bar.** Each decoration lies in three depths, cut by frames that clip. What crosses the front lies over the fill and under the words. What lies on the border's line is over Lustre's borders and below the larger spell icon. What stands out behind the bar is below the borders, and what the bar hides is not drawn at all, because the bar's ground may be see-through. A piece on a line between two depths is drawn in both, each cut at the line, so there is no seam. A strand is made of short pieces that have their corners in common.
6. With Motion effects off in DaylightUI, they stand still.
7. DaylightUI's instant casts get colors and no growing decorations: they are too short.

## Limits

- Only the player's own bar. The spell of others can be secret.
- A spell of two schools shows one look, the first of the table.
- With the bar inside another bar, or a height under 10, the decorations stay small.

## Files

`addons/Lustre/CastBar/Schools.lua` (the table, and which school a cast is), `SchoolArt.lua` (the decorations), `SchoolLook.lua` (the painter), rows in `Page.lua`, defaults in `Core/Plugin.lua`, art in `Textures/castbar/` from `tools/cast-bar-art/build.ts`. `bun scripts/cast-art-sheet.ts` draws the sheets with the AddOn's own Lua. Specs.

## Test steps

1. Turn on Look by school. Cast a spell of each school you have. Color and decoration fit it.
2. Move: start a cast and cancel it by walking. The interrupted color shows and the decoration goes.
3. Change one school's gradient and turn off its decoration. Undo twice.
4. Motion effects off: nothing moves.
5. Hearthstone and a craft: the bar looks as before.
