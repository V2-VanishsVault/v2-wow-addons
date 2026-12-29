# Navigation arrows and the player's own arrow

Research note 31. Status: desk research, 2026-12-28. Read from the installed DaylightUI 3.4 (API 1.33), Polestar 0.5.1, Shortest Path Forever 1.61.1 (SPF) and DaylightSPF 1.1.0, from RestedXP Guides v4.11.47 on GitHub, and from the owner's own DreamArrowsClassic repository. Nothing in this note was run in the game.

Tags: **prior art** (another AddOn's own guide or code, read to learn, never copied), **owner's work** (may be reused), **verified (local)** (this repository, the pinned Forever source or this machine), **web** (read online, through a page summarizer), **unverified** (an inference to test).

## Summary

- **The functions of Dream Arrows Classic can come into Lustre.** They are already written for Forever, as the Map Arrows module of Display Vault. owner's work.
- **All three navigation arrows can be restyled, each in its own way.** RestedXP is the simplest, Polestar has an official route, DaylightUI needs an internal. prior art.
- **RestedXP is not installed here**, so its part can be written but not tested until it is. verified (local).
- **Metal and gem in their own colors need our own drawing.** Swapping one picture gives one color only. prior art; unverified in game.

## What Dream Arrows does today

- It changes only the player's own arrow, on the minimap and the world map: 3 sets of 7 shapes, 10 metals, 14 gems, two sizes. owner's work, `MapArrows.lua` on `origin/claude/daylight-ui-3`.
- An arrow is three gray pictures on top of each other (outline, metal, gem). The metal and the gem are colored in game, and all three are turned together. Any V2 color fits. owner's work.
- The art without its previews is 61 files, 325,179 bytes (0.31 MiB): 21 outlines, 21 metals, 18 gems and one clear picture. verified (local).
- On the minimap our arrow lies over the game's. The game's own stays visible under it: the pinned Forever source has no mention of the call that once replaced it. verified (local).
- On the world map the game's arrow gets a clear picture. Where the game hides position or facing, a ready-made preview stands in. owner's work.
- Turning it off asks for a reload today. The game sets that picture by a fixed name, `UI-WorldMapArrow`, so setting the name again should be enough. verified (local), `GroupMembersDataProvider.lua`; that it works is unverified.
- Restyled TomTom and Zygor arrows were in this repository for a week in December 2026 and are still in its history. owner's work, reported by an earlier study and not reread.

### Where the art comes from

- The README says the code began as pajlada's pajminimaparrow, which is MIT. We carry no notice of it. owner's work; web.
- That AddOn's picture is "glow arrow" from OpenGameArt. Its README says CC-BY 4.0; a search result for the OpenGameArt page says CC0. web.
- The first commit of 2020 already has the shape we use now, a beveled arrow with a round gem. No file says who drew it, and the OpenGameArt picture was not compared. verified (local).

## The three navigation arrows

| | DaylightUI's quest arrow | Polestar | RestedXP |
| --- | --- | --- | --- |
| Drawn as | One picture and a glow, turned | A sheet of 100 directions, or a turned dart | One picture, turned |
| On by default | No | Yes, while there is a target | Not checked |
| Official way in | None | A registered skin | None for the arrow alone |
| Our way in | `me.Hook` on `ns.Arrow` | Skin with a dart; or our drawing on its dial | Post-hook on `UpdateSubTheme` |
| Risk after an update | Middle | Low with the skin, middle with our drawing | Middle |

### DaylightUI

- The arrow is in the Quests module. Its picture is set once, when the frame is built; later only its angle, color and the frame's alpha change. prior art, `DaylightUI_Quests/Arrow.lua`.
- `Refresh` and `OnStyleChanged` are called through the module's table, so `me.Hook` reaches both. The color is set there and nowhere else. prior art, `Arrow.lua`; `Module.lua`.
- `ns.Arrow.Frame()` gives the frame, but a comment says it is for tests. No Paint kind covers this arrow, so it is an internal and needs an ADR. prior art, `Arrow.lua`; `API.md`.
- One picture can simply replace theirs. For our three layers, we draw on a child frame, set their picture and glow to alpha 0 after each hook, and read the angle from their picture. DaylightUI forbids `hooksecurefunc` on its frames, so we read the angle in our own `OnUpdate`. prior art, `API.md`; unverified in game.

### Polestar

- Its skin API takes a dart: a 128 pixel picture pointing up, plus an edge picture. The reference documents both. web, `docs/skins/reference.md`; prior art, `Theme/SkinCheck.lua`.
- A player can give the arrow a skin of its own (`nav.arrowTheme`) and keep the windows as they are. prior art, `Nav/Arrow.lua`.
- One skin can have variants, each with its own pictures, so our shapes need not be many skins. prior art, `Theme/SkinCheck.lua`; `Theme/Theme.lua`.
- The dart is one picture with one tint, which changes with distance. No separate gem color. The player picks it in Polestar's settings, not in ours. prior art, `Nav/Arrow.lua`.
- The installed version also accepts a 3D sheet from a skin. The reference does not list it, and each design would need a sheet of 1024 by 1024 pixels. Do not build on it. prior art; web.
- For our three layers, `Polestar.Nav.arrow` has the frame, the dial, the mode and the angle. Hide the dial only in the mode "travel": in other modes it shows the arrival ring, the flight or boat sign, or the hourglass. prior art, `Nav/Arrow.lua`.
- Do not hide by shrinking. Polestar tells the player that another AddOn hides its arrow when the scale is under 0.2. Alpha is not watched. prior art, `Core/Init.lua`.
- Polestar is GPL-3.0. We call it and ship only our own art and code. prior art, `Polestar.toc`; this is a working rule, not legal advice.

### RestedXP

- `RXPG_ARROW` is a plain frame with `.texture` and `.text`. `UpdateSubTheme` sets the picture; the function that runs each frame only turns it, sets the frame's alpha and writes the text. web, `map.lua` at v4.11.47.
- So: post-hook `UpdateSubTheme`, set our picture after it, and call it once more to go back. It is an internal of theirs. web; unverified in game.
- Never show or hide that picture. SPF and DaylightSPF save whether it is shown, hide it and restore it. Our layers must hide when theirs is hidden. prior art, SPF `Core/RestedXP.lua`; `DaylightSPF/RestedXP.lua`.
- EUI-RestedXP and FUI-RestedXP restyle the same arrow. Stand aside when one is loaded. web, reported by an earlier study.

### Shortest Path Forever, for later

- SPF has a public call for a companion's arrow, `SetArrowShown`. We would then have to work out angle, distance and arrival ourselves. prior art, `UI/Arrow.lua`.
- DaylightSPF already replaces this arrow and swaps the frame's own functions. Leave the arrow alone while DaylightSPF is loaded. prior art, `DaylightSPF/Guide.lua`.

## Not doable, or not sensible

- Removing the game's own minimap arrow. Ours can only cover it, and a small one will not cover all of it. verified (local) that no call was found.
- Showing a direction where the game keeps position and facing from AddOns.
- The full metal and gem look through Polestar's official skin.
- Better directions: we change how these arrows look, not where they point.

## Suggested build

1. The shared arrow drawing (shape, metal, gem) and an Arrows page, with the player's own arrow on both maps.
2. DaylightUI's quest arrow.
3. Polestar, drawn on its dial, with the official dart as the fallback if its internals change.
4. RestedXP: code and specs against our own fake, then a check in the game before release.

Every arrow has its own switch, runs through `ns.Guard`, and gives the original look back when it is off or fails.

- Texture budget: 5.64 of 5.7 MiB is used, so 0.31 MiB of arrows needs about 6.0 MiB. verified (local), `scripts/textures.ts`.
- The generator and its three source pictures must come into this repository with the art. owner's work.

## Open questions

- Who drew the 2020 arrow?
- Does the world map arrow come back without a reload?
- Does hiding by alpha last through a fight, a theme change and an arrival?
- Can facing be secret on Forever? The API docs only say it may be nil; guard for both.
- Does the outline still read well at 32 pixels, RestedXP's normal size?

## Sources

- The AddOns named above, as installed. prior art.
- The pinned Forever source, build 1.60.1.71427: `GroupMembersDataProvider.lua`, `UnitPositionFrameTemplates.lua`, `PlayerScriptDocumentation.lua`. verified (local).
- <https://github.com/RestedXP/RXPGuides/blob/v4.11.47/map.lua>
- <https://github.com/fitzforge/polestar/blob/main/docs/skins/reference.md>
- <https://github.com/pajlada/pajminimaparrow>, <https://opengameart.org/content/glow-arrow>
