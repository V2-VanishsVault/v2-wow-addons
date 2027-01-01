# In-game smoke tests

Some things only the game can show: how frames look, taint, combat lockdown, real secret values, load order and SavedVariables. Agents cannot start the game (the sandbox blocks it), so the owner runs a short session in game, and agents write the checklist beforehand and read the results afterwards ([ADR-0017](../decisions/ADR-0017-testing-and-verification-strategy.md)).

Agents: the `in-game-smoke-test` skill writes checklists from the template below and reads the results back.

## Set up once

The game is installed at `/Volumes/FTL/Gaming/World of Warcraft/_forever_`, on the FTL drive, which must be mounted.

Link this checkout's AddOns into the game, so `/reload` loads what is on disk. In fish, from the repository root:

```fish
bun run dev:link --addons "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
```

Or set the folder once and leave out `--addons` from then on (`-U` keeps it across fish sessions):

```fish
set -Ux WOW_ADDONS "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
bun run dev:link
```

- The owner runs this, not an agent: it writes outside the repository.
- It replaces links that point somewhere else, such as an older checkout. Links of AddOns that are not in this repository stay: remove those by hand.
- The game loads whatever branch is checked out. Note the branch and commit at the top of the results: `git rev-parse --abbrev-ref HEAD; and git rev-parse --short HEAD`.
- `bun run dev:unlink` removes the links again. A real folder of the same name in `AddOns` is never touched.

## Run a session

