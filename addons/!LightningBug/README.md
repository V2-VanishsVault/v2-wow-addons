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

In its default setting (`/lbug button errors`) the button shows once an error is caught this session. Clear all hides it until the next error. The button glows while there are errors you haven't looked at. The glow is steady instead of pulsing when motion is turned off in DaylightUI. A red "!" means another AddOn stops Lightning Bug from catching Lua errors (see above).

## In a broker display

If you use a broker display, an AddOn that draws a bar of small entries such as XIV_Databar Continued, Titan Panel or ChocolateBar, it can show a "Lightning Bug" entry with the bug icon and the number of errors caught since login or your last Clear all ("0", "1 error", "3 errors"). Left-click it to open or close the window; right-click it for the bug button's menu. Hover it for the count. Lightning Bug carries the small libraries this needs (LibStub, CallbackHandler-1.0, LibDataBroker-1.1), so you need no other AddOn for it. To hide the entry, use your display's own options ([ADR-0100](../../docs/decisions/ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md)).

## The minimap button

Lightning Bug also puts the bug on the minimap's rim, at the bottom (270 degrees), so it stays clear of the game's own buttons. Left-click it to open or close the window; right-click it for the bug button's menu; hover it for the count. Drag it around the rim to move it. It is drawn by LibDBIcon-1.0, the library most AddOns use for this, so minimap button collector AddOns find it ([ADR-0102](../../docs/decisions/ADR-0102-lightning-bug-gets-a-minimap-button.md)).

Untick "Show minimap button" in the bug's menu, or type `/lbug minimap hide`, to hide it; `/lbug minimap show` brings it back. If you hide both the bug button and the minimap button, chat says how to get either back, and so do `/lbug help` and `/lbug status`. `/lbug` always opens the window.

## The window

Click the bug, or type `/lbug`, to open the window. Close it with the X at the top right (hover it for a "Close" tooltip), or with `/lbug` again. At the bottom right, Copy opens a finished report and selects it, so you can press Command+C on a Mac or Ctrl+C elsewhere (the hint under the report says which). See "Copy a report" below. Press Escape to close the copy dialog, and again to close the window; during combat, Escape closes it only while the report box has the cursor (after Copy, say), and otherwise goes to the game. The tabs under the title open its pages: Bugs, Blocks, Globals, CVars, Performance and Settings. Drag the bottom right corner to change the size; right-click it for the first size and place. Right-click the top of the window to put it back in the middle with its size kept. At the bottom left, Session / all switches between this session's errors and every stored one, and Clear all, clicked twice within 3 seconds, forgets every stored error that is not pinned and hides the bug button until the next one (unless you set `/lbug button always`).

**The tiles.** Across the top you see since when the session runs, how many problems there are, how often they were seen, how many are errors, blocked actions and warnings, and whether Lightning Bug is catching. Point at a tile to read more. Click Errors, Blocked or Warnings to see only that kind; click again to see all. These three have a red, an orange and a gold edge, which gets thicker while you see only that kind. The line under the list says how many the filter hides, and how many of those are new. Five more tiles tell about the problem you picked: the AddOn, the file and line, how often, and when first and last.

**The list.** The errors stand in groups, one for each AddOn. Click a heading to fold it. Type in the search box to find an AddOn, a file or a word of the message; Up, Down, Tab and Enter work there too. Pin keeps an error at the top, and Clear all leaves it. Ignore stops the sound, the button and the count for one error, for one error until its AddOn is updated, or for everything from an AddOn. Ignored errors are still counted: "Show ignored" under the list brings them back.

**The four tabs of an error.** Stack is the way to the error, with the AddOn's own lines bright. Locals are its local variables, when you keep them. Context says the versions, the zone, whether you were in a fight, how long after login, and which other AddOns were involved. Report is the finished report. Write there what you were doing, and it goes into the copy.

**Blocks.** This page lists what the game refused to do for an AddOn, most of all in a fight. Once in a while is harmless. Click a line for the details; "Copy the list" makes a table for the author.

