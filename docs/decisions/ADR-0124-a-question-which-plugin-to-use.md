# ADR-0124: A question which plugin to use when another one does the same work

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (ask which plugin the player wants, one question and not one for each feature); agent (when it asks, what each answer does, how it turns the others off and reloads; reversible)
- **Related:** amends [ADR-0122](ADR-0122-tandem-locked-in-a-fight-and-alone-on-the-windows.md); [ADR-0123](ADR-0123-guide-tandem-one-guide-and-shortest-path-forever-apart.md), ADR-0016, ADR-0117

## Context

Beside another AddOn that does the same work, Guide Tandem did nothing (ADR-0122). One line in chat and one on its page said which AddOn to turn off. The player had to find the AddOn list, turn it off and reload.

The owner: "If you look at Glowey's or Daylight Autoloot, you can see they check for overlapping features at login and present a dialog to choose which you want to use per feature. In our case, we should just ask which Plugin the user wants to use, Tandem or DaylightSPF, etc."

What we read in Blizzard's source and in DaylightUI 3.4 for this:

- `C_AddOns.DisableAddOn(name, character)` turns an AddOn off for everyone when there is no character. The game's own AddOn list names a character by `UnitGUID("player")`. It calls `C_AddOns.SaveAddOns()` when it closes, and then reloads.
- An AddOn cannot reload the game on this client. `C_UI.Reload` is refused, in a click too. The slash command `/reload` works from a button of the game's secure kind (`SecureActionButtonTemplate`), in the player's own click. DaylightUI's own question box does it that way.
- Addon Skins saves its switch for each AddOn with `DaylightUI:Set`. These settings are in the DaylightUI profile. The plugin call `me.SetSetting` does not find them, because Addon Skins draws the switches itself.

## Decision

**Guide Tandem asks "Which plugin do you want to use?"** in a small window of ours. One question names everything that is in the way and what each one changes. It stands aside as before until the player has answered.

| Answer | What happens |
| --- | --- |
| Guide Tandem | The others are turned off for this character and the game reloads, in the one click. The window says all of that before the click |
| The others, by name | Kept for this character (`GuideTandemCharDB.theirs`). No question and no line in chat after that. Guide Tandem stays away |
| Not now, or Escape | Nothing changes. One line in chat. It asks again at the next login |

- **Addon Skins is never turned off.** Only its switch for our guide or for Shortest Path Forever is, with the call that its own page uses. The window says that this counts for all characters with this DaylightUI profile.
- **No button that does not do what it says.** Without `DaylightUI:Set`, or when the game hides the character's GUID, there is no Guide Tandem button. The window says what to turn off and where.
- **We check that it worked.** If one of them is still on, there is no reload, and chat says which one to turn off by hand.
- **The answer is for the plugins it was given for.** Another one that comes later is asked about. When one is gone, its answer is forgotten.
- **A part of Addon Skins is asked about once its guide is the one we work with.** So a player with two guides picks the guide first, if nothing else is in the way.
- **The page** keeps its line and has a button "Use Guide Tandem instead". It opens the question again. It cannot reload by itself, because the rows on DaylightUI's page are not secure buttons.

**When it shows:** outside a fight, four seconds after the loading screen, and not while one of these is up: DaylightUI's setup guide, tour or question boxes; the window about overlaps, the news or the choice of a price source of Daylight Autoloot; the window about overlaps of Glowey's plugins, or what they announce in the table they share. We look for those once a second while there is a question, so ours can stay for up to a second after one of them opens. Escape goes to theirs then. It comes before the question which guide to use, and only one of the two shows.

**One window for both questions.** `Ask.lua` draws what `Rivals.Question()` or `Guides.Question()` gives it.

**Where it stands.** In the layer `FULLSCREEN`, in front of what is there. DaylightUI's options are in `DIALOG`, and the page there opens the question.

**The reload** is a secure button over ours. Nobody can see it, so it is there only while the mouse is on our button. Else it could lie over a window that covers ours, and a click there would reload the game. A frame that a protected one is anchored to is protected too, so it lets go of our window before a fight locks both. If only our own button hears the click, the others are turned off and chat asks for `/reload`.

## Consequences

- A player with Daylight Polestar or Daylight SPF gets Guide Tandem to work with one click.
- We change other AddOns now: whether they are on, and one kind of setting of Addon Skins. Only the player's click does it.
- Turning a plugin on again is up to the player, in the AddOn list or on the page of Addon Skins. Then the question comes again.
- `DaylightUI:Set` and the names of the windows we wait for are in no public API. Without the first there is no button. If a name changes, our window and that one can be up together. The same goes for a window that we do not know.
- A player with two guides and Addon Skins can see two questions and two reloads.
- Nothing of this was tried in the game. The quick test starts with it.

## Alternatives considered

- **A question for each feature**, as those plugins do. The owner wants one. Two AddOns on one window is also what ADR-0122 rules out.
- **Turn the others off without asking.** They are the player's.
- **Turn them off for all characters.** Another character may use them.
- **The game's `StaticPopup`.** What we write there can taint the game's own popups (ADR-0123).
- **Tell the player to type `/reload`.** It works, but the click can do it.
