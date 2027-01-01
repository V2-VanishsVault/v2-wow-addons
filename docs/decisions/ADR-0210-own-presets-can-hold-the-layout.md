# ADR-0210: A preset of the player's own can hold the layout

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (a name when saving, layouts, the two kinds), agent (how)
- **Related:** adds to [ADR-0187](ADR-0187-presets-are-lists-of-settings.md) and [ADR-0208](ADR-0208-own-looks-keep-the-bar-colors.md); [the plan](../plan/presets.md), "Full presets"

## Context

The owner wants to be asked for a name when saving, and wants layouts in presets: "Look Only presets, and Full Presets (Includes Layout)". A layout is where the frames stand and how large they are. DaylightUI's promised plugin calls read and write its settings, but not the spot of a frame.

## Decision

- **Two kinds: Look only and Full preset.** The step for saving asks for the name and the kind. It starts on Look only every time. All ready presets are Look only.
- **A Full preset has two buttons,** "Use look and layout" and "Use look only".
- **Positions use DaylightUI's internals,** `DUI.Movers` and `DUI.DB`, in one file, `Presets/Layout.lua`, behind one question, `Layout.CanMove`. If a part is missing or fails, only the positions switch off, and the page says so.
- **The player's own layout is never lost.** The look is written first, then the layout. The way back is saved before the first spot changes, so Undo works after a `/reload` in the middle. An error puts everything back.
- **What the player locked stays,** also a locked Info Bar, and the page names it. Frames of other plugins are never written. Nothing is written into another DaylightUI profile.
- **In a fight the positions wait** for its end.
- **On a screen of another size only the look is offered.** The size is saved, so that a layout can be fitted later.
- **A shared text leaves the layout out** unless the player switches it in. A Full preset from somebody else asks for a second click before it moves anything.
- **Delete asks for a second click, and Undo brings back the last 10.**

## Consequences

- An update of DaylightUI can break the positions. Then Full presets keep only their look until we fix it.
- Not saved: the loot window and totem bar (the game's Edit Mode has them), bag and bank windows, windows dragged by hand, and the direction in which party and raid frames grow.
- The limits of a preset's text are 24,000 letters and 2,400 entries.
- Deleted presets are kept for all characters, but the order of Undo is kept for each profile. So the first Undo on another character can bring back a deleted preset before it takes back that character's look.
- A wish for DaylightUI's author: promised calls to read and write the spot, size and corner of a frame.

## Alternatives considered

- **Always save the layout.** Then trying a look would move frames. The owner's two kinds keep that apart.
- **Fit a layout to any screen at once.** Left for later: a wrong fit can put frames on top of each other.
- **Only sizes, without positions, because of the internals.** Not what the owner asked for.
