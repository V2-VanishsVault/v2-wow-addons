# ADR-0125: DaylightUI's own switch removes the game's quest tracker

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (no support for the game's tracker, gone while our plugin works); agent (a button for DaylightUI's switch and no switch of ours; reversible)
- **Related:** [ADR-0121](ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md), [ADR-0123](ADR-0123-guide-tandem-one-guide-and-shortest-path-forever-apart.md)

## Context

The owner wants the game's quest tracker gone while Guide Tandem is active, with an option in our plugin that DaylightUI follows.

DaylightUI 3.4 does this already. While its switch "Use Daylight UI's quest tracker" is on, which is the default, the game's tracker never starts (`DaylightUI_Quests/Blizzard.lua`). The switch is in its quest tracker options, under Behavior. The game sets its tracker up once, at login, so a change needs a reload. With Questie on, the switch chooses between DaylightUI's tracker and Questie's.

DaylightUI's tracker stays off, whatever the switch says, while Kaliel's Tracker or the EllesmereUI Quest Tracker is on.

## Decision

- **No switch of our own.** Two switches for one thing can disagree.
- While DaylightUI's switch is off, our page has the button **Use DaylightUI's quest tracker**. It turns on DaylightUI's own switch with `DaylightUI:Set`, the call of its own page. DaylightUI then asks for a reload if it needs one.
- The page names the real reason when there are no tabs: the switch is off, Questie's tracker is picked, the module does not run, another quest tracker AddOn is on, or a reload is due. Where the button cannot help, there is no button.
- We never touch the game's tracker ourselves.

## Consequences

- One place decides which tracker shows, and it is DaylightUI's.
- `DaylightUI:Set` and `Blizzard.Clash` are in no public API. Without the first there is no button; without the second the page asks for a reload instead of naming the other AddOn.

## Alternatives considered

- **Hide the game's tracker ourselves.** It is a managed frame of the game. Hiding it from our code can taint the frames beside it, and DaylightUI already does it safely.
- **Turn DaylightUI's switch on by itself.** The player may have turned it off on purpose.
