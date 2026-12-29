# Info bars: DaylightUI's data bar, or our own

Research note 32. Status: desk research, 2026-12-28. Read from the installed DaylightUI 3.4 (API 1.33) and Forever Data Bar 1.37.0. Nothing in this note was run in the game.

Tags: **prior art** (another AddOn's own guide or code, read to learn, never copied), **verified (local)** (this repository or this machine), **web** (read online, through a page summarizer), **unverified** (an inference to test).

## Summary

- **Build our own bar.** DaylightUI's is one fixed bar whose parts a plugin may tint but not change. prior art, `DaylightUI_InfoPanel/DataBar.lua`; `API.md`.
- **A middle way is allowed:** our bar can show DaylightUI's texts, hold its bar off while ours is on, and appear in its options and unlock mode, all through public calls. prior art, `API.md`; `API.lua`.
- **Its texts are guests on our bar.** We can place them, but not style each one fully. The main blocks should be ours. prior art, `DataTexts.lua`.
- **One internal is worth using:** making chat and action bars leave room for our bar. prior art, `Movers.lua`; `DataBar.lua`.

DaylightUI has no feature called "Info Bar". Its **Data bar** is the strip along the bottom, off by default. Its **Info Panel** is the corner panel with the minimap, which has a strip of data texts too. This note is about the Data bar.

## Why not change DaylightUI's

- One bar, one settings table, one mover. Four texts left, one in the middle tab, four right. prior art, `DataBar.lua`.
- Height 18 to 36, width 30 to 100 percent of the screen, one look for the whole bar. The space between texts is worked out, not set. prior art, `Options.lua`; `DataTexts.lua`.
- A slot is one line of text and one icon. No progress bar, drawn clock or list of professions. prior art, `DataTexts.lua`.
- Paint hands over the bar's body, line, light and tab, but these cannot be claimed. DaylightUI paints them again first. prior art, `API.md`; `Panel.lua`.
- When a text that a slot waited for arrives late, the bar is laid out without telling painters, so our look could drop until the next refresh. prior art, `Broker.lua`; the visible result is unverified.
- No stand-in exists for this bar. The list of parts a plugin may replace leaves it out. prior art, `API.lua`. DaylightUI's guide on GitHub (API 1.32, the first two thirds read) has none either. web.

## What the public calls allow for our own bar

| Wish | Call | Note |
| --- | --- | --- |
| Show DaylightUI's texts, and those of its plugins | `me.AddDataPanel` with one slot per block | Needs the Info Panel module on |
| Turn DaylightUI's bar off while ours is on | `me.Override("InfoPanel", "databar.enabled", false)` | Given back when ours goes off and at logout. If the player turns theirs on, our hold ends |
| Place it in unlock mode | `me.RegisterMover` with a settings button | |
| Fade with the rest | `me.RegisterFade` | |
| Pages in DaylightUI's options | Our own pages, plus one card on its page `InfoPanel.databar` | A plugin's pages are listed under Plugins |
| Give our simple blocks to DaylightUI's strip too | `me.AddDataText` | Text and icon only |
| Texts of other AddOns | LibDataBroker, read by us | We ship the library, as Lightning Bug does |

All prior art, `API.md`, `API.lua` and `Broker.lua`.

### Limits of a hosted text

- A claim on a text holds for every data text on the screen, DaylightUI's strip under the map included. So a color of our own for one hosted block would change theirs too, unless we paint theirs back. prior art, `API.lua`; `DataTexts.lua`.
- Without a claim a repaint does not last: a new layout writes the text again after painters ran. prior art, `DataTexts.lua`.
- The slot fills our frame, with its text in the middle. Paint hands us the text, so we can measure it and size the block. unverified in game.
- The player's Shift+right-click pick is saved in DaylightUI's profile and wins over ours. There is no public list of texts for a menu of our own. prior art, `Broker.lua`.
- A panel cannot be removed, only hidden. Keep a fixed set of frames and reuse them. prior art, `API.lua`.
- Clicks that open the character, bags or guild window, or use the Hearthstone, come with DaylightUI's own secure button, out of combat only. prior art, `DataTexts.lua`; `Windows/Cast.lua`.

### Room at the screen's edge

- DaylightUI moves unmoved chat, action bars and meter windows up by the height its own bar reports. No public call does this. prior art, `Movers.lua`; users in `Chat.lua`, `Box.lua`, `Shape.lua`, `Hide.lua`, `MeterFrame.lua`.
- The number comes from `DataBar.Room`, always called through the module's table, so `me.Wrap` can answer with our height. An internal: guard it and list it in an ADR. prior art, `Panel.lua`; `DataBar.lua`; unverified in game.
- It covers the bottom edge only. Nothing moves away from a bar at the top.
- Worth asking DaylightUI's author for: a public room call, a stand-in for the data bar, and a list of data texts. Its guide says a call that several plugins need is likely to become a promised one. prior art, `API.md`.

## What others show is possible

- Forever Data Bar has 15 kinds of block, up to four bars, and nothing for other AddOns except LibDataBroker. It is about 13,000 lines of Lua, theme and training data included; all of Lustre is about 13,750. prior art; verified (local).
- It is All Rights Reserved. Ideas only: no code, art, wording or layout. web.
- Iko, a DaylightUI plugin, has a bar of its own at the top of the screen and says it uses only the public API. All Rights Reserved. So a separate bar is an accepted kind of plugin. web.
- Forever Data Bar keeps its secure buttons apart from the bar, so the bar can still move in a fight. A good pattern to write ourselves. prior art, reported by an earlier study.

## Rules our bar must follow

- The bar is never the parent or the anchor of a secure button. Otherwise it is locked in combat.
- A secret value may be shown alone, never compared, joined or measured. A block's width must not depend on one.
- Every call into another AddOn is type-checked and `pcall`ed, and its block shows nothing when it fails.
- Update on events. No timer for a block that is not on a bar.
- With the bar off: no frame, no hold and no wrap.

## Where it belongs

Decided since: it is a part of Lustre, with one switch and without LibDataBroker ([ADR-0112](../decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md)). The advice below came before that.

A plugin of its own. It would be about as large as Lustre, runs all the time while Lustre's pages do not, needs LibDataBroker, and a player looking for an info bar would not look in a pack of borders and gradients. It can still use Lustre's textures and colors when Lustre is loaded. The size is an estimate from Forever Data Bar, unverified.

## Suggested build

1. Name, repository folder and ADRs. A block registry with a version from the first day, because other plugins will use it.
2. One bar: shapes, backgrounds, gradients, spacing, mover, fade, options page, and the switch that holds DaylightUI's bar off.
3. Our own main blocks: clock, gold, bags, durability, experience, framerate.
4. LibDataBroker feeds and hosted DaylightUI texts.
5. Rich blocks and popups, then more than one bar, then the tie-ins with named plugins.

## Open questions

- Does a block sized to a hosted text move or flicker while its number changes?
- Does DaylightUI's secure button land above our art?
- Does the wrap on `DataBar.Room` move the action bars cleanly after a fight?
- What do many one-slot panels cost? Each has its own event frame.
- Which values are secret in combat on the live client?

## Sources

- The installed DaylightUI 3.4: `API.md`, `API.lua`, `Movers.lua`, `Windows/Cast.lua`, `LICENSE`; `DataBar.lua`, `DataTexts.lua`, `Broker.lua`, `Panel.lua` and `Options.lua` of its InfoPanel module. prior art.
- The installed Forever Data Bar 1.37.0. prior art.
- <https://github.com/dayightt/DaylightUI/blob/main/API.md>
- <https://www.curseforge.com/wow/addons/forever-databar>, <https://www.curseforge.com/wow/addons/iko>