1. Start the game, or `/reload` if it is running. Log in to the character the checklist names.
2. **Load check.** No glowing Lightning Bug button, no error in chat. At the character select screen, the AddOns list shows our AddOns enabled and not "out of date".
3. **The checklist.** Do each step and note pass or fail, with a few words on anything odd.
4. **Combat pass,** when the checklist asks for one: fight an easy hostile mob (a low-level hostile creature, grey or green to your level, that you can fight for a while and that won't kill you; disengage or let it die and pull another) and repeat the steps in combat. Forever has no usable training dummies. When a step needs a long fight, keep fighting the same mob, or pull another when it dies. Watch for "Interface action failed because of an AddOn" and for the bug button lighting up.
5. **Restricted content pass,** when secret values are involved: repeat inside a dungeon or raid, where combat data becomes secret.
6. **Taint log,** only when taint is suspected: `/console taintLog 1`, then `/reload` and repeat the steps. Turn it off afterwards with `/console taintLog 0`; the log grows fast.
7. **Finish with `/reload`.** The game writes SavedVariables only on `/reload` and logout, so this is what makes the results readable.
8. Tell the agent the session is done, with your pass or fail per step.

## Where results land

| What | Where | Who reads it |
| --- | --- | --- |
| Lua errors, blocked and forbidden actions, Lua warnings | `LightningBugDB`, in `WTF/Account/<account folder>/SavedVariables/!LightningBug.lua` under the game folder | The agent, through the `in-game-smoke-test` skill |
| `.toc` and XML load problems | `Logs/FrameXML.log` under the game folder | The agent |
| Taint events, when `taintLog` is on | `Logs/taint.log` under the game folder | The agent |
| Pass or fail per step | Your reply in chat | The agent, who records it in [`../WORKLOG.md`](../WORKLOG.md) and in the table at the end of this page |

**Privacy:** the account folder name, realm names and character names never appear in commands, output, docs or commits. Agents reach the SavedVariables file through a shell glob, so the folder name is never typed or printed. `LightningBugDB` itself never stores account names ([ADR-0014](../decisions/ADR-0014-lightning-bug-architecture.md)).

## Checklist template

Copy this for each feature. Keep it to 5 to 15 steps, each with the exact action and the result to expect.

```markdown
### <Feature> (<AddOn>)

- Branch and commit: <branch> @ <short commit>
- Setup: <AddOns enabled, character, where to stand, settings to change first>

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | `/reload` | No glowing bug button, no chat errors | |
| 2 | <action or slash command> | <what you should see> | |
| 3 | <...> | <...> | |
| 4 | Fight an easy hostile mob and repeat steps 2 to 3 | Same results; no "Interface action failed" | |
| 5 | `/reload` | Settings kept; still no errors | |

Notes: <anything odd, even when every step passed>
```

## Checklists

To run every checklist in one go, in an order that keeps restarts and AddOn changes to a minimum, follow [in-game-test-run.md](in-game-test-run.md). It cites each step's checklist, so results still land here.

Each feature with a checklist that will be re-run gets a section here, and a row in this table. "Last passed" is the date and commit of the last full pass.

The "Do" column holds only what to do: copy a command from it exactly as shown, without the text around it. Step numbers have gaps where a step was about something this repository does not hold; other pages cite steps by number, so they are not renumbered.

| Feature | AddOn | Checklist | Last passed |
| --- | --- | --- | --- |
| First load of the four AddOns | All | [First load](#first-load-all-four-addons) | Not run yet |
| BugGrabber blocked, turned off, back-fill | Lightning Bug | [Lightning Bug replaces BugGrabber](#lightning-bug-replaces-buggrabber-lightning-bug) | Not run yet |
| Another AddOn's wrapper in the error handler slot, `/lbug test` | Lightning Bug | [Another AddOn holds the error handler](#another-addon-holds-the-error-handler-lightning-bug) | Not run yet |
| The Report link and Clear all | Lightning Bug | [Report link and Clear all](#report-link-and-clear-all-lightning-bug) | Not run yet |
| The chat line with the version at login and after `/reload`, `/lbug loadmessage`, its order before the blocked line | Lightning Bug | [Load line with the version](#load-line-with-the-version-lightning-bug) | Not run yet |
| The bug button's right-click menu, dragging only while unlocked, the tooltip, the menu and the move in combat | Lightning Bug | [Lightning Bug button menu](#lightning-bug-button-menu-lightning-bug) | Not run yet |
| The window: Copy selecting all of the report, Escape closing the window, Escape in combat | Lightning Bug | [Lightning Bug window, Copy and Escape](#lightning-bug-window-copy-and-escape-lightning-bug) | Not run yet |
| The entry in a broker display | Lightning Bug | [Lightning Bug broker entry](#lightning-bug-broker-entry-lightning-bug) | Not run yet |
| The minimap button | Lightning Bug | [Lightning Bug minimap button](#lightning-bug-minimap-button-lightning-bug) | Not run yet |
| Lustre: bar textures, 3D looks on the bars, gradient palettes, the Color page, the Textures page, the Borders and Portraits pages with their looks and animated circles, the Arrows page, animations, glows and the color picker's swatches; Lightning Bug's window in DaylightUI's look, and plain without it | Lustre, Lightning Bug | [Lustre and Lightning Bug with DaylightUI](#lustre-and-lightning-bug-with-daylightui-lustre-lightning-bug) | Not run yet |
| Guide Tandem: one guide at a time in DaylightUI's look, the guide and the quests as two tabs, the lock in combat | Guide Tandem | [Guide Tandem](#guide-tandem-guide-tandem) | Not run yet |

### First load (all four AddOns)

- Branch and commit: `main`, or the branch the agent names.
- Setup: `bun run dev:link` once (see "Set up once"). Enable DaylightUI, Lustre, Lustre Circles, Lustre Postcards, Guide Tandem, Sundry and Lightning Bug. Turn BugGrabber and BugSack off first, if they are installed; the next checklist covers them.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | `/reload` | No chat errors. No bug button (no errors yet). The AddOn list shows the four AddOns and the packs Lustre Circles and Lustre Postcards, not out of date, each with its icon | |
| 2 | `/lbug status` | "catching errors itself" and session 1 or higher | |
| 3 | `/run error("lightning bug test")` | The bug button fades in near the top right, glows and pulses, and plays a sound. Note which sound: the buzz, or the game's raid-warning sound | |
| 4 | Click the bug | The window opens: one problem, the plain-words line, the AddOn and place, the report below. The glow stops | |
| 5 | Click Copy: the dialog "Copy the report" opens with the text selected. Press Ctrl+C (Command+C on a Mac), paste into the chat box (don't send) | The report text pastes, with `\|` shown as typed | |
| 6 | Drag the bug somewhere else, right-click it and tick "Lock position", try to drag again | It moves, then says "button locked" and no longer moves (since ADR-0097; the [Lightning Bug button menu](#lightning-bug-button-menu-lightning-bug) checklist covers the menu) | |
| 9 | Fight an easy hostile mob; during the fight, `/run error("in combat")` | The button updates; no "Interface action failed because of an AddOn" | |
| 10 | `/reload`, open the window, click "Session / all" | The bug stays where you put it, locked; both test errors are listed with their counts | |
| 11 | `/reload` once more | Done: the agent reads `LightningBugDB` | |

Notes: also report whether the bug and its glow ring look right (both PNG), and whether anything printed in chat at login.

### Lightning Bug replaces BugGrabber (Lightning Bug)

- Branch and commit: the one you test.
- Decision: ADR-0022.
- Setup: install BugGrabber and BugSack and enable them, with Lightning Bug. For steps 9 to 11, make a test AddOn folder named `!!ErrTest` whose one Lua file calls `error("errtest at load")`; its name sorts before `!LightningBug`, so it loads first.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | `/reload`. If the welcome window asks about BugGrabber after some seconds, click "Not now" and `/reload` again: while that question is open, the chat line stays away (ADR-0205) | One chat line: "BugGrabber is blocking Lightning Bug, so Lua errors aren't caught. Type /lbug replace to turn off BugGrabber and BugSack for every character, or click the bug." The bug shows with a red "!" even with no errors | |
| 2 | `/lbug status` | One line: the version, "blocked:", why, and what to do | |
| 3 | Hover the bug, then click it | The tooltip explains the block. The window shows a notice band at the top with a "Turn off BugGrabber" button. The text fits beside the button | |
| 4 | `/lbug warnings on`, then `/run TargetNearestEnemy()` near an enemy, then open the window | The blocked action is listed, and the notice still shows: blocked actions are caught even while BugGrabber blocks Lua errors | |
| 5 | Click the button once and wait about 4 seconds | The label changes to "Click again to confirm", then goes back by itself | |
| 6 | Click it twice | Chat says "turned off BugGrabber and BugSack for every character and saved the AddOn list. Type /reload to finish." The game does not reload by itself. No new problem appears, the bug does not buzz, and the notice says to type /reload, with no button. Then type `/reload` | |
| 7 | Open the AddOn list. Set its character dropdown to another character, then to "All" | BugGrabber and BugSack are off for every character | |
| 8 | `/lbug status` | "catching errors itself" | |
| 9 | Turn BugGrabber back on, `/reload`, then `/lbug replace` | It turns BugGrabber off and chat asks for /reload. The game does not reload by itself. Then type `/reload` | |
| 10 | With BugGrabber off and `!!ErrTest` enabled, `/reload` | The test error is listed once, with "First caught by the game's own error list, before Lightning Bug loaded." `/lbug status` says "1 read from the game's own error list at load." If it says the list "could not be read", AddOn code cannot read Blizzard's error frame here: report it | |
| 11 | `/run error("errtest at load")`, then open the window | A second problem appears with count 1: it comes from `/run`, not from `ErrTest.lua`, so it is a different place. The back-filled problem still shows 1: the game's own list was read once, at load, and is never read again | |
| 12 | Remove BugSack, enable BugGrabber, `/reload` | The chat line and `/lbug status` name only BugGrabber | |

Notes: report the exact chat lines. Lightning Bug no longer tries to reload the game in steps 6 and 9, so a popup about a blocked action there is a fault: report it. Remove `!!ErrTest` afterwards.

### Another AddOn holds the error handler (Lightning Bug)

- Branch and commit: the one you test.
- Decision: ADR-0038.
- Setup: BugGrabber and BugSack off. Lightning Bug enabled, with both Talents Forever and Macro Vault Pro enabled (step 5 needs both). Both load after Lightning Bug and put their own handler in the slot. Turn locals on first: `/lbug locals on`.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | `/reload` | No Lightning Bug chat line about the error handler. The old line "another AddOn replaced the error handler, so new errors may not reach Lightning Bug" must not appear | |
| 2 | `/lbug status` | The version, then "Another AddOn took over the error handler (first noticed when Forever Pixels: Macro Vault Pro and Talents Forever loaded)" (the AddOns' titles, as the AddOn list shows them, not their folder names), "Most AddOns that do this pass errors on", and the hint to type /lbug test | |
| 3 | `/lbug test` | First a line warning that the game's error window and other AddOns that log errors will see a test error. About a second later: "the test error arrived. Errors reach Lightning Bug through ...". If the game's error window is on, it shows the test error too: that is expected | |
| 4 | Open the window and select the test error | The plain-words line says it is a test error from /lbug test, not a bug. The status line under the title says "errors reach Lightning Bug through ...", in plain colour, not red | |
| 5 | Copy the test error (full). Read the first lines of its stack and its locals | The first line names Lightning Bug's `Slash.lua`, and the locals are not empty. Both AddOns pass errors on with a tail call, two in a row, and Lightning Bug adds two levels for that (ADR-0038). Report any line above Slash.lua, such as `(tail call): ?` or `[C]: ?` (the correction is too small), or a missing Slash.lua line (too big). Then turn one of the two AddOns off, `/reload`, and repeat steps 3 and 5: the same result is expected with one tail call | |
| 6 | `/run error("chain check")`, then `/lbug status` | The new problem appears. The status says "catching errors" and "through ..." | |
| 7 | Hover the bug | The tooltip says errors reach Lightning Bug through ..., in white | |
| 8 | Turn both AddOns off, `/reload`, `/lbug status` | "catching errors itself". `/lbug test` then says "the test error arrived: Lightning Bug catches errors itself" | |

Notes: report the exact names shown in steps 2 and 3. If step 3 says the error did not arrive with Talents Forever or Macro Vault Pro on, report which AddOns were enabled. Clear the test errors afterwards with `/lbug clear` if you like.

### Report link and Clear all (Lightning Bug)

- Branch and commit: the one you test.
- Decision: [ADR-0055](../decisions/ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md), and for the dialog [ADR-0200](../decisions/ADR-0200-lightning-bug-helps-with-reports-to-every-author.md).
- Setup: `/reload`. Leave `/lbug button` at its default, `errors`. Have a browser open on a computer where you can sign in to GitHub. Step 9 needs a second character on the same account.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 3 | `/lbug test`; open `/lbug` and select the test error | The buttons Ignore, Pin, Report and Copy stand beside each other and no text lies on them. The tab Report has the chips GitHub, Discord and Plain text after "Copy as" | |
| 4 | Click Report | The dialog "Copy the report" opens on GitHub, with one address, selected. The hint says Ctrl+C (Command+C on a Mac). Typing does not change it. "Just the text" shows the report, and Back closes the dialog | |
| 5 | Press Ctrl+C (Command+C on a Mac) and paste the link into the browser's address bar | GitHub opens the Bug report form with the title, version, client and Lightning Bug output filled in. Record: did the AddOn dropdown take "Lightning Bug"? Was the Lightning Bug output textarea filled? If GitHub asked you to sign in, were the fields still filled after it? Do not submit | |
| 6 | Read the pasted Lightning Bug output | No character or realm name (they show as `<me>`), no local variables, no counts or dates | |
| 7 | In Lightning Bug's window, click Clear all, then click it again within 3 seconds | The list empties and the bug button hides | |
| 8 | `/run error("after clear")` | The bug button shows again, glowing. `/lbug status` still counts every error this session | |
| 9 | Log in on a second character of the same account; `/lbug`, "Session / all", and Report a problem of one of our AddOns caught on the first character whose text names it, if there is one | The link shows `<me>`, not the first character's name | |

Notes: say how the buttons of Lightning Bug's window and the dialog look together. Report the three GitHub answers from step 5 even when the step passed.

### Load line with the version (Lightning Bug)

- Branch and commit: the one you test.
- Decision: [ADR-0095](../decisions/ADR-0095-load-messages-with-the-version.md).
- Setup: Lightning Bug enabled; BugGrabber off. In a development checkout the version is `0.0.0`; a released build says its release.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | Log in and look at chat; then `/lbug status` | Exactly one "Lightning Bug v0.0.0 loaded. /lbug shows errors." (yellow "Lightning Bug"), no other new line from it, no Lua errors. `/lbug status` prints the same version | |
| 3 | `/reload` | The same line again, once | |
| 6 | `/lbug loadmessage off`; `/reload` | Chat says "loadmessage (...): off."; after the reload no Lightning Bug line | |
| 7 | `/lbug loadmessage on`; `/lbug help`; `/reload` | `/lbug help` lists `loadmessage` among the settings; the Lightning Bug line is back after the reload | |
| 8 | Log out to the character screen and log in on another character of the same account | The line shows: the setting is account-wide | |
| 9 | Optional, only if you have BugGrabber: turn it on, restart, log in | Lightning Bug's load line first, then the BugGrabber blocked line right after it, once each. Turn BugGrabber off again (or let `/lbug replace` do it, then `/reload`). Without BugGrabber, write "skipped" | |

Notes: say whether the line appears before the chat frame is ready (missing from chat at login but shown after `/reload` would mean `PLAYER_LOGIN` is too early on Forever).

### Lightning Bug button menu (Lightning Bug)

- Branch and commit: the one you test.
- Decision: [ADR-0097](../decisions/ADR-0097-lightning-bugs-button-gets-a-right-click-menu-with-lock-and-move.md).
- Setup: Lightning Bug enabled; BugGrabber off. No new files, so `/reload` is enough. Make the button show with `/run error("menu test")`. Stand near an easy hostile mob (a low-level hostile creature, grey or green to you) for step 9.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | Hover the bug | The tooltip ends with "Left-click: open errors. Right-click: options." and "Drag to move" | |
| 2 | Right-click the bug | A game-style menu opens beside the bug: "Lightning Bug" as a title, a "Lock position" checkbox (not ticked), a line, then "Open errors", "Clear all" and "Hide button". No Lua error, and no chat line about the menu being unavailable | |
| 3 | Drag the bug with the left mouse button, let go, then left-click it once | It moves and stays where you let go; letting go does not open the window. The click opens the window | |
| 4 | Right-click the bug, tick "Lock position"; hover the bug; try to drag it | Chat says "button locked."; the menu stays open with the box ticked. The tooltip has no "Drag to move". The bug does not move, and a left-click still opens or closes the window | |
| 5 | `/reload`; right-click the bug | The bug is where you left it; "Lock position" is still ticked. Untick it: chat says "button unlocked: drag it to move it." | |
| 6 | Right-click, "Open errors" | The window opens with the test error | |
| 7 | Right-click, "Clear all" | The window's list empties (if open) and the bug hides, as with the window's Clear all | |
| 8 | `/run error("menu test 2")`; right-click, "Hide button"; then `/lbug button errors` | The bug hides; chat says "button hidden. /lbug button errors brings it back." After the command, the bug shows again | |
| 9 | Fight an easy hostile mob; during the fight, right-click the bug, tick and untick "Lock position", close the menu, then drag the bug | The menu opens and works in combat; the bug moves; no "Interface action failed because of an AddOn" and no Lua error | |

Notes: say where the menu opens relative to the bug and whether it plays a click sound. If step 2 shows the chat line "the game's menu is not available", say so: the menu did not load on Forever and a right-click falls back to locking and unlocking.

### Lightning Bug window, Copy and Escape (Lightning Bug)

- Branch and commit: the one you test.
- Decisions: [ADR-0096](../decisions/ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md) and, for the look, [ADR-0105](../decisions/ADR-0105-lightning-bugs-window-takes-daylightuis-look.md), which [Lustre and Lightning Bug with DaylightUI](#lustre-and-lightning-bug-with-daylightui-lustre-lightning-bug) checks. Research: [27](../research/27-copying-to-the-clipboard-from-addon-code.md).
- Setup: DaylightUI off, so the window is the plain one; BugGrabber off. Make an error with `/run error("window test")`. Stand near an easy hostile mob (a low-level hostile creature, grey or green to you) for step 9.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 4 | Click Copy | The dialog "Copy the report" opens. All of the report in its box is selected (highlighted) and the box has the cursor. The hint says "Press Ctrl+C to copy." ("Press Command+C to copy." on a Mac) | |
| 5 | Press Ctrl+C (Command+C), then paste into chat without sending | The whole report pastes, from its first line to its last | |
| 6 | `/lbug test`, select the test error, click Report, then "Just the text" | Report opens the dialog with the address in the box; "Just the text" shows the report and selects all of it | |
| 7 | Clear your target. Click Copy, then press Escape three times | The first Escape closes the dialog, the second the window. The third goes to the game as usual (with no target, the game menu opens) | |
| 8 | `/lbug`, click on the window's list (not the box), press W, then Escape | W still moves your character; Escape closes the window, and the game menu does not open with it | |
| 9 | Fight an easy hostile mob; during the fight `/lbug`, press Escape; then click Copy and press Escape | The first Escape goes to the game, which handles it as usual (clears your target, or opens the game menu with no target), and the window stays: Escape-to-close is off in combat. Escape in the dialog's box still closes the dialog. After the fight, `/lbug` and Escape close it again. No "Interface action failed because of an AddOn", no Lua error | |

Notes: say whether step 8's W reached the game at once.

### Lightning Bug broker entry (Lightning Bug)

- Branch and commit: the one you test.
- Decision: [ADR-0100](../decisions/ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md).
- Setup: Lightning Bug gains files (`Broker.lua` and `Libs/`), so **quit the game fully and start it again**. Needs a broker display, an optional third-party AddOn, not ours: the owner uses XIV_Databar Continued (Titan Panel or ChocolateBar also work). Without one, skip this checklist. BugGrabber off. Stand near an easy hostile mob (a low-level hostile creature, grey or green to you) for step 8.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | Log in with Lightning Bug and the broker display on; look at the display's bar | A "Lightning Bug" entry with the bug icon and the text "0". If it is missing, look in the display's own options for a list of broker entries and turn "Lightning Bug" on; say whether you had to. No Lua error | |
| 2 | Hover the entry | A tooltip: "Lightning Bug", "No errors since login or the last Clear all", "Left-click: open errors. Right-click: options." | |
| 3 | `/run error("broker test")` | The entry's text changes to "1 error" at once. Run it again: "2 errors" | |
| 4 | Left-click the entry, then left-click it again | The error window opens, then closes | |
| 5 | Right-click the entry | The bug button's menu opens next to the entry (not next to the bug): "Lightning Bug" title, "Lock position", a line, "Open errors", "Clear all", "Hide button" | |
| 6 | In that menu, "Clear all" | The entry shows "0"; the bug hides | |
| 7 | Turn DaylightUI off at the character screen, log in, `/run error("broker test 3")` | The entry is still there and shows "1 error"; left- and right-click work as before. Turn it back on afterwards | |
| 8 | Fight an easy hostile mob; during the fight `/run error("broker combat")`, then left-click and right-click the entry | The count goes up; the window and menu open; no "Interface action failed because of an AddOn", no Lua error | |

Notes: say where on the bar the entry sits, whether the icon looks right at the bar's size, whether the display shows the text or only the label, and where the menu opened.

### Lightning Bug minimap button (Lightning Bug)

- Branch and commit: the one you test.
- Decision: [ADR-0102](../decisions/ADR-0102-lightning-bug-gets-a-minimap-button.md).
- Setup: Lightning Bug gains files (`MinimapButton.lua` and `Libs/LibDBIcon-1.0/`), so **quit the game fully and start it again**. BugGrabber off. Stand near an easy hostile mob (a low-level hostile creature, grey or green to you) for step 9.

| # | Do | Expect | Result |
| --- | --- | --- | --- |
| 1 | Log in; look at the minimap's rim | A bug button at the bottom of the rim (270 degrees), clear of the group finder eye, the zoom buttons and the news button; nothing below the map covers it. No Lua error | |
| 2 | Hover the bug on the minimap | A tooltip: "Lightning Bug", "No errors since login or the last Clear all", "Left-click: open errors. Right-click: options." | |
| 3 | Left-click it twice; then right-click it | The error window opens, then closes; the bug button's menu opens next to the minimap button with "Lightning Bug", "Lock position", "Show minimap button" (ticked), a line, "Open errors", "Clear all", "Hide button" | |
| 4 | Drag the minimap button around the rim; `/reload` | It follows the rim and stays where you left it after the reload | |
| 5 | `/lbug minimap lock`, try to drag it; `/lbug minimap unlock`; `/lbug minimap reset` | Locked: it does not move. Unlocked: it moves. Reset: back at the bottom; chat says "minimap button moved back to 270 degrees." | |
| 6 | In the menu, untick "Show minimap button"; then `/lbug minimap show` | The minimap button goes; chat says "/lbug minimap show brings it back"; then it comes back | |
| 7 | `/lbug minimap hide`, then the bug's menu "Hide button" (`/run error("mm test")` first if the bug is hidden); then `/lbug help` and `/lbug status` | Chat says both are hidden and that `/lbug button errors` or `/lbug minimap show` brings one back; help and status say it too; `/lbug` still opens the window. Then `/lbug button errors` and `/lbug minimap show` | |
| 8 | If you use a minimap button collector AddOn, open it | "Lightning Bug" is in its list | |
| 9 | DaylightUI off at the character screen; log in; `/run error("mm test 2")`; click the minimap button both ways. Turn it back on | The button is there; both clicks work; no Lua error | |
| 10 | Fight an easy hostile mob; during the fight left- and right-click the minimap button and drag it | Window and menu open, the drag works; no "Interface action failed because of an AddOn", no Lua error | |

Notes: say where the button sits next to the game's own buttons, whether 270 degrees looks right at your minimap size, how the icon looks on LibDBIcon's round border, and which collector AddOn you tried, if any.

### Lustre and Lightning Bug with DaylightUI (Lustre, Lightning Bug)

- Branch and commit: the one you test.
- Decisions: [ADR-0103](../decisions/ADR-0103-lustre-a-daylightui-plugin.md) to [ADR-0110](../decisions/ADR-0110-flat-and-3d-bar-textures.md), [ADR-0113](../decisions/ADR-0113-arrows-in-lustre.md) and [ADR-0116](../decisions/ADR-0116-3d-looks-as-light-over-the-bars.md).
- Setup and steps: Session 27 of [in-game-test-run.md](in-game-test-run.md), rows 339 to 504. They are written only there; record the date of a full pass in the table above.

### Guide Tandem (Guide Tandem)

- Branch and commit: the one you test.
- Decisions: [ADR-0121](../decisions/ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md) to [ADR-0125](../decisions/ADR-0125-daylightuis-own-switch-removes-the-games-quest-tracker.md).
- Setup and steps: Session 27 of [in-game-test-run.md](in-game-test-run.md), rows 538 to 564 and 600 to 618.
