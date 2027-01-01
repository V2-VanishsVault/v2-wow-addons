# Day and Night: brief and design

The time of day as a small scene, a part of Lustre with a page and a switch of its own ([ADR-0143](../decisions/ADR-0143-day-and-night-is-a-part-of-its-own.md)). It began as the line of the Info Bar's Clock. The owner's wish (2026-12-29): an independent bar, other shapes, and the sun on an arc instead of straight across.

## What it shows

| Shape | What it is |
| --- | --- |
| Arch | A scene twice as wide as high. The sun rises on the left behind the landscape, is highest at noon and sets on the right. Then the moon takes the same way |
| Low arc | The same, wide and flat, for the top of the screen |
| Ring | The whole day at once: midnight at the bottom, dawn on the left, noon at the top, dusk on the right. It can lie round the minimap |
| Line | The whole day from midnight to midnight |

The sky fades from night to dawn, day, dusk and night. The light on the landscape changes with it.

## Its border

It wears the border the player has for frames, or the one the Borders page has for "Day and Night" ([ADR-0150](../decisions/ADR-0150-day-and-night-wears-the-border-of-frames.md)). On the arch, the low arc and both edges of the ring it runs along the curve, with its light, metal, gems, glow and shine ([ADR-0164](../decisions/ADR-0164-day-and-night-borders-follow-its-shape.md)). The line stands in DaylightUI's own rectangular border. Without the sky there is no border.

## Settings

All under `dayArc` in Lustre's settings; the defaults are in `Core/Plugin.lua`.

| Key | What |
| --- | --- |
| `on` | The switch |
| `shape`, `land` | Ids of the lists in `Scene.lua`: keep them once shipped |
| `rim` | Not used since ADR-0150. Saved ones do no harm |
| `sky` | Off leaves only the sun or moon |
| `widths.<shape>` | The height follows from the shape |
| `around` | The ring lies round the minimap |
| `zone` | `realm` or `local`: the time the text shows. The sky always follows the game (ADR-0175) |
| `text`, `textSize`, `hours` | The time as text |
| `tip` | The Clock's tooltip |
| `fade` | DaylightUI's fade |
| `newSpot` | "Reset page" was used while it was off: DaylightUI's saved place goes at the next start |

## Files

| File | What it does |
| --- | --- |
| `DayArc/Time.lua` | `ns.DayTime`: the time, its words, where in the day it is, the tooltip. The Info Bar's Clock uses it too |
| `DayArc/Scene.lua` | `ns.DayScene`: draws a scene at any width. The screen, the example and the tiles are made of it |
| `DayArc/Rim.lua` | `ns.DayRim`: draws the border along a curve |
| `DayArc/Arc.lua` | `ns.DayArc`: the frame on the screen, DaylightUI's mover and fade, the timer, the ring round the minimap |
| `DayArc/Page.lua` | The page |
| `Textures/dayarc/` | The disc and the hole that cut the sky, the sun, and the strips of the bent borders, from `scripts/day-arc-textures.ts` |
| `Textures/scenes/` | Skies, landscapes and the moon, from `tools/day-arc-art/` |

`bun scripts/day-arc-sheet.ts` runs the AddOn's own Lua outside the game and draws every border style on the arch, the low arc and the ring: `day-arc.png` and `day-arc-2.png` at real size on dark, snow and grass, `day-arc-tiles.png` as small as the page's tiles, `day-arc-large.png` three times as large.

## Not certain until seen in the game

- Whether the game loads our BLP files.
- Whether the round minimap of DaylightUI fits into the ring's hole (`HOLE` in `Scene.lua`), and what lies round the map that the ring covers.
- Whether thin gaps show between the pieces of a bent border at some UI scales.
- Whether the shine follows the curve, and whether dragging the width slider stutters.
- Whether the sun behind the landscape and the masks look as in our drawing.

## Ideas for later

- Weather in the scene, once [weather on the frames](lustre.md) is built.
- More landscapes, or one that follows the zone.
- The moon's phases.
