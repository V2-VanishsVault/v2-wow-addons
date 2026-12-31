# Lightning Bug

An error catcher for World of Warcraft: Forever. When an AddOn raises a Lua error, a small glowing bug appears instead of a pop-up. Click it to see every error, grouped by kind, with the AddOn to blame, what the error means in plain words, and a report you can copy for the AddOn's author.

Lightning Bug replaces BugGrabber and BugSack. You need nothing else.

Status: early development (0.x).

## What it does

- Catches Lua errors from every AddOn, including errors raised while other AddOns load: its folder name starts with `!`, so it loads first.
- Also picks up the errors the game recorded before Lightning Bug loaded (from Blizzard's own AddOns and from AddOns that load earlier). It reads the game's own error list once, so nothing is counted twice. Their reports say "First caught by the game's own error list". It keeps up to 100 of them; warnings count only when you record warnings. An entry it is not allowed to read shows as a hidden error.
- Records blocked and forbidden actions (the game stopping an AddOn from doing something during combat), and, if you turn it on, the game's Lua warnings.
- Groups repeats into one problem with a count, so a broken AddOn that errors every frame shows up once.
- Keeps errors across `/reload` and logins: up to 250 kinds, and up to 150 new kinds per session.
- Never reads values the game keeps secret during combat; such messages show as hidden.
- Says "Lightning Bug v1.2.3 loaded. /lbug shows errors." in chat at each login and `/reload`, so you know which version runs. `/lbug loadmessage off` turns that line off ([ADR-0095](../../docs/decisions/ADR-0095-load-messages-with-the-version.md)).
- Copies and Report links swap your character and realm names, and those of every character that logged in on this account with Lightning Bug, for `<me>`.

## If you have BugGrabber

The game has one slot for an error catcher. BugGrabber loads before Lightning Bug, takes that slot and locks it, so while BugGrabber is turned on, Lightning Bug can't catch Lua errors. It still records blocked actions and, if you turn it on, Lua warnings.

When that happens:

- The bug button shows with a red "!", even with no errors (unless you set `/lbug button never`). Hover it for the reason.
- One chat line says so when you log in, right after the line with Lightning Bug's version.
- The window shows a notice with a "Turn off BugGrabber and reload" button. Click it twice: the first click asks you to confirm, and the question goes away after a few seconds.
- Or type `/lbug replace`, which does it at once.

Either way, Lightning Bug turns off BugGrabber, and BugSack if you have it, for every character, saves your AddOn list and reloads. The game may not let an AddOn reload the UI. If nothing happens, type `/reload`: the AddOn list is already saved, and until you reload, the notice, the button and `/lbug status` ask for `/reload` instead of offering the fix again. To go back, turn BugGrabber on again in the AddOn list.

If BugGrabber comes as a copy inside another AddOn, or another AddOn locks the slot, Lightning Bug can't tell which AddOn it is. It explains in the window and in `/lbug status`, and turns nothing off: that choice is yours.

Lightning Bug never reads BugGrabber's saved errors, so errors BugGrabber caught stay in BugGrabber.

### When another AddOn takes over the error handler

Some AddOns that load after Lightning Bug, such as Talents Forever and Macro Vault Pro, put their own error handler in the slot. Most of them pass every error on, so Lightning Bug still catches it. Lightning Bug does not warn you in chat about this. `/lbug status`, the window and the bug's tooltip say that another AddOn took over the error handler, and once an error comes through, they say which AddOn passes errors on. To check at once, type `/lbug test`: it raises one harmless test error and tells you whether it arrived. Other AddOns that log errors, and the game's error window, see that test error too.

## The bug button

| Action | Does |
| --- | --- |
| Left-click | Open or close the window |
| Drag with the left button | Move the button (only while unlocked) |
| Right-click | Open the button's menu |

The menu has "Lock position" (ticked while the button is locked and cannot be dragged), "Show minimap button" (see below), "Open errors", "Clear all" (the same as the window's) and "Hide button". After "Hide button", type `/lbug button errors` to bring it back. The button starts unlocked. `/lbug lock` and `/lbug unlock` do the same as the checkbox. The tooltip says "Drag to move" while the button is unlocked. If the game's menu is not available, a right-click locks and unlocks the button instead, and chat says so once.

In its default setting (`/lbug button errors`) the button shows once an error is caught this session. Clear all hides it until the next error. The button glows while there are errors you haven't looked at. A red "!" means another AddOn stops Lightning Bug from catching Lua errors (see above).

## In a broker display

If you use a broker display, an AddOn that draws a bar of small entries such as XIV_Databar Continued, Titan Panel or ChocolateBar, it can show a "Lightning Bug" entry with the bug icon and the number of errors caught since login or your last Clear all ("0", "1 error", "3 errors"). Left-click it to open or close the window; right-click it for the bug button's menu. Hover it for the count. Lightning Bug carries the small libraries this needs (LibStub, CallbackHandler-1.0, LibDataBroker-1.1), so you need no other AddOn for it. To hide the entry, use your display's own options ([ADR-0100](../../docs/decisions/ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md)).

## The minimap button

Lightning Bug also puts the bug on the minimap's rim, at the bottom (270 degrees), so it stays clear of the game's own buttons. Left-click it to open or close the window; right-click it for the bug button's menu; hover it for the count. Drag it around the rim to move it. It is drawn by LibDBIcon-1.0, the library most AddOns use for this, so minimap button collector AddOns find it ([ADR-0102](../../docs/decisions/ADR-0102-lightning-bug-gets-a-minimap-button.md)).

Untick "Show minimap button" in the bug's menu, or type `/lbug minimap hide`, to hide it; `/lbug minimap show` brings it back. If you hide both the bug button and the minimap button, chat says how to get either back, and so do `/lbug help` and `/lbug status`. `/lbug` always opens the window.

## The window

Click the bug, or type `/lbug`, to open the window. Close it with the X at the top right (hover it for a "Close" tooltip), or with `/lbug` again. At the bottom right, Copy puts a finished report in the box and selects it, so you can press Command+C on a Mac or Ctrl+C elsewhere (the hint under the report says which). See "Copy a report" below. Press Escape to close the window; during combat, Escape closes it only while the report box has the cursor (after Copy, say), and otherwise goes to the game. Full / short switches the report between its full and short forms. At the bottom left, Session / all switches between this session's errors and every stored one, and Clear all forgets every stored error and hides the bug button until the next one (unless you set `/lbug button always`).

**The tiles.** Across the top you see since when the session runs, how many problems there are, how often they were seen, how many are errors, blocked actions and warnings, and whether Lightning Bug is catching. Point at a tile to read more. Click Errors, Blocked or Warnings to see only that kind; click again to see all. These three have a red, an orange and a gold edge, which gets thicker while you see only that kind. The line under the list says how many the filter hides, and how many of those are new. Five more tiles tell about the problem you picked: the AddOn, the file and line, how often, and when first and last.

**Copy a report.** The row "Copy as" picks what you copy, and copies at once. Lightning Bug remembers the last one ([ADR-0146](../../docs/decisions/ADR-0146-lightning-bug-sounds-again-and-copies-finished-reports.md)).

- **GitHub:** Markdown for an issue, with a table, the message, the folded stack and a place for what you were doing.
- **Discord:** a short version that fits in one message.
- **Plain text:** for a comment or an email. Full / short decides how much.

"With locals" shows when the error's local variables were kept. It puts them in the copy for that one error. They can hold names and chat text, so look before you post. After you copy, the box shows the report again.

**Report a bug in our AddOns.** Report, left of Copy, shows only for errors from Lustre, Guide Tandem or Lightning Bug itself. It does not show for a library that another AddOn carries in its own folder: report those to that AddOn's author. Click Report and the box holds a link instead of the report. Press Ctrl+C (Command+C on a Mac), paste the link into your browser's address bar, and GitHub opens our bug form with the AddOn, its version, your game build and the error already filled in. Check the form, add your steps and submit; you need a GitHub account. Nothing is sent from the game. The link holds the same report as a copy for GitHub, but never the error's local values, and character and realm names in it are replaced with `<me>`. AddOns cannot copy to your clipboard or open a browser themselves, which is why it takes the copy and paste. Selecting a problem, Full / short or Copy brings the report back. There is no Close button at the bottom.

**With DaylightUI.** If you use DaylightUI (3.4, or any version whose API is 1.18 or later), the window takes its look and follows your theme, accent (gradients included) and font. Without it, or when DaylightUI is the AddOn that broke, the window is plain and works the same; `/lbug status` says so when DaylightUI is there but could not be used ([ADR-0105](../../docs/decisions/ADR-0105-lightning-bugs-window-takes-daylightuis-look.md)). Lightning Bug does not need DaylightUI and is not one of its plugins.

## Slash commands

| Command | Does |
| --- | --- |
| `/lbug` or `/lightningbug` | Open or close the window |
| `/lbug about` | Opens the window on its About page, which says what Lightning Bug does. The button "About" at the top of the window does the same |
| `/lbug status` | Whether it is catching errors itself, through another AddOn that passes them on, is blocked (and by what), or another AddOn took over the error handler; then what the last sound did, this session's counts, and how many errors it read from the game's own error list |
| `/lbug test` | Raise one harmless test error, and say whether it reached Lightning Bug |
| `/lbug replace` | When BugGrabber blocks Lightning Bug: turn off BugGrabber and BugSack for every character, and reload |
| `/lbug lock`, `/lbug unlock`, `/lbug reset` | Lock, unlock or re-place the button |
| `/lbug minimap show`, `hide`, `lock`, `unlock` or `reset` | Show, hide, lock, unlock or re-place the minimap button; `/lbug minimap` alone says its state |
| `/lbug clear` | Forget every stored error (as Clear all) |
| `/lbug button always`, `errors` or `never` | When the button shows: always, once an error is caught since login or the last Clear all (the default), or never |
| `/lbug sound buzz`, `game` or `none` | The sound when an error or a blocked action turns up for the first time since login or `/reload`. It plays even when the bug button is hidden |
| `/lbug sound test` | Play that sound now, and say what the game did |
| `/lbug locals on` or `off` | Keep each error's local variables (off by default: they can hold names and chat text) |
| `/lbug chain on` or `off` | Pass errors on to the game's own error handler (on by default) |
| `/lbug blocked`, `warnings` or `chat` with `on` or `off` | Record blocked actions, record Lua warnings, print a chat line for each new error |
| `/lbug loadmessage on` or `off` | Print "Lightning Bug v1.2.3 loaded." in chat at each login and `/reload` (on by default) |

## License

Lightning Bug is © 2026 DreamScape Visionery, LLC, **All Rights Reserved**. It is free to use in the game. You may not share it or parts of it, or use its code or pictures elsewhere, without permission. The [LICENSE](LICENSE) file has the exact words. The libraries in `Libs/` keep their own licenses: LibStub (public domain), CallbackHandler-1.0 (BSD-style), LibDataBroker-1.1 (no license stated upstream) and LibDBIcon-1.0 (its project pages say "Ace3 Style BSD", its own `.toc` says "All Rights Reserved"; see its `NOTICE.md`); see the files beside each and [THIRD-PARTY.md](../../docs/THIRD-PARTY.md).
