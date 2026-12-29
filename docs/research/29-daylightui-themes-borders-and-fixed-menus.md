# DaylightUI: themes, custom borders and fixed menus

Research note 29. Status: desk research, 2026-12-27. Read from the installed DaylightUI 3.4 (its `API.md` says API 1.33). Nothing in this note was run in the game.

Tags: **prior art** (DaylightUI's own guide or code, read to learn, never copied), **verified (local)** (this repository or this machine), **unverified** (an inference to test).

## Summary

- **A plugin can add a theme**: a set of General look settings the player applies in one go. prior art, `API.md`, "Themes".
- **A plugin can add its own window borders**, called shell styles. prior art, `API.md`, "Shell styles".
- **The color menus of the bars are fixed lists.** A plugin cannot add to them, but it can fill in their "Custom gradient" choice from a page of its own. prior art, `API.md`; `Options/Registry.lua`.

## Themes

- `me.AddTheme` (API 1.21) adds one. DaylightUI asks the player first, then writes the look settings once. After that they are ordinary settings. prior art, `API.md`, "Themes".
- So a Lustre theme could set an accent, a texture and a glow together. It could not reach colors that belong to a module, such as the unit frames'. unverified.

## Shell styles (custom borders)

- `me.AddShellStyle` (API 1.20) draws the border of DaylightUI's windows and panels. The plugin says how to lay out its own pieces, and may hide DaylightUI's. prior art, `API.md`, "Shell styles".
- The choice appears under Look, Appearance, Borders and shadows, once a plugin adds one. prior art, `API.md`, "Shell styles".
- For borders in a gradient no shell style is needed. "Gradient window borders" runs every border along the accent when the accent is a gradient. prior art, `Options/Registry.lua`.

## Menus a plugin can and cannot add to

| Menu | Can a plugin add to it? |
| --- | --- |
| Accent color, window motions, button glows, bar animations, shell styles, sounds | Yes, each with its own public call |
| Bar texture, fonts | Yes, through LibSharedMedia |
| Gradient palette | Only through an internal call (ADR-0104) |
| Color of health, power, cast and other bars | No, a fixed list |

prior art, `API.md`; `Options/Registry.lua`; the modules' `Options.lua`.

## Filling in a custom gradient

- A bar with that choice has a color mode, a count from 2 to 5 and up to five colors. The rows for the count and the colors are hidden until the mode is "Custom gradient", and a color past the count is hidden too. prior art, `Options/Registry.lua`, `StopsRows`.
- `me.SetSetting` (API 1.26) saves through the row. It answers `true`, or `false` and a reason: "no row", "locked", "hidden", "disabled", "value" or "refused". So the mode must be written first. prior art, `API.md`, "Daylight UI's settings in your own window".
- `API.SettingRows` lists the rows of a module that is on, with their state and choices. It walks every row, so ask on a click, not on every redraw. prior art, `API.lua`.
- The mode's value is `customGradient`, but `custom` for the experience bar. prior art, `DaylightUI_InfoPanel/Options.lua`.
- All cast bars share one color mode but have two sets of colors: yours, and one for the target, the focus and the party. prior art, `DaylightUI_UnitFrames/Options.lua`.
- A unit frame can have its own color. Until then its mode is `global`, or `player` for the personal display. prior art, `DaylightUI_UnitFrames/Options.lua`.
- The raid pages have the color menus and the one custom color, but not the rows for a gradient's count and colors, so a plugin cannot fill in a raid frame's gradient. prior art, `DaylightUI_UnitFrames/Options.lua`.
- Every write outside the general settings tells its module at once, or after the fight, and refreshes the open options page. `DUI.Batch` joins them, but it is internal. prior art, `Core.lua`; `Options/Panel.lua`.
- The border glow takes two single colors, not a list, and its rows are gray while the glow is off. prior art, `Options/Registry.lua`.
- The switch on Look, Gradients can turn every gradient off. Then a custom gradient shows as one flat color. prior art, `Options/Registry.lua`.
- `API.Menu` opens DaylightUI's own menu under a button and is public. It shows one picked entry. prior art, `API.md`.

## Announcements

- Level up, zone and reputation notices: DaylightUI's QoL module has its own, and the plugin DaylightAurora replaces them with its Presence part. prior art, the two AddOns' files. An announcer of ours would have to let the player choose between three.

## Open questions

- How long does a change to all bars take, and does it stutter? Test-run Session 27 asks.
- Is a Lustre theme worth it once the Color page is there?

## Sources

- The installed DaylightUI 3.4: `API.md`, `API.lua`, `Options/Registry.lua`, `Options/Widgets.lua`, and `Options.lua` of its UnitFrames, Nameplates, InfoPanel, Quests and Tooltip modules.
- The installed DaylightAurora, for its Presence part.
- `addons/Lustre/GradientPlaces.lua`: the list of places. verified (local).
