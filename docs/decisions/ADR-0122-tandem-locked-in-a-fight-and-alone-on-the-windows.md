# ADR-0122: Guide Tandem is locked in a fight, and never shares a window with another style AddOn

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (all of it is locked in a fight while updates go on; we assume that no other AddOn that styles the guides is installed); agent (how, the list of AddOns, the contract for a companion; reversible)
- **Amended by:** [ADR-0123](ADR-0123-guide-tandem-one-guide-and-shortest-path-forever-apart.md) (Addon Skins only keeps us off what it dresses; companions apart from the guide). The text below is as amended by it. [ADR-0124](ADR-0124-a-question-which-plugin-to-use.md) (a question which plugin to use in place of the line in chat, and a click that turns the others off)
- **Related:** amends [ADR-0121](ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md); ADR-0016, ADR-0117; [research 33](../research/33-polestar-in-daylightuis-look.md), [research 34](../research/34-restedxp-zygor-and-guidelime-as-hosts.md)

## Context

The game does not let AddOns show, hide, move or size protected frames in a fight. Guide Tandem switched tabs in a fight when it could and waited when it could not. So the same click did two things, and there was a state "waits" for each case.

The owner, on fights: "I think we should just make a decision, based on Blizzard's rules, that we lock everything down during combat. There is no reason someone would want to do anything with the guide during combat. That being said, we do still want the guides to get updates from the combat and show their notices during combat."

Their example is "Sharp Talon 1 of 12" when a corpse is looted, or a kill that counts for a quest.

Guide Tandem also had code for each AddOn that styles or docks the same windows: it kept a look and dropped the tabs, or waited for a dock to be turned off. The owner: "We should assume DaylightPolestar and other plugins that style the guides are not installed. They would either use our plugin, or someone else's."

What we read in DaylightUI_Quests 3.4 and Polestar 0.5.1 for this:

- DaylightUI's quest list draws itself in a fight. It does not ask if it is seen, and nothing we borrow (its mover, its fade, its width, height and background) stops it.
- Where an item button would have to move, it paints the new numbers on the rows it has, and leaves the height and new rows for the end of the fight. It does not call `SetHeight` then, but it does call `Tracker.ReportRows`.
- Polestar draws its steps in a fight while its window shows. It does not ask if the part with the steps is seen.

## Decision

**What the player controls is locked in a fight.**

- The two tabs are dimmed and take no clicks. Their tooltip says "Locked during a fight". A click on a locked tab is ignored, also after the fight.
- A switch or a pick on our page is saved at once and acts when the fight ends. DaylightUI does this for every module: it calls `OnSettingChanged` only after the fight, once for each setting. Its message `SettingChanged` comes at once, so we draw the page again then. The page compares what is chosen with what is on, and says that the change waits.
- No tab opens by itself. What asks for one is kept: a picked guide, Polestar's list of steps, a step of RestedXP that needs its window, a new quest. After the fight one of them happens, once. The last one counts, but what the player did goes before what happened by itself. DaylightUI often draws the credit of the last kill just after the fight. So for one second after such an opening, news only lights the dot on Quests and does not open it.
- After a login or `/reload` in a fight the tabs come when it ends. Until then the guide is whole and the quest list is in its own place. The looks go on at once: they were chosen before the fight. Zygor's waits, because Zygor has to draw its window for it. A companion's place waits too, because it moves a frame.

**Updates go on in a fight, on whichever tab is open.**

- The guide draws its steps and DaylightUI draws its quest list. We never delay, hide or swallow that.
- Our upkeep goes on too. If the guide shows its parts again while Quests is up, they go out of sight again and the list stays in place. If the guide's window goes away, the list goes home at once, so its numbers can still be seen; if one of the frames for that is protected, it goes after the fight. If the window comes back, so does the list.
- Upkeep touches no protected frame in a fight. Such a frame is left as it is and put right when the fight ends.
- Each tab has a dot for something new on it. It shows in a fight too. Quest progress puts it on the tab that is not open: on Quests while Guide is open, and on Guide while Quests is open, since the guide counts the same kills and items. A new quest puts it on Quests. Another step of Polestar puts it on Guide.

