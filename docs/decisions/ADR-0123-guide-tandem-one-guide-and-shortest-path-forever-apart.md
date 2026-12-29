# ADR-0123: The name Guide Tandem, one guide at a time, and Shortest Path Forever apart

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (the name; one guide, found by itself, and a question when there are more; Shortest Path Forever with switches of its own; Azeroth Pilot Reloaded as the fifth guide); agent (how it asks, where the pick is saved, what happens when the picked guide is gone, the wider distance of the item buttons; reversible)
- **Related:** amends [ADR-0121](ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md) and [ADR-0122](ADR-0122-tandem-locked-in-a-fight-and-alone-on-the-windows.md); ADR-0016, ADR-0117

## Context

The AddOn had the working name Tandem. It gave every guide AddOn that ran its look, and one of them the tabs: the first in our order, until the player picked another on the options page.

The owner, on the name: "I think Guide Tandem is the better name."

On more than one guide: "We should detect which guides are installed and default Tandem to working with it. If more than one guide is installed, we need to ask the user which one to configure. I don't think multiple guides is common, and I don't think we want multiple tabs in the dock. Shortest Path forever should be treated as a separate option that can be enabled/disabled independent of the Guides."

On the guides, they added "Azeroth Pilot Reloaded which is also very popular".

What we read in DaylightUI for the question: it has a question box of its own, but no call in its plugin API opens it. The game's `StaticPopup` reads shared tables. What an AddOn writes there can taint popups of the game, and then the game blocks what they do.

Guidelime and Azeroth Pilot Reloaded have item and target buttons beside their windows. With the default settings of both sides, Guidelime's stand in the same column as DaylightUI's quest item buttons, so a click could hit the wrong one.

## Decision

**The name is Guide Tandem.** The folder, the `.toc`, the saved table and the release component are `GuideTandem`. People only read "Guide Tandem". The commit scope stays `tandem`. The AddOn was never released, so no settings are carried over. The file names of ADR-0121 and ADR-0122 stay as they are.

**One guide is set up at a time**, with its look and the tabs. The others get no hook, no frame and no look.

- One guide AddOn runs: it is that one, without a question.
- More than one runs and the player has picked one of them: it is the pick.
- More than one runs and there is no pick that runs: we ask. Until the answer all of them are left alone. If one of them was set up before the others came, while playing, it stays until the answer.
- The picked guide does not run and only one other does: that one stands in and the pick is kept. The page says so.

**The question** is a small window of ours in DaylightUI's look, with a button for each running guide and "Not now". Escape is "Not now". It leaves all as it is until the next login; the menu on the page works at any time. The window never shows in a fight or behind a loading screen, and comes after it. When a fight starts it goes away, and comes back after it. We write into none of the game's shared tables: the window hears Escape itself and passes every other key on.

**The pick is saved for each character.** Players turn guide AddOns on and off for each character, and one profile of DaylightUI can serve many characters. A pick in the profile would name a guide that another character does not run.

**The page** has the menu "Your guide" while more than one guide runs, one switch for the look and one for the tabs. Both are for the guide that is set up. A new pick takes everything off the old guide first and then sets up the new one. In a fight it waits for the end (ADR-0122).

**Shortest Path Forever is apart.** It is a companion: a card of its own whenever it runs, and its own switches. They work with any guide, with the tabs off and without a guide. When there is no guide window to stand by, `Dock.Stand()` gives nothing, and `Dock.StandByList()` gives the place by DaylightUI's quest list. `Dock.OnMoved` tells of both. The core listens to the quest list for that only while the companion's place is on.

**Another AddOn that dresses a guide.** Addon Skins now only keeps us off the guide or companion that it has a part for. With one guide at a time, a part for a guide that the player did not pick is no reason to stop. The other AddOns on the list still stop everything.

**DaylightUI's item buttons make room.** An adapter can say how far its guide's own buttons stick out. While the list is on that window we widen DaylightUI's distance (`Items.GAP`) by that much and ask it to place its buttons again. We do that only outside a fight, and put it back with the list.

**"Tested" means** that a person has tried the guide in the game together with Guide Tandem. It is false for all of them now, Polestar too.

**A player who told DaylightUI to use Questie's quest tracker** reads on the page where to change that. Chat says nothing, since it is their choice.

The adapters for Azeroth Pilot Reloaded (`Guides/AzerothPilot.lua`) and Shortest Path Forever (`Guides/ShortestPath.lua`) came right after this decision. ADR-0121 lists what they use.

## Consequences

- Most players see no question and no menu.
- A player with two guides cannot have the look on both.
- Gone from the code: the first one found, the menu for the tabs only, and a look for guides that have no tabs beside one that has.
- "Your guide" is a row with its own get and set. DaylightUI's options take such rows, but its API.md does not name them. If that changes, the menu needs another way to save.
- A profile of DaylightUI that is copied or shared does not carry the pick.
- `Items.GAP` is internal to DaylightUI. Without it, or with another one, the buttons stay in their own column.
- Nothing of this was tried in the game. The quick test starts with the question, and has rows for each guide and for Shortest Path Forever.

## Alternatives considered

- **Tandem as the name.** The owner prefers the longer one.
- **Pick the first one found without a question.** The player would have to find the menu to get their own guide.
- **A look for every guide that runs.** That is work on windows the player may not use, and the owner wants one guide.
- **The pick in DaylightUI's profile.** See above. It would also ask again and again on characters with other guides.
- **The game's StaticPopup.** Less code, but a risk for the game's own popups.
- **DaylightUI's own question box.** It is internal, and DaylightUI uses it for its own questions.
- **Forget a pick that does not run.** Then a guide turned off for one evening would have to be picked again.
- **DaylightUI's item buttons on the other side of the window.** Guidelime's window stands at the edge of the screen by default, so there they would be off the screen.
