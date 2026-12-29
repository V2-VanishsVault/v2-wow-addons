# DaylightUI as a host for plugins

Research note 28. Status: desk research, 2026-12-27. Read from the installed DaylightUI 3.4 (its `API.md` says API 1.33) and the pinned Blizzard UI source. Nothing in this note was run in the game.

Tags: **prior art** (DaylightUI's own guide or code, read to learn, never copied), **verified (Blizzard source)** (the pinned source in `.cache/wow-ui-source`), **verified (local)** (this repository or this machine), **unverified** (an inference to test).

## Summary

- **Plugins are welcome without permission**, under conditions: the title ends in "(DaylightUI Plugin)", every part is free for everyone, no DaylightUI code or art is included, and the plugin needs DaylightUI to run. prior art, `LICENSE`.
- **The title rule is enforced.** An AddOn that requires DaylightUI without the ending is refused by the plugin calls. An AddOn that lists it as optional keeps working. prior art, `API.md`, "A plugin of your own".
- **DaylightUI has two gradient settings, and both can take ours.** The accent takes a public call; the bar palettes take an internal one.
- **One swatch panel on the game's color picker serves DaylightUI and every other AddOn that uses that picker**, but it must be a child of the picker.

## Gradients

- **Accents.** `me.AddAccent(key, { label, stops })` adds an entry to the Accent color menu, with 1 to 5 stops. Two or more make a gradient. Public since API 1.20. prior art, `API.md`, "Accents".
- **Bar gradients.** Each class, power type, cast, threat state and so on has a pair of colors, a dark end and a light end. Two colors, never more. prior art, `Gradients.lua`.
- **Palettes.** A palette replaces the whole set of pairs at once. The player picks it under Look, Gradients. The player's own changes sit on top and are not lost. prior art, `Gradients.lua`.
- **Adding a palette is not in `API.md`.** The function is `DaylightUI.Gradients.RegisterPalette`. The guide allows plugins to call internals and warns that any update may break them. prior art, `Gradients.lua`; `API.md`, "Daylight UI's internals".
- **When a picked palette is missing** (our plugin off), DaylightUI uses its own colors and keeps the player's pick. prior art, `Gradients.lua`.
- **`me.Override` and `me.SetSetting`** can write the pairs through public calls. The first locks the player out of the rows while held, the second overwrites the player's own colors, so it is only for a control the player uses ([research 29](29-daylightui-themes-borders-and-fixed-menus.md), ADR-0106). prior art, `API.md`.

## The color picker

- DaylightUI's color rows open the game's `ColorPickerFrame`. prior art, `Options/Widgets.lua`.
- The modern picker cancels and hides itself on a mouse press outside its own family of frames. verified (Blizzard source), `Blizzard_ColorPickerFrame/Mainline/ColorPickerFrame.lua`, `OnEvent`.
- Setting the color on the picker's `ColorSelect` runs the caller's `swatchFunc`, the way the hex box does. verified (Blizzard source), same file.
- DaylightUI saves a color at once when no mouse button is down, and otherwise on release. prior art, `Options/Widgets.lua`.

## Textures and animations

- DaylightUI offers every LibSharedMedia status bar texture in its own menus. prior art, `Media.lua`.
- Bar animations, window motions and glow styles have public calls (API 1.32, 1.20 and 1.9). A bar animation cannot read the bar's value: it is secret in combat. prior art, `API.md`.

## Open questions

- Does everything above behave in the game as the code reads? Test-run Session 27 asks.
- Would DaylightUI accept a public call for gradient palettes? A pull request or an issue there would replace our one internal call.

## Sources

- The installed DaylightUI 3.4: `API.md`, `LICENSE`, `Gradients.lua`, `Media.lua`, `Options/Widgets.lua`.
- `.cache/wow-ui-source/Interface/AddOns/Blizzard_ColorPickerFrame/`.
