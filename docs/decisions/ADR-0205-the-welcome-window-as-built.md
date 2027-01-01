# ADR-0205: The welcome window as built

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Agent
- **Related:** adds to [ADR-0198](ADR-0198-one-window-for-welcome-news-and-overlaps.md); amends [ADR-0022](ADR-0022-lightning-bug-replaces-buggrabber.md) (the reload) and [ADR-0124](ADR-0124-a-question-which-plugin-to-use.md) (which guide); plan: [welcome-and-overlaps.md](../plan/welcome-and-overlaps.md)

## Context

ADR-0198 fixed what the window does. The build settled what it left open.

## Decision

- **Files:** `Welcome/Window.lua` and `Words.lua` are generated into all four AddOns. `Kit.lua`, the look, is a generated file of its own for the three plugins of DaylightUI. Lightning Bug uses its own look. `Offer.lua` is written by hand in each AddOn.
- **Settings that are not ours:** `Welcome/Overlaps.lua` in Lustre is one of the few files that may write them. Only in the player's click, through `me.SetSetting`, and with the old value kept.
- **The reload:** the game refuses `C_UI.Reload` from an AddOn. The window reloads through the game's secure button, in the player's click. `/lbug replace` and the button in Lightning Bug's own window ask for `/reload` in chat.
- **Guide Tandem:** first the question which guide, then one row for all rival plugins, so that one reload is enough. `Ask.lua` is gone.
- **"Not now" on the question which guide is remembered.** Later logins say one line in chat. Before, the question came back at every login.
- **Lightning Bug's chat line about BugGrabber stays away** while the window is still going to ask.
- **Cards without a picture** have no empty picture area.

## Consequences

- An answer that turns a whole AddOn off can't be taken back in our window after the reload. The row says that the AddOn list turns it on again.
- The fishing scene asks only after the player has changed one of its settings, because our scenes are on from the start.
- Thanks for a buff and Flights are not in the welcome yet. They come in once they have passed their test in the game.
- The 27 pictures are missing and the news is empty. No release workflow runs the release check yet.
- Nothing was seen in the game yet. The reload in one click matters most there.

## Alternatives considered

- **The look in each `Offer.lua`.** The same code would be kept by hand three times.
- **A row for each rival plugin.** More clicks, and maybe more than one reload.
