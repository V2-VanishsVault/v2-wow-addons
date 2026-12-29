# DaylightUI: borders, portrait rings and the elite dragon

Research note 30. Status: desk research, 2026-12-27. Read from the installed DaylightUI 3.4 (its `API.md` says API 1.33). Nothing in this note was run in the game.

Tags: **prior art** (DaylightUI's own guide or code, read to learn, never copied), **verified (local)** (this repository or this machine), **unverified** (an inference to test).

## Summary

- **A shell style can add to a border but not color it.** The band's color comes from one internal function, and nameplates never use shell styles. prior art, `Style.lua`; `DaylightUI_Nameplates/Body.lua`.
- **A ring must be claimed**, because DaylightUI sets its picture again when threat changes. prior art, `DaylightUI_UnitFrames/UnitFrames.lua`.
- **The dragon is better not claimed**, because a claim covers all ranks and all frames of a kind. prior art, `API.lua`.

## Borders

- The picked style is `general.shellStyle`: `daylight` or `<plugin>:<key>`. Its row, Shell style, is on Look, Appearance, Borders and shadows, and hidden until a plugin adds a style. prior art, `Options/Registry.lua`.
- A style whose `layout` raises an error is marked broken, and DaylightUI draws its own. Registering it again clears the mark. prior art, `Style.lua`.
- Registering the picked style again repaints everything, once per frame at most and after a fight. prior art, `Style.lua`; `Core.lua`.
- There is a band only with Heavy border on and a border of 3 pixels or more. prior art, `Style.lua`.
- With a border color set by the player, the band follows that color. prior art, `Style.lua`.
- Threat makes the band much darker than the outline. Quality and hover colors keep it brighter. That is how our code tells them apart. prior art, `Style.lua`; the limit between them is ours, unverified.
- The Elite outline is as dark as threat (both 45%): on a frame without a portrait and a name tab, the border of an elite is gold and of a rare silver. It is on by default. Its color is the same table as `frame.eliteEdge`, and that is how our code tells it from threat. prior art, `DaylightUI_UnitFrames/UnitFrames.lua`.
- Windows can be resized without a new layout of their shell, and a window can be made before it has a size. What is anchored to the shell follows by itself. prior art, `DaylightUI_Bags/Window.lua`; `Windows/Frame.lua`.
- When a portrait goes away or stands on its own, `Socket.Join` no longer gives the shell's join, but the shell still paints it, hidden. prior art, `DaylightUI_UnitFrames/Socket.lua`; `Style.lua`.
- Gradient window borders does nothing while the accent is one color. DaylightUI grays it out then but keeps its value. prior art, `Style.lua`; `Options/Registry.lua`.
- A boss's threat can be a secret value. DaylightUI hands it to the client's own setters, which pick one of two colors or alphas. prior art, `Style.lua`; the setters take secrets from AddOn code, verified (local), `bun run api SetVertexColorFromBoolean`.
- `me.Override` holds several settings with one handle, and gives them back when it ends. prior art, `API.md`.

## Portrait rings

- `frame.ringFile` names the art: shape (round, square, angled left or right) and width (thin, normal, thick), for both portrait looks. Hairline and None have no art, only a solid shape. prior art, `UnitFrames.lua`; `Socket.lua`.
- DaylightUI colors a ring with a vertical gradient over the whole picture, of which the ring fills the middle 60%. So we stretch our two colors to land on the ring's ends. prior art, `UnitFrames.lua`; the arithmetic is tested, verified (local), `tests/Lustre/portrait_rings_spec.lua`.
- DaylightUI never sets the ring's texture coordinates, so a mirrored ring must be turned back when we stop. prior art, `UnitFrames.lua`.
- When two plugins claim one part, the first keeps it and one chat line says so, but the second one's painter still runs. So ask first. prior art, `API.lua`.

## The dragon

- `portrait.eliteColor` is DaylightUI's gold for elites and bosses, its silver for rares and rare elites, or `"own"` for the player's own dragon. prior art, `UnitFrames.lua`.
- `UF.PaintElite` runs after every change of threat and of classification, and paints the dragon again. Painters are not told about the first. prior art, `UnitFrames.lua`.
- It runs for party frames too, and one of those can show the player. prior art, `UnitFrames.lua`; `Party.lua`.
- An elite has a dragon only with Elite and rare crest and Elite dragon both on. Only the Target page has these rows, in its Extras card. prior art, `UnitFrames.lua`; `Options.lua`.
- The player's own dragon is gold, silver, the accent or the class gradient (`player.portraitDragonColor`); the class gradient is the default. prior art, `UnitFrames.lua`; `Defaults.lua`.
- It never sets the dragon's alpha, but a color sets the alpha to 1. So we set alpha 0 last. prior art, `UnitFrames.lua`; the second half is unverified.
- The red eyes light only on a round portrait and only while the dragon is shown. prior art, `UnitFrames.lua`.
- A painter's first run often comes without the unit. `frame.unitToken` has it. prior art, `API.lua`.
- When a painter stops, DaylightUI paints every frame of the kind again, claim or not. It does so too when a claim begins. prior art, `API.lua`.
- `FrameThreat` reports changes only. A new listener is told the threats that last at that moment, not the ones that ended before. prior art, `API.lua`.

## Hooks

- `me.Hook` and `me.Wrap` take only DaylightUI's own tables. Undoing the last one on a function puts the original back. A wrap that fails falls back to the original; a failed hook is reported in chat under the plugin's name, so ours catch their own errors. prior art, `API.lua`.

## Open questions

- Do the relief pictures, the moved corners and the tinted pictures look like the drawings? Test-run Session 27 asks.
- Does the shading cost frame rate with many nameplates in a fight?
- Do gems move in or out when a window is resized while it is hidden? `OnSizeChanged` may wait until it shows.
- Does an image on our own layer fade and scale with the portrait in every look?

## Sources

- The installed DaylightUI 3.4: `API.md`, `API.lua`, `Core.lua`, `Style.lua`, `Options/Registry.lua`; `UnitFrames.lua`, `Socket.lua`, `Colors.lua` and `Options.lua` of its UnitFrames module; `Body.lua` and `Plate.lua` of its Nameplates module.
- `addons/Lustre/Borders.lua`, `PortraitRings.lua`, `Ornaments.lua` and their specs. verified (local).
- The Forever API docs, build 1.60.1.71427, through `bun run api`. verified (local).