**Ours or theirs, never both.** One file, `Core/Rivals.lua`, has a list of AddOns that do the same work: DaylightPolestar, DaylightSPF, ZygorForgeSkin, XpieUI_Zygor and KstyleUI_Skins. If one of them runs at login, Guide Tandem does nothing at all: no look, no tabs, no hook. One line on its page and one in chat name all of them that run, so one reload is enough. No other file knows of them.

- **DaylightAddonSkins** skins dozens of AddOns that have nothing to do with guides. So it only keeps us off the guide or companion that it has a part for (Polestar, RestedXP, Shortest Path Forever), while DaylightUI's Skins module and that part are on. All else of ours goes on. Its own module must be on as well: DaylightUI keeps a plugin's module off when the versions do not fit, and then it skins nothing and its settings cannot be read. Two public calls of DaylightUI tell all that (`IsModuleEnabled`, `GetSetting`). It is in our `OptionalDeps`, so its module starts before ours looks. The line on the page names that part as well. It has no part for Guidelime and Zygor.
- DaylightSPF is on the list whole: it can put its journey on the quest list and RestedXP's V2 window on the tracker at any time.
- The answer holds until a reload, because what the other AddOn did to the windows does too.
- **One check that names nobody stays:** a Polestar or RestedXP window that somebody moved into another frame gets no tabs. A Zygor style that comes from anywhere else is taken as the player's own new one.

**A companion** is an AddOn that is no guide but stands beside one, such as Shortest Path Forever with its journey. An adapter with `companion = true` never has the tabs and does not count as a guide. Its switches work without one too (ADR-0123). It may have a look, and a part `place` with a switch and a guard of its own. The core never sets a place in a fight: not for a switch, a login or an AddOn that comes late, and not to put it back after an error. `Dock.Stand()` tells it where the guide's window is, which edge is free and how far to stay away; `Dock.StandByList()` tells the same of the quest list, for when there is no such window; `Dock.OnMoved(fn)` tells when to ask again. The adapter for Shortest Path Forever is `Guides/ShortestPath.lua`. Its look waits for the end of a fight as well, because fonts change the heights of its lines.

**One more internal** of DaylightUI: `Tracker.ReportRows`, for the dots and the number of quests while the list keeps its height in a fight. Without it they come when the height changes, at the latest after the fight.

## Consequences

- One rule for the player, whatever the game protects.
- Gone from the code: switching tabs in a fight, the tab that "waits" with its words, the list that comes "late", a guide taken over in a fight, Zygor's own wait for the end of a fight, and all questions about other AddOns in the adapters.
- A player who opens the wrong tab before a fight has to live with it until the end. The dot tells of news on the other one.
- A step of RestedXP that sets a new home or takes the player back from the spirit healer waits, if it comes in a fight while Quests is up.
- A player with DaylightAddonSkins has its parts for Polestar and RestedXP on by default. They have to turn off the one for their guide, or that AddOn, before Guide Tandem does anything with that guide.
- An AddOn of this kind that is not on the list is only noticed when it moves a window into a frame of its own.
- Whether the game protects a guide's window or the quest list can only be seen in the game. The specs prove both answers with our fakes.

## Alternatives considered

- **Keep switching when the game allows it.** The owner decided against it. It also needs each frame to be asked before each step.
- **Open the tab that was clicked in the fight after it.** The player may have forgotten the click by then.
- **Keep the look and drop only the tabs beside another style AddOn.** That needs code for each of them, and two AddOns still work on one window.
- **Stay away from DaylightAddonSkins always.** Many players have it for other AddOns.
- **Say nothing in chat.** Then Guide Tandem would look broken to a player who does not open its page.
