# Cursor: brief and design

A page "Cursor" in Lustre that makes the mouse pointer easy to find ([ADR-0155](../decisions/ADR-0155-the-cursor-page-replaces-daylightuis-ring.md)). The owner's wish (2026-12-30): animations around the pointer without a ring, more and brighter trails with an opacity slider, and more choice than DaylightUI's cursor ring.

## Three parts

Each has its own switch. All are off at first, and none needs another.

| Part | Looks | When it can show |
| --- | --- | --- |
| Around the cursor | Circling spark, orbs, crossing orbits, runes, stars, spreading rings, embers, arcane swirl, sonar, pointing marks | Always, in combat, while the mouse moves, when it is shaken, when it moves after a rest |
| Trail | Light, ribbon, comet, running colors, falling sparks, stardust, smoke, ripples | Always, or in combat |
| Ring | Five widths, glow, a light that runs round it or a slow breath, the global cooldown, casts | Always, or in combat |

## Settings

All under `cursor` in Lustre's settings; the defaults are in `Core/Plugin.lua`. Ids and keys are saved: keep them once shipped.

| Key | What |
| --- | --- |
| `place` | What the page is about: `around`, `trail` or `ring` |
| `theirsKept` | The player turned DaylightUI's ring back on beside ours, so ours waits |
| `around.on`, `look`, `when`, `stay` | `stay` is how many seconds it stays after a movement, a shake or a rest |
| `around.distance`, `size`, `speed`, `reverse`, `counts.<look>`, `color`, `opacity` | Only looks made of a number of pieces have a count |
| `trail.on`, `look`, `when`, `length`, `width`, `stay`, `density`, `color`, `opacity` | A trail ends at its length or its time, whichever comes first |
| `ring.on`, `when`, `size`, `thickness`, `color`, `opacity`, `glow`, `motion`, `gcd`, `flash`, `cast` | |

A color is one of the words of `Tints.lua`, or `class`. The distance is 22 at first and goes from 6 to 120, the size 9 and from 3 to 40 ([ADR-0165](../decisions/ADR-0165-cursor-looks-that-circle-in-space.md)).

**Four looks circle in space:** orbs, crossing orbits, runes and stars. A piece in front is larger, brighter and on top; behind, it is smaller, dimmer and underneath. No path is drawn. They circle the middle of the pointer's picture, the other six its tip.

## Files

| File | What it does |
| --- | --- |
| `Cursor/Pieces.lua` | `ns.CursorKit`: textures in up to three layers, colors as plain numbers, and the depth and slant of what circles in space |
| `Cursor/Around.lua` | `ns.CursorAround`: the looks around the pointer |
| `Cursor/Trail.lua` | `ns.CursorTrail`: the trails |
| `Cursor/Ring.lua` | `ns.CursorRing`: the ring, the global cooldown and casts |
| `Cursor/Cursor.lua` | `ns.Cursor`: where the pointer is, when each part shows, DaylightUI's own ring |
| `Cursor/Page.lua` | The page |
| `Textures/cursor/` | From `scripts/cursor-textures.ts` (`build`, `check`, `sheet`). The sheet runs the Lua above through `scripts/cursor-sheet.lua` |

The screen, the live example and the tiles all draw with the same three parts. The example draws everything smaller, and says so, when the player's settings reach further than it does.

The sheet shows each look at its default settings, read from `Core/Plugin.lua`, the page's tiles, then the opacity slider at 10, 25, 50 and 100%. A second sheet, `dist/sheets/cursor-orbits.png`, has the four looks in space at eight moments on three grounds.

## How it stays cheap

- Nothing is made before a part is first on. Off again: no script, no event, no timer.
- One `OnUpdate`, and only while something is drawn. While a trail, or a look that waits for the mouse, has nothing to draw, a timer asks 30 times a second where the pointer is: the game has no event for that.
- No table or function is made in a frame. Each part has a fixed number of textures.

## How it can be seen everywhere

Light alone (ADD) disappears on snow, and a dark color in a cave. So every piece has a dark edge or a dark shadow under it, the color itself in BLEND, and light on top.

## Not certain until seen in the game

- How the sizes and the speed feel, and whether the strips of a ribbon join without thin lines.
- Whether the four looks in space seem centered on the real pointer (`Around.MIDDLE`), and whether thin stars shimmer at small sizes.
- Whether the game's cooldown swipe draws our ring files as it draws its own.
- Whether `PLAYER_STARTED_LOOKING` and `PLAYER_STARTED_TURNING` come with every way to turn the camera.