**Globals.** AddOns share one space for names, and each name an AddOn puts there is a global. This page lists them by AddOn. A name here is not an error, but a short or common one, such as `i` or `frame`, can overwrite that of another AddOn. Mostly the author forgot the word `local`, so those stand first, with a gold edge. "Show expected names" adds the ones that belong there, such as slash commands and frames. "Copy the list" makes a table for the author. The game says only who wrote a name last. Lightning Bug looks once when you first open the page, never in a fight, and again when you press "Look again".

**CVars.** These are the game's own settings; most of them have no switch in the game's options. The page shows those that differ from the default, or all. Search finds a setting by its name or by the game's words about it; click one to read more. "Copy the reset line" gives you the line to type in chat that puts a setting back. It shows only when the setting differs and the line is sure to be right. Lightning Bug itself never changes a setting. Settings whose name sounds like an account, a realm, a character or a password are never read, and the line at the bottom says how many.

**Performance.** This page shows the time each AddOn takes in a frame, measured by the game itself. The table lists every AddOn; point at a heading to read what its column means, and click a row to put the AddOn on the graph, up to four at once. Lightning Bug records only while this page is open, unless you turn on "Keep recording always", which also records in a fight. "Measure memory" counts the memory of every AddOn. The game stands still for a moment while it counts, so it happens only when you press the button, and never in a fight. Once something was recorded, a row's tooltip compares with your last recorded session.

**Settings.** Every switch below, without typing. A setting you changed has a small round arrow after its name that puts it back. "Reset settings", clicked twice, puts all of them back; your errors and pins stay.

**Copy a report.** Copy opens the report of any error, selected for the copy keys. On the left you see which AddOn it is about, and where a report can go: only the places that AddOn names in its own files, such as GitHub, Discord or CurseForge. While Lightning Bug is not sure which AddOn is to blame, you pick it there. Click a place, and the box holds what belongs there:

- **GitHub:** a link for your browser that opens a new issue with the title and the report filled in. Check the text, then submit; you need a GitHub account. If the page opens empty, go back and copy the report instead. "Known already?" gives a link that searches for the same error first.
- **Discord:** a short version that fits in one message.
- **CurseForge, Wago, WoWInterface, a website or an email:** plain text.
- **Just the text:** as GitHub Markdown, for Discord or as plain text. Lightning Bug remembers the last one ([ADR-0146](../../docs/decisions/ADR-0146-lightning-bug-sounds-again-and-copies-finished-reports.md)).

"Copy the address" puts the place's address in the box. "With locals" shows at "Just the text" when the error's local variables were kept, and puts them in the copy for that one error. They can hold names and chat text, so look before you post. No link and no Discord copy has them.

Lightning Bug sends nothing and opens nothing. AddOns cannot copy to your clipboard or open a browser, which is why it takes the copy and paste. Your character and realm names are replaced with `<me>`.

**Report.** The Report button opens the same dialog on the best place. For Lustre, Guide Tandem, Sundry and Lightning Bug itself that is our bug form, already filled in with the AddOn, its version and your game build.

**With DaylightUI.** If you use DaylightUI (3.4, or any version whose API is 1.18 or later), the window takes its look and follows your theme, accent (gradients included) and font. Without it, or when DaylightUI is the AddOn that broke, the window is plain and works the same; `/lbug status` says so when DaylightUI is there but could not be used ([ADR-0105](../../docs/decisions/ADR-0105-lightning-bugs-window-takes-daylightuis-look.md)). Lightning Bug does not need DaylightUI and is not one of its plugins.

## Slash commands

