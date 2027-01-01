# The day in WoW: Forever

Research note 42. Status: desk research, 2026-12-31. Why: Day and Night showed the night while it was day in the game. Nothing was measured in the game.

## What is known

| Finding | Source |
| --- | --- |
| A day takes 24 real hours and goes by the realm's clock (`GetGameTime()`). No faster cycle was found. Shorter ones are wishes of players | [warcraft.wiki.gg, GetGameTime](https://warcraft.wiki.gg/wiki/API_GetGameTime), [US forum](https://us.forums.blizzard.com/en/wow/t/dont-change-the-nightime-daytime-cycle/2399492) |
| The game tells AddOns only "day" or "night": `C_DateAndTime.IsDayTime()`, and the event `DIEL_CYCLE_CHANGED` when that changes | [Blizzard's API docs](https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua), [warcraft.wiki.gg](https://warcraft.wiki.gg/wiki/API:C_DateAndTime.IsDayTime) |
| Blizzard's own sun and moon on the minimap use exactly these two | `Blizzard_Minimap/Camelot/Diel.lua` in Blizzard's source (local copy) |
| Sunrise is given as 5:30 and sunset as 21:00 realm time | [warcraft.wiki.gg, In-game time](https://warcraft.wiki.gg/wiki/In-game_time), the US forum thread above |
| Another thread says 5:30 to 18:00 | EU forum, thread 638473 |
| Players in Oceania report night during their evenings, because the clock is North American | press reports of October and November 2026 |
| Four phases of six hours by realm time: midnight to 6:00 full night, 6:00 to noon dawn, noon to 18:00 full day, 18:00 to midnight dusk | Found by the owner, from a forum analysis of 2026-11-01; not checked by us |

## What is not known

- Whether the light really changes in those four phases. They fit our two hours: 5:30 lies near the start of the dawn phase, 21:00 in the middle of the dusk phase. The game's API does not name phases, only day or night.
- The exact minutes at which the game switches. Blizzard gives none.
- What the signal says indoors and in instances.

## What follows

Trust the signal, take the height of the sun from the realm's clock, and learn the two hours from the signal ([ADR-0175](../decisions/ADR-0175-day-and-night-follows-the-sky-of-the-game.md)).
