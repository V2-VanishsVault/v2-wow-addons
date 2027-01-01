# ADR-0196: Our plugins follow DaylightUI's conventions

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (to adopt them); agent (how)
- **Related:** [research 44](../research/44-daylightui-conventions.md), [ADR-0103](ADR-0103-lustre-a-daylightui-plugin.md), [ADR-0117](ADR-0117-errors-always-reach-the-error-handler.md)

## Context

A plugin should feel like a part of DaylightUI. Ours draw many rows of their own, and so lack what DaylightUI's rows have: the round arrow that resets a changed setting, Undo, the light under the mouse, the click on the whole row, the sound.

## Decision

- **A plain setting is a row of DaylightUI's.** We draw a row of our own only for pictures to pick from, and for settings of a picked bar or item.
- **Our own rows behave like DaylightUI's:** reset arrow while changed, one Undo with DaylightUI's button and Ctrl+Z, light and tooltip under the mouse, a click anywhere on a switch's row, a soft click, dimmed as a whole when they cannot be used.
- **Reset page puts back all that the page holds.** On Lustre's Color page that means: each gradient of ours goes, and what the player had before it comes back. Colors the player chose in DaylightUI stay.
- **What loses something asks for a second click:** 3 seconds, amber words, a fast double click does not count.
- **A page with changes says so in one line at its top.** There is no mark in DaylightUI's sidebar for it, and the dot there is an on and off switch: we never draw one.
- **Small things:** units on sliders, one fixed color for each plugin in the sidebar and in chat, DaylightUI's words for fading, windows that fade, and tooltips that say when a click waits for the end of a fight.
- **Undo needs an internal of DaylightUI,** `Options.Undo.Run`. It is type-checked and guarded. Without it our settings are saved all the same.
- **Later:** tabs on long pages, the switch on a card's title line in Lustre, a setup guide for Lustre. **Not:** the tag NEW, translations for now.

## Consequences

- Settings keep their keys and their defaults. Nobody's saved settings change.
- A new page uses the shared rows of `PageKit.lua` or DaylightUI's, never a control of its own.
- Undo and the look of the arrow must be tried in the game: the specs run against our own fake of DaylightUI.
