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

It wears the border the player has for frames, or the one the Borders page has for "Day and Night" ([ADR-0150](../decisions/ADR-0150-day-and-night-wears-the-border-of-frames.md)). The arch, the low arc and the line stand in a rectangular border of DaylightUI's. The ring gets two thin round borders in the same color. Without the sky there is no border.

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
| `zone` | `realm` or `local` |
| `rise`, `set` | The hours of sunrise and sunset |
| `text`, `textSize`, `hours` | The time as text |
| `tip` | The Clock's tooltip |
| `fade` | DaylightUI's fade |
| `newSpot` | "Reset page" was used while it was off: DaylightUI's saved place goes at the next start |

## Files

| File | What it does |
| --- | --- |
| `DayArc/Time.lua` | `ns.DayTime`: the time, its words, where in the day it is, the tooltip. The Info Bar's Clock uses it too |
| `DayArc/Scene.lua` | `ns.DayScene`: draws a scene at any width. The screen, the example and the tiles are made of it |
| `DayArc/Arc.lua` | `ns.DayArc`: the frame on the screen, DaylightUI's mover and fade, the timer, the ring round the minimap |
| `DayArc/Page.lua` | The page |
| `Textures/dayarc/` | The ring's mask, the disc and hole of its borders, and the sun, from `scripts/day-arc-textures.ts` |
| `Textures/scenes/` | Skies, landscapes and the moon, from `tools/day-arc-art/` |

`bun scripts/day-arc-sheet.ts` draws all shapes at several hours outside the game. Its numbers are those of `Scene.lua`: change both.

## Not certain until seen in the game

- Whether the game loads our BLP files.
- Whether the round minimap of DaylightUI fits into the ring's hole (`HOLE` in `Scene.lua`), and what lies round the map that the ring covers.
- Whether the ring's two round borders look clean at small sizes.
- Whether the sun behind the landscape and the masks look as in our drawing.

## Ideas for later

- Weather in the scene, once [weather on the frames](lustre.md) is built.
- More landscapes, or one that follows the zone.
- The moon's phases.