| Command | Does |
| --- | --- |
| `/lbug` or `/lightningbug` | Open or close the window |
| `/lbug bugs`, `blocks`, `globals`, `cvars`, `performance` or `settings` | Open the window on that page |
| `/lbug about` | Opens the window on its About page, which says what Lightning Bug does. The button "About" at the top of the window does the same |
| `/lbug status` | Whether it is catching errors itself, through another AddOn that passes them on, is blocked (and by what), or another AddOn took over the error handler; then what the last sound did, this session's counts, and how many errors it read from the game's own error list |
| `/lbug test` | Raise one harmless test error, and say whether it reached Lightning Bug |
| `/lbug replace` | When BugGrabber blocks Lightning Bug: turn off BugGrabber and BugSack for every character. Then type `/reload` |
| `/lbug welcome`, `/lbug news`, `/lbug overlaps` | Open the window with the welcome, what is new, or the AddOns that do the same work |
| `/lbug lock`, `/lbug unlock`, `/lbug reset` | Lock, unlock or re-place the button |
| `/lbug minimap show`, `hide`, `lock`, `unlock` or `reset` | Show, hide, lock, unlock or re-place the minimap button; `/lbug minimap` alone says its state |
| `/lbug clear` | Forget every stored error that is not pinned (as Clear all) |
| `/lbug group on` or `off` | Group the list by AddOn (on by default) |
| `/lbug button always`, `errors` or `never` | When the button shows: always, once an error is caught since login or the last Clear all (the default), or never |
| `/lbug sound buzz`, `game` or `none` | The sound when an error or a blocked action turns up for the first time since login or `/reload`. It plays even when the bug button is hidden |
| `/lbug sound test` | Play that sound now, and say what the game did |
| `/lbug locals on` or `off` | Keep each error's local variables (off by default: they can hold names and chat text) |
| `/lbug chain on` or `off` | Pass errors on to the game's own error handler (on by default) |
| `/lbug blocked`, `warnings` or `chat` with `on` or `off` | Record blocked actions, record Lua warnings, print a chat line for each new error |
| `/lbug perf off`, `window` or `always` | Record what AddOns cost: never, while the Performance page is open (the default), or always |
| `/lbug loadmessage on` or `off` | Print "Lightning Bug v1.2.3 loaded." in chat at each login and `/reload` (on by default) |

## For authors

Players can copy a finished report for your AddOn and see where you want it. Lightning Bug reads the fields many AddOns already have in their `.toc`: `X-Github`, `X-Website`, `X-Discord`, `X-Curse-Project-ID`, `X-Wago-ID`, `X-WoWI-ID` and `X-eMail`. Three more are only for reports. They go before the others, and you need none of them:

```text
## X-LightningBug-Report: https://github.com/your-name/your-addon
## X-LightningBug-Discord: https://discord.gg/your-invite
## X-LightningBug-Note: Please say which profile you use.
```

- **`X-LightningBug-Report`** is where you want reports. For a GitHub repository the player gets a link that opens a new issue with the title and the report filled in. Any other address of a website works too; an `http` one is given out as `https`.
- **`X-LightningBug-Discord`** is the invite to use for bugs. An address that is not Discord's own shows as a website.
- **`X-LightningBug-Note`** is one sentence, at most 200 letters, that the player reads before copying.

An address may have at most 200 characters. A module with none of these fields takes those of the AddOn in its `Group` field, else of the first AddOn it depends on, libraries left out. Your AddOn needs no code for this and no dependency on Lightning Bug. These three names will keep working.

## License

Lightning Bug is © 2026 DreamScape Visionery, LLC, **All Rights Reserved**. It is free to use in the game. You may not share it or parts of it, or use its code or pictures elsewhere, without permission. The [LICENSE](LICENSE) file has the exact words. The libraries in `Libs/` keep their own licenses: LibStub (public domain), CallbackHandler-1.0 (BSD-style), LibDataBroker-1.1 (no license stated upstream) and LibDBIcon-1.0 (its project pages say "Ace3 Style BSD", its own `.toc` says "All Rights Reserved"; see its `NOTICE.md`); see the files beside each and [THIRD-PARTY.md](../../docs/THIRD-PARTY.md).
