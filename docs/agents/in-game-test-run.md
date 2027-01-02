# In-game test run

This page is one ordered run through every in-game checklist in [in-game-smoke.md](in-game-smoke.md), for the four AddOns of this repository: Lightning Bug, Lustre (with its packs Lustre Circles and Lustre Postcards), Guide Tandem and Sundry.

[in-game-smoke.md](in-game-smoke.md) stays the source for each feature's checklist, its setup and its "Last passed" date. This page puts the steps in an order that needs few restarts and few AddOn changes. The "From" column names the checklist and step each row comes from, or the decision it checks, so the agent can record a pass in the right place.

**Rows up to 689 are closed** (owner, 2026-12-30, [ADR-0154](../decisions/ADR-0154-tested-and-decided-up-to-2026-12-30.md)). Only rows from 690 on are open. The older ones stay as the list to go through before a release.

How to record results:

- Fill in the Result column with pass or fail and a few words on anything odd, or keep a plain list of row numbers with pass or fail.
- A row number is enough to point at a step: each number is used once on the whole page. Numbers never change, so there are gaps where rows were taken out. Session numbers have gaps for the same reason.
- A row that you cannot do (for example, no second character): write "not run" and why. That is not a failure.
- Never write the account folder, realm or character names in your results.

## Before you start

1. Note the branch and commit at the top of your results. In fish, from the repository root:

   ```fish
   git rev-parse --abbrev-ref HEAD; and git rev-parse --short HEAD
   ```

2. Link the AddOns into the game. You run this, not the agent: it writes outside the repository.

   ```fish
   bun run dev:link
   ```

   If `WOW_ADDONS` is not set, add `--addons "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"` (see "Set up once" in [in-game-smoke.md](in-game-smoke.md)).

3. **Quit the game fully and start it again** when AddOns, textures or other files were added. A `/reload` finds only changes in files the game already knows. While the game is closed, put the `!!ErrTest` folder in the AddOns folder: row 33 needs it.

4. At the character select screen, enable Lightning Bug. For Sessions 2 to 26 the other AddOns can stay as you use them, unless a session says otherwise. Turn off `!!ErrTest` (a new AddOn starts enabled), and BugGrabber, BugSack, Talents Forever and Macro Vault Pro if they are installed. Leave `/lbug button` at its default (`errors`).

### Have ready

- An easy hostile mob: a low-level hostile creature, grey or green to your level, that you can fight for a while and that won't kill you; disengage or let it die and pull another. Forever has no usable training dummies.
- A second character on the same account (three rows).
- Copies of BugGrabber and BugSack, installed but turned off at the start.
- Talents Forever and Macro Vault Pro, installed but turned off at the start.
- A test AddOn folder named `!!ErrTest` whose one Lua file calls `error("errtest at load")`.
- A broker display, for rows 324 to 329: an optional third-party AddOn, for example XIV_Databar Continued, Titan Panel or ChocolateBar.
- For Session 27, DaylightUI, and the guide and arrow AddOns its rows name.
- A browser on a computer that can sign in to GitHub.
- Sound on, and your screenshot key.
- No step needs a dungeon or raid: there is no restricted content pass in this run.

## Session 2: Lightning Bug basics

Goal: Lightning Bug catches errors on its own.

Setup: BugGrabber, BugSack, Talents Forever and Macro Vault Pro off. Sound on. Stand near an easy hostile mob.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 7 | `/lbug status` | "catching errors itself" and session 1 or higher | First load 2 | |
| 8 | `/run error("lightning bug test")` | The bug button fades in near the top right, glows and pulses, and plays a sound. Note which sound: the buzz, or the game's raid-warning sound | First load 3 | |
| 9 | Click the bug | The window opens: one problem, the plain-words line, the AddOn and place, the report below. The glow stops | First load 4 | |
| 10 | Click Copy: the dialog Copy the report opens with the text selected. Press Ctrl+C (Command+C on a Mac), paste into the chat box (don't send) | The report text pastes, with `\|` shown as typed | First load 5 | |
| 11 | Drag the bug somewhere else, right-click it and tick "Lock position", try to drag again | It moves, then says "button locked" and no longer moves | First load 6 | |
| 14 | Fight an easy hostile mob; during the fight, `/run error("in combat")` | The button updates; no "Interface action failed because of an AddOn" | First load 9 | |
| 15 | `/reload`, open the window, click "Session / all" | The bug stays where you put it, locked; both test errors are listed with their counts | First load 10 | |

## Session 3: Another AddOn holds the error handler

Goal: Lightning Bug works and explains itself when another AddOn takes over the error handler.

Setup: in the game's AddOn list, enable Talents Forever and Macro Vault Pro (both). BugGrabber and BugSack stay off. Type `/lbug locals on` before row 16.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 16 | `/reload` | No Lightning Bug chat line about the error handler. The old line "another AddOn replaced the error handler, so new errors may not reach Lightning Bug" must not appear | Another AddOn holds the error handler 1 | |
| 17 | `/lbug status` | The version, then "Another AddOn took over the error handler (first noticed when Forever Pixels: Macro Vault Pro and Talents Forever loaded)" (the AddOns' titles as the AddOn list shows them, not their folder names), "Most AddOns that do this pass errors on", and the hint to type /lbug test. Report the exact names | Another AddOn holds the error handler 2 | |
| 18 | `/lbug test` | First a line warning that the game's error window and other AddOns that log errors will see a test error. About a second later: "the test error arrived. Errors reach Lightning Bug through ...". If the game's error window is on, it shows the test error too: that is expected. Report the exact names. If it says the error did not arrive, report which AddOns were enabled | Another AddOn holds the error handler 3 | |
| 19 | Open the window and select the test error | The plain-words line says it is a test error from /lbug test, not a bug. The status line under the title says "errors reach Lightning Bug through ...", in plain colour, not red | Another AddOn holds the error handler 4 | |
| 20 | Copy the test error (full). Read the first lines of its stack and its locals. Then turn one of the two AddOns off, `/reload`, and repeat rows 18 and 20 | The first line names Lightning Bug's `Slash.lua`, and the locals are not empty. Report any line above Slash.lua, such as `(tail call): ?` or `[C]: ?` (correction too small), or a missing Slash.lua line (too big). With one AddOn off, the same result is expected with one tail call | Another AddOn holds the error handler 5 | |
| 21 | `/run error("chain check")`, then `/lbug status` | The new problem appears. The status says "catching errors" and "through ..." | Another AddOn holds the error handler 6 | |
| 22 | Hover the bug | The tooltip says errors reach Lightning Bug through ..., in white | Another AddOn holds the error handler 7 | |
| 23 | Turn both AddOns off, `/reload`, `/lbug status`, then `/lbug test` | "catching errors itself". `/lbug test` then says "the test error arrived: Lightning Bug catches errors itself." | Another AddOn holds the error handler 8 | |

After this session `/lbug clear` is optional. Talents Forever and Macro Vault Pro stay off from here on.

## Session 4: Lightning Bug replaces BugGrabber

Goal: Lightning Bug spots BugGrabber, turns it off for every character, and reads errors the game caught before it loaded.

Setup: enable BugGrabber and BugSack, with Lightning Bug. Talents Forever and Macro Vault Pro off. `!!ErrTest` is already in the AddOns folder (from "Before you start") and turned off; row 33 turns it on. Its name sorts before `!LightningBug`, so it loads first. Row 35 needs a full restart.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 24 | `/reload`. If the welcome window asks about BugGrabber after some seconds, click "Not now" and `/reload` again: while that question is open, the chat line stays away (ADR-0205) | One chat line: "BugGrabber is blocking Lightning Bug, so Lua errors aren't caught. Type /lbug replace to turn off BugGrabber and BugSack for every character, or click the bug." The bug shows with a red "!" even with no errors. Report the exact chat lines | Lightning Bug replaces BugGrabber 1 | |
| 25 | `/lbug status` | One line: the version, "blocked:", why, and what to do | Lightning Bug replaces BugGrabber 2 | |
| 26 | Hover the bug, then click it | The tooltip explains the block. The window shows a notice band at the top with a "Turn off BugGrabber" button. The text fits beside the button | Lightning Bug replaces BugGrabber 3 | |
| 27 | `/lbug warnings on`, then `/run TargetNearestEnemy()` near an enemy, then open the window | The blocked action is listed, and the notice still shows: blocked actions are caught even while BugGrabber blocks Lua errors | Lightning Bug replaces BugGrabber 4 | |
| 28 | Click the notice's button once and wait about 4 seconds | The label changes to "Click again to confirm", then goes back by itself | Lightning Bug replaces BugGrabber 5 | |
| 29 | Click it twice | Chat says "turned off BugGrabber and BugSack for every character and saved the AddOn list. Type /reload to finish." The game does not reload by itself. No new problem appears, the bug does not buzz, and the notice says to type /reload, with no button. Then type `/reload`. Report any Blizzard popup | Lightning Bug replaces BugGrabber 6 | |
| 30 | Open the AddOn list. Set its character dropdown to another character, then to "All" | BugGrabber and BugSack are off for every character | Lightning Bug replaces BugGrabber 7 | |
| 31 | `/lbug status` | "catching errors itself" | Lightning Bug replaces BugGrabber 8 | |
| 32 | Turn BugGrabber back on, `/reload`, then `/lbug replace` | It turns BugGrabber off and chat asks for /reload. The game does not reload by itself. Then type `/reload`. Report any Blizzard popup | Lightning Bug replaces BugGrabber 9 | |
| 33 | With BugGrabber off, enable `!!ErrTest` in the in-game AddOn list, then `/reload` | The test error is listed once, with "First caught by the game's own error list, before Lightning Bug loaded." `/lbug status` says "1 read from the game's own error list at load." If it says the list "could not be read", AddOn code cannot read Blizzard's error frame here: report it | Lightning Bug replaces BugGrabber 10 | |
| 34 | `/run error("errtest at load")`, then open the window | A second problem appears with count 1: it comes from `/run`, not from `ErrTest.lua`, so it is a different place. The back-filled problem still shows 1: the game's own list was read once, at load, and is never read again | Lightning Bug replaces BugGrabber 11 | |
| 35 | Quit the game fully. While it is closed, move BugSack and `!!ErrTest` out of the AddOns folder (the game learns the AddOn list only at start-up). Start the game, enable BugGrabber at character select (Lightning Bug stays on), log in | The chat line and `/lbug status` name only BugGrabber | Lightning Bug replaces BugGrabber 12 | |

After this session: turn BugGrabber off, and `/lbug warnings off` if you had it off before. `/lbug clear` empties the list for the next sessions. If you want BugSack back, put it in the AddOns folder later, while the game is closed, and leave it turned off.

## Session 10: Lightning Bug's Report link and Clear all

Goal: the Report button, the GitHub link it builds, and Clear all.

Setup: a browser on a computer that can sign in to GitHub. Your second character for the last row.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 161 | `/reload` | Load check: no glowing bug button, no chat errors | Run a session 2 | |
| 162 | (Old window, see ADR-0191) `/lbug test`; open `/lbug` and select the test error. Then `/run error("report test")` and select that problem | For the test error: a Report button left of Copy; "Full / short" moves left of it; the copy hint does not overlap the buttons. For the `/run` error (blamed on another AddOn or none): no Report button. Note how the three buttons at the bottom right look together | Report link and Clear all 3 | |
| 163 | (Old window, see ADR-0191) Select the test error again and click Report | The box shows one GitHub link, highlighted; the heading says it opens a bug report; the hint says Ctrl+C (Command+C on a Mac). Typing does not change it; selecting another problem, or Full / short, brings the report back | Report link and Clear all 4 | |
| 164 | Press Ctrl+C (Command+C on a Mac) and paste the link into the browser's address bar | GitHub opens the Bug report form with the title, version, client and Lightning Bug output filled in. Record: did the AddOn dropdown take "Lightning Bug"? Was the Lightning Bug output textarea filled? If GitHub asked you to sign in, were the fields still filled after it? Do not submit | Report link and Clear all 5 | |
| 165 | Read the pasted Lightning Bug output | No character or realm name (they show as `<me>`), no local variables, no counts or dates | Report link and Clear all 6 | |
| 166 | In Lightning Bug's window, click Clear all, then click it again within 3 seconds | The list empties and the bug button hides | Report link and Clear all 7 | |
| 167 | `/run error("after clear")` | The bug button shows again, glowing. `/lbug status` still counts every error this session | Report link and Clear all 8 | |
| 168 | Log in on a second character of the same account; `/lbug`, "Session / all", and Report a problem of one of our AddOns caught on the first character whose text names it, if there is one | The link shows `<me>`, not the first character's name | Report link and Clear all 9 | |

Log back in to your main character afterwards.

## Session 20: Load line with the version

Goal: Lightning Bug prints one chat line with its version at every login and `/reload`, and the line can be turned off (ADR-0095).

Setup: Lightning Bug enabled; BugGrabber off. In a development checkout the line says `v0.0.0`; a released build says its release.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 288 | Log out to character select, log in again and look at chat | Exactly one "Lightning Bug v0.0.0 loaded. /lbug shows errors." (yellow "Lightning Bug"); no other new line from it, no Lua errors. Say if the line is missing at login but shows after a `/reload` | Load line with the version 1 | |
| 289 | `/lbug status` | The version it prints matches the line of row 288 | Load line with the version 1 | |
| 290 | `/reload` | The same line again, once | Load line with the version 3 | |
| 293 | `/lbug loadmessage off`; `/reload` | Chat says "loadmessage (...): off."; after the reload no Lightning Bug line | Load line with the version 6 | |
| 294 | `/lbug loadmessage on`; `/lbug help`; `/reload` | `/lbug help` lists `loadmessage` among the settings; the Lightning Bug line is back after the reload | Load line with the version 7 | |
| 295 | Log out to character select and log in on another character of the same account (skip without one) | The line shows: the setting is account-wide | Load line with the version 8 | |
| 296 | Optional, only with BugGrabber: turn it on, quit and restart the game, log in. Then turn it off again (or let `/lbug replace` do it, then `/reload`) | Lightning Bug's load line first, then the BugGrabber blocked line right after it, once each. Without BugGrabber, write "not run" | Load line with the version 9 | |

## Session 21: Lightning Bug button menu

Goal: the bug button's right-click menu locks and unlocks it, and it moves only while unlocked (ADR-0097).

Setup: Lightning Bug enabled; BugGrabber off. `/reload`, then `/run error("menu test")` so the bug shows. Stand near an easy hostile mob for row 305.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 297 | Hover the bug | The tooltip ends with "Left-click: open errors. Right-click: options." and "Drag to move" | Lightning Bug button menu 1 | |
| 298 | Right-click the bug | A game-style menu beside the bug: "Lightning Bug" title, "Lock position" checkbox (not ticked), a line, "Open errors", "Clear all", "Hide button". No Lua error, no chat line about the menu being unavailable | Lightning Bug button menu 2 | |
| 299 | Drag the bug with the left mouse button, let go, then left-click it once | It moves and stays; letting go does not open the window; the click opens it | Lightning Bug button menu 3 | |
| 300 | Right-click, tick "Lock position"; hover; try to drag | "button locked." in chat; the menu stays open, ticked. No "Drag to move" in the tooltip. The bug does not move; a left-click still opens or closes the window | Lightning Bug button menu 4 | |
| 301 | `/reload`; right-click the bug, untick "Lock position" | The bug kept its place and was still locked; unticking says "button unlocked: drag it to move it." | Lightning Bug button menu 5 | |
| 302 | Right-click, "Open errors" | The window opens with the test error | Lightning Bug button menu 6 | |
| 303 | Right-click, "Clear all" | The list empties and the bug hides | Lightning Bug button menu 7 | |
| 304 | `/run error("menu test 2")`; right-click, "Hide button"; then `/lbug button errors` | The bug hides with "button hidden. /lbug button errors brings it back."; after the command it shows again | Lightning Bug button menu 8 | |
| 305 | Fight an easy hostile mob; during the fight right-click the bug, tick and untick "Lock position", close the menu, drag the bug | The menu works and the bug moves in combat; no "Interface action failed because of an AddOn", no Lua error | Lightning Bug button menu 9 | |

## Session 22: Lightning Bug window, Copy and Escape

Goal: in Lightning Bug's plain window, Copy selects all of the report and Escape closes the window (ADR-0096). Session 27 checks the window in DaylightUI's look.

Setup: DaylightUI off, so the window is the plain one; BugGrabber off. `/run error("window test")`. Stand near an easy hostile mob for row 314.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 309 | Click Copy: the dialog Copy the report opens. Press Ctrl+C (Command+C); paste into chat without sending | All of the report selected; hint "Press Ctrl+C to copy." with no Escape; the whole report pastes | Lightning Bug window, Copy and Escape 4, 5 | |
| 310 | `/lbug test`; in the window select the test error, then Report, then Copy | Copy puts the report back over the link and selects all of it | Lightning Bug window, Copy and Escape 6 | |
| 311 | Clear your target; click Copy, press Escape, press Escape again | The first Escape closes the dialog, the second the window; a third goes to the game as usual (it opens the game menu, as nothing is targeted) | Lightning Bug window, Copy and Escape 7 | |
| 312 | `/lbug`, click the list, press W, then Escape | W moves the character; Escape closes the window without the game menu | Lightning Bug window, Copy and Escape 8 | |
| 314 | Fight an easy hostile mob: `/lbug`, Escape; then Copy, Escape; after the fight `/lbug`, Escape | In the fight the first Escape goes to the game, which handles it as usual (clears your target, or opens the game menu with no target), and the window stays; Escape in the box closes it; after the fight Escape closes it; no "Interface action failed", no Lua error | Lightning Bug window, Copy and Escape 9 | |

## Session 25: Lightning Bug broker entry

Goal: broker displays show a "Lightning Bug" entry with the error count, and its clicks open the window and the bug button's menu (ADR-0100).

Setup: needs a broker display, an optional third-party AddOn, not ours: the owner uses XIV_Databar Continued (Titan Panel or ChocolateBar also work); without one, write "not run". BugGrabber off. An easy hostile mob is a low-level hostile creature, grey or green to your level.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 324 | Look at the display's bar; hover the "Lightning Bug" entry | The entry with the bug icon and "0" (turn it on in the display's options if needed, and say so); tooltip "Lightning Bug", "No errors since login or the last Clear all", "Left-click: open errors. Right-click: options." | Lightning Bug broker entry 1, 2 | |
| 325 | `/run error("broker test")` twice | The text reads "1 error", then "2 errors" | Lightning Bug broker entry 3 | |
| 326 | Left-click the entry twice; then right-click it | The window opens, then closes; the bug button's menu opens next to the entry | Lightning Bug broker entry 4, 5 | |
| 327 | In that menu, "Clear all" | The entry shows "0"; the bug hides | Lightning Bug broker entry 6 | |
| 328 | DaylightUI off at the character screen; log in; `/run error("broker test 3")`; click the entry both ways; turn it back on | The entry is there with "1 error"; both clicks work | Lightning Bug broker entry 7 | |
| 329 | Fight an easy hostile mob; `/run error("broker combat")`; left- and right-click the entry | The count goes up; window and menu open; no "Interface action failed", no Lua error | Lightning Bug broker entry 8 | |

## Session 26: Lightning Bug minimap button

Goal: Lightning Bug shows a minimap button that opens the window and the bug's menu, and the player can hide, lock, move and bring it back (ADR-0102).

Setup: BugGrabber off. An easy hostile mob is a low-level hostile creature, grey or green to your level.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 330 | Look at the minimap's rim; hover the bug there | A bug button at the bottom (270 degrees), apart from the game's buttons; tooltip "Lightning Bug", the count line, "Left-click: open errors. Right-click: options." | Lightning Bug minimap button 1, 2 | |
| 331 | Left-click it twice; right-click it | The window opens, then closes; the bug's menu opens next to the minimap button with "Show minimap button" ticked | Lightning Bug minimap button 3 | |
| 332 | Drag it around the rim; `/reload` | It stays where you left it | Lightning Bug minimap button 4 | |
| 333 | `/lbug minimap lock`, try to drag; `/lbug minimap unlock`; `/lbug minimap reset` | No move while locked; moves after unlock; back at the bottom after reset | Lightning Bug minimap button 5 | |
| 334 | Untick "Show minimap button" in the menu; `/lbug minimap show` | It goes, chat says how to bring it back; it comes back | Lightning Bug minimap button 6 | |
| 335 | `/run error("mm test")` so the bug shows; `/lbug minimap hide`; hide the bug button from its menu; `/lbug help`; `/lbug status`; `/lbug`; then `/lbug button errors` and `/lbug minimap show` | Chat, help and status say how to get either back; `/lbug` opens the window; both come back | Lightning Bug minimap button 7 | |
| 336 | Open a minimap button collector AddOn, if you use one | "Lightning Bug" is listed (else write "not run") | Lightning Bug minimap button 8 | |
| 337 | DaylightUI off at the character screen; log in; `/run error("mm test 2")`; click the minimap button both ways; turn it back on | The button is there; both clicks work | Lightning Bug minimap button 9 | |
| 338 | Fight an easy hostile mob; click the minimap button both ways and drag it | All work; no "Interface action failed", no Lua error | Lightning Bug minimap button 10 | |

## Session 27: Lustre and Lightning Bug with DaylightUI

Goal: Lustre's textures, gradients, animations, swatches, borders, portrait art and arrows work inside DaylightUI, and Lightning Bug's window wears DaylightUI's look (ADR-0103 to ADR-0110, ADR-0113, ADR-0116, ADR-0117).

Setup: DaylightUI 3.4 on, BugGrabber off. An easy hostile mob is a low-level hostile creature, grey or green to your level.

`bun run dev:link` links the four AddOns and the packs Lustre Circles and Lustre Postcards to this repository, for example `AddOns/Lustre` to `addons/Lustre` in your checkout. It also turns an old link of the same name around. Links of AddOns that are not in this repository stay, so look at the list, and remove the ones you no longer want, such as an old `DaylightVault`. In fish, from the root of the repository:

```fish
set addons "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
bun run dev:link --addons $addons
for link in $addons/*
    test -L $link; and echo (basename $link) "->" (readlink $link)
end
rm "$addons/DaylightVault"
```

Then quit the game fully and start it again.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 339 | Look at the AddOns list; log in | "Lustre (DaylightUI Plugin)" with a photorealistic gem in DaylightUI's colors as its icon; no Lua error; DaylightUI's Plugins page lists Lustre without a warning | ADR-0103 | |
| 340 | DaylightUI options, Look, Appearance, Bar texture: pick three names that start with "Lustre" | The bars change each time | Textures | |
| 341 | Look, Appearance, Accent color: open the menu. Then Lustre, Color: under "Settings for" pick Accent color and click Rainbow Path and Neon Circuit, then the darkest ones: Twilight Dreams, Ocean Dreams, Molten Core, Nebula Glow and Spin Fuchsia | No V2 entries in the menu. The accent becomes each gradient, vivid, with no gray in buttons and lines. Say which text is hard to read at its dark end | ADR-0104, ADR-0106 | |
| 342 | Look, Gradients, Gradient palette: pick "V2 Colors", then "V2 Synthwave"; look at your health and power bars and a hostile target; `/reload` | The bars change; hostile is still red and mana still blue; the pick is kept after the reload | ADR-0104 | |
| 343 | On the same page change one color yourself, then switch palettes | Your own color stays | ADR-0104 | |
| 344 | Click any color row in DaylightUI's options | The V2 panel is beside the color picker, on screen, not over it. Under the 30 families: the family's name with white and black, then one row of five wide shades, dark to light, as wide as the rows above | Swatches | |
| 345 | Click a family, then a shade; press Okay; open the same row again | The picker stays open and the color changes at once; the color is saved; the panel opens on that family with the shade marked. Then type the hex `02101f` in the picker, press Okay and open the row again: the panel opens on Azure, the line says "Azure 10", and no shade is marked | Swatches | |
| 346 | Click a swatch, then Cancel | The old color is back | Swatches | |
| 347 | Drag the picker to the right edge of the screen, then click in the narrow gap between picker and panel | The panel moves to the left side; the picker stays open | Swatches | |
| 348 | Lustre, Color: turn "V2 swatches" off, open a color; turn it on again | No panel, then the panel | Swatches | |
| 349 | On a unit frame's page, Bar animation: try Ember, Frost, Arcane, Storm, Caustics, Synthwave, Starlight and Sheen | Each moves inside the bar and the numbers stay readable | Animations | |
| 350 | Fight an easy hostile mob with one of them on | A flash on hits; no Lua error; no clear drop in frame rate | Animations | |
| 351 | Look, Appearance, Motion: try Rise, Slide, Drift and Settle, opening and closing a window each time | Each opens and closes smoothly and ends in the right place | Animations | |
| 352 | Look, Appearance, Motion, "Main button glow": pick each of Orbit, Neon trace, Heartbeat, Aurora, Marching ants, Corner lock, Satellites, Cinders, Firefly and Border glow; look at a main button in a DaylightUI window | Each draws around the button in the accent's colors, without a jump or a harsh flicker | Animations | |
| 353 | `/run error("daylight test")`; open Lightning Bug's window | It looks like a DaylightUI window; the error is listed and readable | ADR-0105 | |
| 354 | Copy, then the system's copy key; paste somewhere; press Escape | All of the error is pasted; the window closes | ADR-0096 | |
| 355 | Open the window; change the accent and the text scale in DaylightUI | The open window follows; no text overlaps the report box | ADR-0105 | |
| 356 | `/lbug status` | No line about a plain look | ADR-0105 | |
| 357 | Turn DaylightUI off in the AddOns list and restart; `/run error("plain test")`; open the window; turn DaylightUI on again | The plain window opens; Copy and Escape work | ADR-0105 | |
| 358 | With DaylightUI on: Nameplates, Target, set "Target highlight" to the outline and turn on "Target highlight in accent color"; then under "Outline light" pick Marching ants, Corner lock and Border glow; target an easy hostile mob each time | The glow follows the plate, round corners included. Corner lock's brackets are still seen when they close | Animations | |
| 359 | In the Cooldown Manager, open the card of a few spells you use often, Look tab, and give each one of our glows; fight an easy hostile mob so that several are lit at once | The glows fit the icons; no Lua error; no clear drop in frame rate | Animations | |
| 360 | Lustre, Color: look at the page from the top, then make DaylightUI's window narrow and wide and change its scale; search the options for "Molten", "swatches" and "palette" | Lustre has five pages: Color, Textures, Borders, Portraits and Arrows. On Color the live example is at the top; below it, in order: the V2 swatches switch, three lines on where to find the rest, then the Gradients card, whose "Settings for" is in view without much scrolling; the bar palettes are last. The tiles go from four columns to fewer and back; no gap or seam in a strip, no text over a strip or outside its tile. The search finds the pack Molten Core is in, the switch and the palettes. The page opens at its final height: no row jumps after it is drawn | ADR-0106 | |
| 361 | "Settings for" Health bars, with an easy hostile mob as your target: click Fire. If a line names frames that keep their own color, click "Use it on these frames too", then Undo | The checkmark moves to Fire at once and the example turns to it. Every frame that follows the shared look changes; the line names the others, and is right. After the button those change too; Undo gives only them their own color back | ADR-0106 | |
| 362 | Compare the example with your player frame's health bar; pick another Bar texture, then another angle for the player frame, then Gradients running upward (Look, Gradients), and look again | The example has the same colors, texture and slanted end, and the same direction, and is as soft or as strong. Say what differs | ADR-0106 | |
| 363 | Give the target frame a custom gradient of your own in DaylightUI; "Settings for" Target health: click Fire, then Molten Core, `/reload`, then "None (as it was before)" | After the reload the page still opens on Target health with Molten Core checked. None brings your own colors back and has the checkmark | ADR-0106 | |
| 364 | Health bars: click Fire; pick another health color in DaylightUI; go back to our page and click None | The example shows the new color, None is already checked, Undo is gray, and the click changes nothing | ADR-0106 | |
| 365 | Health bars with Fire: turn Invert gradient on, click Molten Core, then turn it off. Pick Power bars and look at the switch | The bars and the example turn round at once, the checkmark stays; Molten Core goes in inverted too; Power bars has its own switch, off. The words beside the switch speak of the next gradient while None is checked, and of the colors that are on otherwise | ADR-0106 | |
| 366 | "Settings for" Window borders: click a gradient, then None | The accent and every window border take the gradient, corners included; None gives both back | ADR-0106 | |
| 367 | Border glow off in Look, Appearance; "Settings for" Border glow: click a gradient; click "Turn the border glow on"; click a gradient; turn the glow off in DaylightUI and click Undo | While it is off the tiles are dim and do nothing, and the line says why. With it on, the glow in game runs from the gradient's first to its last color and the example has a soft light around the box. Undo with the glow off changes nothing and says in chat to turn Border glow on | ADR-0106 | |
| 368 | Give only the Target frame its own health color; "Settings for" All bars: click a gradient, and another one at once; target an easy hostile mob; then Undo | All bars change, one after another over a moment, the target's too; the other frames, a personal display and a tooltip that follow another color still follow it. The early click only says in chat that Lustre is still working. The example shows three bars. Say how long it takes and whether the game stutters. Undo puts all of it back | ADR-0106 | |
| 369 | Use one on each of: Cast bars, Nameplate health, Experience bar, a meter, Quest progress bars, Tooltip health, and a class resource you have | Each shows the gradient; your cast bar and the target's both do. For a cast bar the line says when you see it. Before the click, a bar whose colors we cannot know is only an outline and the words say so. With the experience bar's own gradient switch off, bar and example both show the last color. Raid frames are not in the list. Write down any other place you expected but did not find | ADR-0106 | |
| 370 | Turn the Tooltip module off (reload if asked) and open "Settings for"; turn it on again | No Tooltip health in the list, then it is back | ADR-0106 | |
| 371 | Look, Gradients: turn gradients off; "Settings for" Power bars: click a gradient; click "Turn gradients on" | The example shows one flat color and the line says that gradients are switched off; after the button the power bar shows the gradient and DaylightUI's switch is on | ADR-0106 | |
| 372 | In a fight with an easy hostile mob, use one on Health bars; pick Accent color, then Health bars again; then end the fight | The line says it is drawn when the fight ends, but not at Accent color; then the bar changes and the line goes. No "Interface action failed", no Lua error | ADR-0106 | |
| 373 | Bar palettes: click V2 Pop, look at Look, Gradients, Gradient palette; Undo | The bars that have no gradient of their own change, the tile gets the checkmark, DaylightUI's menu shows V2 Pop; Undo brings the earlier palette back | ADR-0106 | |
| 374 | Use Fire on Health bars; turn Lustre off in the AddOns list; `/reload`; turn it on again | The health bars keep the gradient without Lustre; with it on again Fire is checked and None still gives the old color back; no Lua error | ADR-0106 | |
| 375 | Raid 10 page: set the health bar color to anything but "Same as Shared look"; use a gradient on All bars; click "Use it on these frames too"; look at a raid preview | The line names Raid; after the button the raid preview shows the gradient and the line no longer names it | ADR-0106 | |
| 376 | Bar animation on the player frame's page: pick Flow with the colors Accent; "Settings for" Health bars: click Fire (the player frame on "Same as Shared look"); click "Give the animation the bar's colors". Then do the same with a cast bar that is not the one picked in DaylightUI's Bar animation card | The line says that an animation covers it and names Player; after the button the bar shows Fire and still moves. For the other cast bar the button is "Show me that setting" and opens the right row | ADR-0106 | |
| 377 | Click fast through ten gradients, with the options window open and then again after closing and opening it | Each click lands, or says in chat that Lustre is still working; no Lua error; no drop in frame rate after the window is closed | ADR-0106 | |
| 378 | Look at the checkmark, the arrow in "Settings for" and the Invert switch, in DaylightUI's light and dark looks if you use both | All three are drawn (no empty or green box) and fit DaylightUI's own controls | ADR-0106 | |
| 379 | After the restart, open Lustre, Borders, then Portraits, and pick nothing | Each page has a live example at the top and one card: "Settings for", Undo (gray), then tiles with a picture each. The checkmark is on "Daylight Default" on Borders, on None on Portraits. No green boxes, no colors yet. Borders, rings and dragons in the game look exactly as before | ADR-0109 | |
| 380 | Borders: click Bezel, Double line, Jeweled and Neon tube in turn | The checkmark and the example change at once. After a moment windows, unit frames and nameplates change: a colored band, lit from the top, inside the black outline. No seams at the corners, no shading outside the band. The tiles look like the game | ADR-0107, ADR-0109 | |
| 381 | With each border, look at an angled frame end, a small party frame, a nameplate, a tooltip, an action button and a window with the scale changed | The shading follows angled ends and corners. Say which style is hard to read at small sizes. No gems on small buttons | ADR-0107 | |
| 382 | With Bezel: click Accent color, Azure under "V2 colors", shade 70, Teal, then a gradient with three or more colors | Shade only shows for a V2 color, and Teal keeps shade 70. The borders follow, a gradient from left to right along the frame with all its colors | ADR-0107, ADR-0109 | |
| 383 | With Jeweled and a gradient, let an easy hostile mob attack you; look at your frame, the target and its nameplate; end the fight | Threat still turns the border red, clearly, with the gems; afterwards the gradient is back. No Lua error, no "Interface action failed" | ADR-0107 | |
| 384 | Neon tube: note your border glow settings first; pick it, look, then pick Daylight Default | A glow in the picked color. In the accent it turns red with threat. Afterwards your own glow settings are back | ADR-0107 | |
| 385 | With Bezel on, in DaylightUI (Look, Appearance, Borders and shadows): turn Heavy border off; set Border thickness to 2; set a Border color; turn Gradient window borders on with a gradient accent. After each one, look at our page and click the button beside the line | Each time the line says what is in the way, the button puts it right, and the line goes. Undo takes the button's change back | ADR-0109 | |
| 386 | Pick Bezel, then Daylight Default; look at frames, nameplates, portraits and windows, also ones that were closed | Nothing of ours is left, without a reload | ADR-0107 | |
| 387 | Portraits, Ring: pick Bevel, Twin, Rope, Gem and Studs, each with a flat color and a gradient of five colors | The ring on the player, target, focus and party frames (test mode shows them) changes; a gradient shows all its colors, the first on top. The tile looks the same | ADR-0107, ADR-0109 | |
| 388 | With a ring on, try the portrait shapes round, square and angled, both portrait looks, and the thicknesses Thin, Normal, Thick, Hairline and None | The ring fits each. An angled ring leans the right way on both sides. Hairline takes only the color; None shows no ring | ADR-0107 | |
| 389 | With a ring on, get threat from an easy hostile mob; then pick None | The red ring still shows over ours. Afterwards DaylightUI's ring is back everywhere, not mirrored | ADR-0107 | |
| 390 | Elites and bosses: pick each image in turn, with a color; target an elite, or use test mode | The image wraps the portrait in the dragon's place, facing the right way on a left and a right portrait, not cut off, with its light parts lighter than the color | ADR-0107 | |
| 391 | Target an elite, a rare, an ordinary mob and yourself, with an image set only for elites | Only the elite has our image. The rare keeps DaylightUI's silver dragon. The ordinary mob has none | ADR-0107 | |
| 392 | Settings for Elites and bosses: leave the image on None and click a color; do the same for Rares with another color | The dragon takes the color on unit frames and nameplates, and keeps it through a fight | ADR-0107 | |
| 393 | With an image on, get threat from an elite you can handle, or watch one a friend fights; try the square portrait shape too | The red eye lights on the image and goes out again; no Lua error with a boss | ADR-0107 | |
| 394 | Your own portrait: pick Phoenix with DaylightUI's "Dragon around the portrait" off, then on | Our image shows both times, once, without a dragon behind it. A color alone only shows with it on | ADR-0107 | |
| 395 | With an elite image on, start a fight, target an elite for the first time in it, and change the image during the fight | No "Interface action failed", no Lua error. The image is there, at the latest after the fight | ADR-0107 | |
| 396 | Set everything on the page; log out and in; switch to another DaylightUI profile and back | The choices are kept with the profile, and each profile shows its own | ADR-0107 | |
| 397 | Set everything on the page; turn Lustre off in the AddOns list; reload; turn it on again | Without Lustre all is DaylightUI's own, without a Lua error; with it the choices are back | ADR-0107 | |
| 398 | Stand among many nameplates with Jeweled, a ring and an image on, and fight an easy hostile mob | No clear drop in frame rate against DaylightUI's own look. Write down both numbers | ADR-0107 | |
| 399 | Pick Bezel, then in DaylightUI set the target's portrait to None, back, to the classic look, back, and on its own | No gray ring or shading stays where the portrait was. The ring is shaded wherever a portrait set into the frame or on its own shows | ADR-0107 | |
| 400 | Pick Jeweled; `/reload`; open your bags; change their number of columns with the bags open | The gems sit in the middle of the window's four sides, before and after | ADR-0107 | |
| 401 | Target page: Portrait None and no name tab, Bezel on; target an elite nobody fights, then get its threat | At rest the border is DaylightUI's gold with Bezel's shading, not faded. With threat it turns red and bright | ADR-0107 | |
| 402 | Your own portrait: pick Phoenix with "DaylightUI's color"; try each Dragon color on DaylightUI's Player page | The page's picture and your portrait have the same colors each time | ADR-0107 | |
| 403 | Party page: turn Show yourself on, pick an image for your own portrait and join a party; get threat | The image is on your own frame only, never on your party button | ADR-0107 | |
| 404 | With Drake on your own portrait in the square shape, get threat; set the image to None in the fight; end the fight; pick Drake again | The red eye does not burn | ADR-0107 | |
| 405 | With a border, a ring and an image on, pick Crimson for each, then Azure | A line under the colors says that red, orange and pink are easy to confuse with the threat warning; with Azure it is gone | ADR-0107, ADR-0109 | |
| 406 | Open the Color page and go through rows 360 to 378 again, quickly | It looks and works exactly as before: its rows are now drawn by code that all five pages share | ADR-0109 | |
| 407 | Borders: pick Glass; look at frames over bright and dark ground; click Glow Off, Soft and Neon | The edge is clear with a hint of your color, and the world shows through. The glow follows the tile. The tile stands before a small sky, so that you can see through it | ADR-0109 | |
| 408 | Glass on: get threat from an easy hostile mob, and end the fight | The border turns red, clearly, and goes back to glass. No Lua error | ADR-0109 | |
| 409 | Borders: pick Brushed metal; try five metals, a gem and all finishes; resize a window | The page has no colors, only Metal and Finish. The light runs round the middle of the frame, without a seam at the corners, and follows the new size. Changing the metal keeps the finish | ADR-0109 | |
| 410 | Brushed metal on: look at nameplates, an angled frame end and a portrait set into its frame; get threat from an easy hostile mob | The metal is on all of them. With threat the border is red, then metal again | ADR-0109 | |
| 411 | Set Border thickness to 4 and pick Bezel | A row offers "Make it 8 pixels". A click does it, and the row goes | ADR-0109 | |
| 412 | Pick a gradient, turn "Invert gradient" on, pick another gradient, then a V2 color | The colors run the other way round, for the second gradient too. With one color the switch is gray | ADR-0109 | |
| 413 | On each page: click three tiles, then Undo; click a tile and change the same setting in DaylightUI's own menu | Undo takes back only the last click. After a change elsewhere, Undo is gray | ADR-0109 | |
| 414 | Pick a border in a fight with an easy hostile mob | The page says that DaylightUI shows it when the fight ends, and then it does. No "Interface action failed" | ADR-0109 | |
| 415 | Ring: pick Studs; click Steel, Gold, Iron and Your color, and pick a stud color | The studs stand out of the ring on the round, square and angled shape. "Stud color" only shows for Your color, and has no gradients | ADR-0109 | |
| 416 | Ring on: set your Ring thickness to Hairline, to None, and your Portrait look to No background in DaylightUI; use the button on our page each time | The line says why the ring does not show, and the button brings it back | ADR-0109 | |
| 417 | Elites and bosses: pick each image, click Realistic, and target an elite, or use test mode | The realistic image wraps the portrait in its own colors, on a left and a right portrait. The page has no colors then, and says why. Clicking Drawn brings the colors back | ADR-0109 | |
| 418 | Realistic image on: get threat from an elite you can handle, or watch one a friend fights | The red eye lights on the image and goes out again | ADR-0109 | |
| 419 | Turn "Elite dragon" off on DaylightUI's Target page, with an elite image on; then use the button on our page | The line says that it is off; after the button the image shows again | ADR-0109 | |
| 420 | Animated circle, click each design. All twelve are there; on a mage the mage's three are first | The tiles and the example turn round your face. The circle turns behind your portrait in the game, without a square edge or a dark box, and does not cover the bars | ADR-0109 | |
| 421 | Circle on: try "The circle's own", each gradient under "Made for the circles", and one of five colors; invert one | All colors show, the first on top. The colors hold still while the lines turn through them | ADR-0109 | |
| 422 | Circle on: change Sparks, Turning speed, Brightness and "Two colors only" | The example follows speed and brightness while you drag, the game when you let the mouse button go. Two colors changes both at once. Undo is for the tiles and switches, not for the sliders | ADR-0109 | |
| 423 | Pick no ring, or turn Stack looks on, first. Turn "Your target" on and target a mage, another class, a creature and yourself; then Focus, Party frames and Raid frames in the same way | Every player has the circle of their class: the one you picked for it, else its first (a warlock: Fumes). The creature has none. It comes and goes with the target, without a Lua error | ADR-0109 | |
| 424 | On a character that is not a mage: open Portraits, Animated circle | None, your class's own circles first, then those of the other classes with the class in the name. No empty tiles, and no sentence that your class has no circles. The switches for other players work | ADR-0109 | |
| 425 | Circle on: turn Motion effects off in DaylightUI (Look, Appearance, Motion); use the button on our page | The circle stands still and the page says why; the button makes it turn again | ADR-0109 | |
| 426 | Turn Stack looks on first. Circle on: put an image on your own portrait, then take it off | The circle steps back behind the image, and comes back | ADR-0109 | |
| 427 | Circle and party circles on: fight an easy hostile mob; write down the frame rate with circles on and off, and with the Portraits page open and closed | No clear drop. Closing the page stops the pictures on it | ADR-0109 | |
| 428 | Portraits: go through all five entries of "Settings for", and make the window narrow and wide and change its scale | No empty gaps, no rows on top of each other. A name that is cut off is a fault: write it down | ADR-0109 | |
| 429 | Search the options for "glass", "studs", "phoenix", "circle", "invert" and "borders and portraits" | The Borders or Portraits page is found, and opens | ADR-0109 | |
| 430 | Set everything on both pages; log out and in; then pick Daylight Default on Borders and None everywhere on Portraits and `/reload` | All choices are kept. After that and the reload, nothing of ours is left | ADR-0109 | |
| 431 | Borders and Portraits: set several things, then click DaylightUI's "Reset page" on each; then DaylightUI's own Undo | Everything on that page is back as it was at the start, not only the sliders, and our Undo is gray. DaylightUI's Undo brings the choices back | ADR-0109 | |
| 432 | With a gradient on Bezel, then with Brushed metal: set a focus, and look at its nameplate at rest and with threat | The outline has the focus color, the band keeps the gradient or the metal, and threat still turns it red | ADR-0107 | |
| 433 | Neon tube on: turn Border glow off in DaylightUI; pick another color on our page; `/reload`; click the button on our page | The glow stays off through the color and the reload. The line says that you turned it off, and the button lights it again | ADR-0109 | |
| 434 | Daylight Default on Borders, None on Portraits: compare the example of the border, the ring and each dragon with the game; change Ring color, Heavy border and Border color in DaylightUI | The example has the same colors, light side and direction as the game, each time. The dragon on your own portrait faces the same way in both | ADR-0109 | |
| 435 | On a warlock: click Fumes, then Hex; pick None, and look at another warlock with "Your target" on | Fumes is the first tile after None. Both circles are purple at the top and green at the bottom. Smoke comes and goes along the lines, and the embers rise. The other warlock has Fumes | ADR-0109 | |
| 436 | Look at each class's circle on your own portrait, or on a target of that class: Oathbound, Vesper, Battle-forged, Venom and Shadow, Wildgrove, Wild Hunt, Stormcall | Each looks like the picture on the preview page you approved. All its colors show, and no layer is missing, square or cut off. Write down each class you could not see | ADR-0109 | |
| 437 | Battle-forged and Venom and Shadow: set Turning speed to 3, then to 0.25, and watch for a full turn | The dark gap beside each blade stays beside it the whole time | ADR-0109 | |
| 438 | Fumes, Hex and Venom and Shadow: look at the soft glow and smoke behind the lines, for 10 seconds | The glow swells and fades behind the lines, never over them. Report it if it covers them: their glow frame must then be lowered | ADR-0109 | |
| 439 | Stand on snow or bright sand with Fumes, Vesper and Battle-forged | The lines stay clear against the bright ground | ADR-0109 | |
| 440 | Vesper and Venom and Shadow: turn Party frames on, or make your own portrait small | The fine writing goes away at the small size. No bright strip of it stays behind | ADR-0109 | |
| 441 | Any circle of rows 435 and 436: turn "Two colors only" on and off | The simple circle is about as bright as the full one, without smoke, and in two colors. It comes back whole | ADR-0109 | |
| 442 | Wildgrove, Wild Hunt and Stormcall: set Sparks to More and wait | The sparks are small stars, not green or white squares (their picture is 48 pixels wide, which is no power of two) | ADR-0109 | |
| 443 | Pick a circle, log in on a character of another class with the same profile, and go back | Each class keeps its own pick and colors | ADR-0109 | |
| 444 | With Vesper or Battle-forged on (eight layers) and party circles on: fight an easy hostile mob and write down the frame rate, then again with "Two colors only" | No clear drop. If there is one, Two colors only makes it smaller | ADR-0109 | |
| 445 | Quit the game fully and start it again. Look, Appearance, Bar texture: open the menu and go through the names that start with Lustre | 37 flat names, each followed by six versions: Tube, Glass, Bevel, Ingot, Satin and Velvet. The rows of the versions show the light. Pick ten you have not seen: each shows on the bars, none is green or empty. A bar that had a name such as Lustre Fire (Tube) from before has its look again. Claws, Frost, Hex, Leaves, Nature and Snowfall are gone: a bar that had one shows DaylightUI's own fill until you pick another | ADR-0110, ADR-0120 | |
| 446 | Lustre, Textures: pick nothing yet; make the window narrow and wide | It is the second page. Settings for is on All bars, the example shows Fire large and small, and the tile None has the checkmark. Your bars have no light (one with a name in brackets has the look in its name, see 445). No text over another or over a picture | ADR-0116 | |
| 447 | Click Tube, Glass, Bevel, Ingot, Satin and Velvet, one after another, and look at your own frame, your target, a party frame and the experience bar each time | The bars change at once, without a reload, and look like the example. On a flat texture such as Lustre Plate, compare Bevel with Ingot and Tube with Satin, the closest pairs: say whether each is different enough to keep. Bright lines keep the bar's color, also on dark parts and on a white or yellow bar; write down any that looks gray or pink, or a bar that got too dark. The lights are brighter than in the first version: say whether a bar still looks dull, and whether Tube still looks round. No black, white or green bar anywhere | ADR-0116 | |
| 448 | With Tube on, pick in Bar texture: Lustre Plate, one of DaylightUI's own, and one of another AddOn if you have one | The light is on all of them, in the same place | ADR-0116 | |
| 449 | Change your health and your target's: get hit, heal, change targets | The light ends exactly where the fill ends, never past it, also while the bar glides. Slanted and rounded ends are cut the same way as the bar | ADR-0116 | |
| 450 | With Tube on, `/reload`; log out and in | The light is on the bars from the first moment | ADR-0116 | |
| 451 | Click two looks and move Strength, then click Undo; then DaylightUI's "Reset page" | Undo takes back the last click on a look. After Reset page the look is None, Strength is 100% and the bars are flat; the example keeps its texture | ADR-0116 | |
| 452 | In a fight with an easy hostile mob, change the look twice, then pick None | The bars change, at the latest when the fight ends. No "Interface action failed", no Lua error | ADR-0116 | |
| 453 | Lustre, Color, Health bars: pick a gradient with three or more colors. Then in Bar texture pick Lustre Ember, Lustre Beaten Metal and one of DaylightUI's own, with Tube on | The whole bar shows the new texture at once, in all its colors, with nothing left of the old one. The light runs over all colors without a seam | ADR-0110, ADR-0116 | |
| 454 | Pick Lustre Carbon, Lustre Honeycomb and Lustre Stripes, with the look None and with Tube; look at a wide and a narrow bar | A small, sharp pattern that repeats along the bar. Not one pattern smeared over all of it | ADR-0110 | |
| 455 | Go through the Lustre textures on a wide bar once more, with the look None, then on a nameplate. Compare the pairs: Arcane and Arcane Circle, Shadow and Smoke, Holy and Holy Beams, Parchment and Torn Parchment, Hammered and Beaten Metal. Look also at Moonscript, Wisps and Futhark Runes | In each pair the first is soft, the second has clean edges. Wisps is drifting mist, not wood. The runes are soft and easy to overlook, but still runes. Numbers over them stay readable. Write down each one that you do not like, or that is only noise on the nameplate | ADR-0110 | |
| 456 | Look at nameplates and small party frames with Futhark Runes and Tube, Moonscript and Glass, Plate and Bevel | Names and numbers stay readable, and you see how full the bar is. Write down each pair that is only noise at that size | ADR-0110, ADR-0116 | |
| 457 | Quit and restart the game (the arrow pictures are new). Log in with every arrow off; look at the minimap and the world map; open Lustre, Arrows | Both maps show the game's own arrow. The page is the fifth. Settings for is on All arrows, a large and a small arrow turn slowly, and a line says no arrow is switched on | ADR-0113 | |
| 458 | Click every Set and Shape, then, under Body color and Inset color, a few metals and gems, and a different V2 color and shade for each | Tiles, example and words follow each click. Plain has no Inset color rows. No black or green square anywhere, no edge that shimmers while the arrow turns | ADR-0113 | |
| 459 | Turn on Minimap arrow; turn on the spot; run about; zoom the minimap in and out | Our arrow is in the middle and points the way you look, without lag. Write down whether the game's arrow shows from under it, and from which size on it does not | ADR-0113 | |
| 460 | Turn the game's setting Rotate minimap on, turn on the spot, turn it off again | While it is on, the map turns and our arrow points up. After it, the arrow turns again | ADR-0113 | |
| 461 | Drag Size from the smallest to the largest | The arrow on the minimap follows at once and stays sharp | ADR-0113 | |
| 462 | Turn Minimap arrow off | Ours is gone at once, and the game's arrow is there as before | ADR-0113 | |
| 463 | Turn on World map arrow; open the world map; walk with it open; zoom in and out; drag the map | Our arrow is exactly where the game's was, points the same way and moves along. It keeps its size at every zoom. There is only one arrow, not two | ADR-0113 | |
| 464 | Look at the map of another zone, of the continent, and of a zone you are not in; make the map large and small | No arrow where you are not on the map; on the continent it is in the right spot. It stays above the icons after each change of size | ADR-0113 | |
| 465 | With the world map open, turn World map arrow off without a reload; close and open the map | The game's own arrow is back. If it is not: write that down, then `/reload` and look again. The page names `/reload` | ADR-0113 | |
| 466 | Turn it on again. Go into a dungeon or cave without a position and open the map | The game's arrow or none, as without Lustre; never ours in a wrong place. Outside, ours is back | ADR-0113 | |
| 467 | Settings for: Minimap arrow; turn on Its own look and pick Flat, Heart, Copper and Ruby; go back to All arrows and pick Gilded | The minimap arrow keeps its own look, the world map arrow is Gilded. With Its own look off, both are Gilded. On again, the minimap arrow is Flat, Heart, Copper and Ruby as before | ADR-0113 | |
| 468 | Click Undo after a shape, a color and a switch; then DaylightUI's Reset page; `/reload` | Undo takes back the last click only. After Reset page every arrow is off and the look is Modern Round, Silver with Sapphire | ADR-0113 | |
| 469 | In DaylightUI turn Motion effects off and open the Arrows page; turn it on again | The example stands still, tilted to the left; then it turns again. The arrows on the maps turn in both cases | ADR-0113 | |
| 470 | With both arrows on, fight an easy hostile mob, open the world map in the fight, and switch an arrow off and on | No "Interface action failed", no Lua error. If an arrow goes away in the fight, it comes back after it | ADR-0113 | |
| 471 | With both on, run about for five minutes with the map open part of the time, then `/reload` and log out and in | No drop in frame rate you can feel. Both arrows are there from the first moment, with the look you picked | ADR-0113 | |
| 472 | With Polestar and DaylightUI on and all eight arrows off, look at DaylightUI's quest arrow and Polestar's arrow; open Lustre, Arrows | Both arrows look as without Lustre. The page has eight switches. RestedXP arrow says "RestedXP is not loaded." and cannot be clicked | ADR-0113 | |
| 473 | Turn on DaylightUI arrow while DaylightUI's own arrow is off (Quest Tracker, Navigation, Arrow to the nearest objective); pick it under Settings for | The page says that DaylightUI's arrow is off and where to turn it on | ADR-0113 | |
| 474 | Turn that arrow on in DaylightUI, with QuestieDB on and a quest with a known place in your log; turn on the spot and walk | Our arrow shows at once and points the same way as DaylightUI's did, with the yards under it. Nothing of DaylightUI's arrow or its light shows from under ours | ADR-0113 | |
| 475 | In DaylightUI change the arrow's color, scale and glow, then the accent to a gradient and back | Our arrow gets larger and smaller with it. DaylightUI's picture does not come back, not even for a moment. Write it down if a gradient shows through | ADR-0113 | |
| 476 | Turn DaylightUI arrow off in Lustre, on, and off again | Each time off, DaylightUI's arrow is back at once, in its color and with its light | ADR-0113 | |
| 477 | Turn on Polestar arrow; follow a Polestar guide to its next goal, turning on the way | Our arrow is where Polestar's was and points the same way. The distance and the words round it stay | ADR-0113 | |
| 478 | Arrive at the goal; then let the guide send you on | At the goal Polestar's own ring shows, not our arrow. On the way again, ours is back. Write it down if both or none show for longer than a blink | ADR-0113 | |
| 479 | Follow a step with a flight, a boat or a zeppelin, if one comes up | Polestar's own sign shows for it | ADR-0113 | |
| 480 | Change Polestar's arrow skin, size and theme in Polestar's settings; turn its arrow off and on | Our look stays and the size follows. With its arrow off there is none, and the page says why | ADR-0113 | |
| 481 | Turn Polestar arrow off in Lustre on the way, then at the goal; look at the chat | Polestar's own arrow or sign is back at once. No message that another addon hides Polestar's arrow | ADR-0113 | |
| 482 | Give DaylightUI arrow and Polestar arrow a look of their own each; drag both sizes to the largest | Two different arrows. On the page the small arrow never turns over the words below it. Write down from which size on the distance is covered | ADR-0113 | |
| 483 | With all arrows on, fight an easy hostile mob on the way; switch each off and on in the fight | No "Interface action failed", no Lua error. The arrows keep turning | ADR-0113 | |
| 484 | Go into a dungeon or cave with both on, and out again | No arrow of ours that stands still or points nowhere; outside, both are back | ADR-0113 | |
| 485 | Turn Polestar off in the game's AddOns list, log in with Polestar arrow still on, then turn Polestar on again and log in | Without Polestar the page says "Polestar is not loaded." and there is no error. With it, our arrow is there from the start | ADR-0113 | |
| 486 | Textures: with All bars on Tube, pick Cast bars under Settings for and click Bevel; then Nameplates and None; cast a spell and look at a nameplate | Cast bars are Bevel, nameplates flat with all that is on them, also their cast bar, all others Tube. Back on "Same as all bars", they are Tube again | ADR-0116 | |
| 487 | Put All bars on None and only Health on Glass | Health bars have the light, no other bar has | ADR-0116 | |
| 488 | Go through all kinds with Bevel on All bars: power, combo points or your class's resource, swing timer, Cooldown Manager bars, damage meter, quest progress, the health bar of a plain tooltip (not a Rich card) | Each has the light, none has it twice (too dark at its foot). If you turned them on: a healer's bar in the healer mana list keeps it when their mana is low, and so does a druid's Energy bar in a fight. DaylightUI's breath bar, loss of control bar and talking head have it too. Bars inside DaylightUI's own windows and on its Rich tooltip cards stay flat: that is known. Write down each other bar that stays flat, or that has it and should not | ADR-0116 | |
| 489 | With Tube on, get a heal cast on you, a damage shield, and start a spell with a mana cost | The parts for the heal, the shield and the cost have no light of their own. The bar below is not darker there | ADR-0116 | |
| 490 | In DaylightUI let raid or party bars fill upward, with Tube on, then turn that off | Upright bars look like an upright rod with the bright line at the left. Turned off, the line is at the top again | ADR-0116 | |
| 491 | Pick a texture for the example that is only light, such as Satin, with Tube on | A line says that the texture has light of its own | ADR-0116 | |
| 492 | With Tube on, go into a dungeon or a group fight with many nameplates; write down the frame rate, then again with None | No clear drop, no Lua error, and no nameplate keeps a light without its bar | ADR-0116 | |
| 493 | Open Color, Textures, Borders, Portraits and Arrows one after another, and scroll each to its end; do it again with DaylightUI's window as small as it goes | The live example stays at the top of each page and follows each click. It is not cut off, and nothing lies over its words or its button. Say if it takes too much of the page (Arrows is the tallest) | ADR-0109 | |
| 494 | Portraits and Arrows: leave the page, search for something, close the window and open it again | The example is away during a search, and is back and moving afterwards | ADR-0109 | |
| 495 | Drag a slider: Strength on Textures, Size on Arrows | The example follows while you drag. The bars and arrows in the game change when you let the mouse button go | ADR-0109 | |
| 496 | Borders: click Bezel, then Daylight Default; search the options for "daylight default" | The example says "Now: Daylight Default" and the border is DaylightUI's own again. The search finds Borders | ADR-0109 | |
| 497 | Textures: pick Tube, then go through ten textures under "Texture of the example", and a few in Look, Appearance, Bar texture | The look stays Tube for every texture | ADR-0116 | |
| 498 | At the end, type `/lbug`. If a page said "An error in Lustre", or a part of Lustre stopped, look for it in the list | No error of Lustre. If there was one, it is in the list, and the page does not blame DaylightUI. Copy the report | ADR-0117 | |
| 499 | Textures: go through every choice of "Color of the example" with Tube on, once with Fire and once with Beaten Metal | The example and the tiles change, your real bars never. The words beside it name the texture and the color. Accent color looks like a bar in your accent; try it with DaylightUI's accent on Daylight gradient too, which shows all its colors. No green or empty square, no words cut off | ADR-0116 | |
| 500 | Pick Class color, then Class gradient; open "Class of the example" and pick three classes | That menu is there only for these two. Your own class is first, then every class of this game once, in your game's language. The colors are those of your unit frames | ADR-0116 | |
| 501 | Pick Reaction, By health, By power type and Dark. Compare them with a friendly, a neutral and a hostile target, and with your power bar. In DaylightUI set the health color to By health, then to Dark, and compare a bar that is not full | Colors match. Reaction and health show three bars, power four with focus, each large and small. The health bars are full, half and low. On a bar that is not full, write down whether the real texture is cut off at the end, as in the example, or squeezed together | ADR-0116 | |
| 502 | Pick One color with a few colors and shades, then V2 gradient with a few gradients; put one of them on your health bar on the Color page and compare | The menus for color and shade, or for the gradient, are there only for that choice. Example and bar have the same colors. With Gradients running upward (Look, Gradients), both run up, and so does Class gradient | ADR-0116 | |
| 503 | With By power type, drag Strength; then make DaylightUI's window as narrow as it goes | The page does not move while you drag. Narrow, the bars may take a second line, and none lies over another or over the words | ADR-0116 | |
| 504 | Pick Class gradient and a class, click "Reset page", then `/reload`; search the options for "color of the example" | The 3D look is gone, the example's color and class are still there, also after the reload. The search finds the menu | ADR-0116 | |
| 505 | Lustre, Borders: pick Jeweled, then a color under Gem color; let a mob hit you | The gems have the exact color, the border keeps its own; both turn red with aggro and go back after it | ADR-0118 | |
| 506 | Pick Bezel, Neon tube, Double line and Jeweled in turn, each with Brushed, Polished and High Polish, in a dark, a strong and a pale color | You still recognize the color you picked. None looks as before | ADR-0118 | |
| 507 | Pick a gradient with four or more colors and a finish; look at a long bar, a window and a portrait | All colors show, no line where two pieces meet | ADR-0118 | |
| 508 | With a finish on, get aggro solo and in a group | The border is clearly red | ADR-0118 | |
| 509 | Settings for: Windows, pick Brushed metal; Frames, Neon tube; Nameplates, Daylight Default. Open bags, the character window and DaylightUI's options; look at unit frames, a tooltip and a nameplate | Each has its own border; only frames glow | ADR-0118 | |
| 510 | Daylight Default for all borders, and Bezel for Nameplates only | Only nameplates change | ADR-0118 | |
| 511 | Set all three back to Same as all borders, then press Reset page | All borders are the same again, then DaylightUI's own | ADR-0118 | |
| 512 | `/reload` and change the profile with different borders set | Everything is as picked; no error in `/lbug` | ADR-0118 | |
| 513 | Portraits, Ring: pick Brushed metal, a few metals and gemstones, each finish | The light runs round the ring and the dark outline stays. Metal and Gemstone are separate rows. There is no Ring color | ADR-0119 | |
| 514 | Brushed metal ring on: try round, square and angled portraits, and Thin, Normal, Thick, Hairline | The metal fits the band and does not spill out or into the portrait. Angled rings lean the right way on both sides. Hairline takes one color | ADR-0119 | |
| 515 | Brushed metal ring on: get threat from an easy hostile mob, then lose it | The red ring shows clearly over the metal and goes away again | ADR-0119 | |
| 516 | Elites, Rares and Your own portrait: pick each image with "Metal or gemstone" | The image has the metal's color and light, its lines stay clear, and there is no square around it | ADR-0119 | |
| 517 | Stack looks off: pick a ring, then an image for yourself, then a circle | Only the last one shows on your portrait, and in the example. The page says what rests | ADR-0119 | |
| 518 | Go back to Ring and click "Use the ring"; then turn Stack looks on and off | The ring shows; then all three; then the ring alone. No pick is lost | ADR-0119 | |
| 519 | Pick None in the look that shows, with others saved | None shows, and the other pages say why | ADR-0119 | |
| 520 | Ring picked, Stack looks off, "Your target" circles on: target a player; then turn Stack looks on | Only the ring at first, and the page says so; then both | ADR-0119 | |
| 521 | On any class: pick a circle of another class; undo; Reset page | It turns behind your portrait in its own colors. Undo and Reset page put all of it back | ADR-0119 | |
| 522 | Look, Appearance, Bar texture: open the menu | Each Lustre texture is followed by six versions with the look in brackets, each with its light on the strip. The wheel and the scroll bar work. The menu opens at the current choice. | ADR-0120 | |
| 523 | Pick Lustre Fire (Tube), then /reload | All bars show Fire with the Tube light, at once and right after the reload. The closed box says "Lustre Fire (Tube)". | ADR-0120 | |
| 524 | Pick Glass on the Textures page while that texture is on | Bars keep Tube. The page says that the look in the name goes first. | ADR-0120 | |
| 525 | Give the player's health bar "Lustre Tide (Bevel)", then back to General | Only that bar changes, then it follows the others again. | ADR-0120 | |
| 526 | Set Window bar texture to Lustre Fire (Tube) | Bars inside DaylightUI's windows get the light, with round ends and nothing sticking out. | ADR-0120 | |
| 527 | Set Shield texture to Lustre Fire (Glass), then get a shield | The shield shows a faint light, also on a slanted frame. | ADR-0120 | |
| 528 | Open Bar background | Only flat names. | ADR-0120 | |
| 529 | Textures page: "Only the flat ones" | The versions leave the menus. The picked one stays on the bars. | ADR-0120 | |
| 530 | Open another AddOn's texture menu | Only the 37 flat Lustre names. | ADR-0120 | |
| 531 | Portraits, Stack looks off: pick a ring, then a circle. Go back to Ring and click None | The circle stays. Undo brings the ring's pick back, and the circle still shows | ADR-0119 | |
| 532 | Portraits: with only the circle showing, click None on Animated circle while a ring is picked | No look shows. The Ring page says why, with a button that shows the ring | ADR-0119 | |
| 533 | Cooldown Manager with buff icons that show. Border glow off in DaylightUI. Lustre, Borders, Settings for Frames: pick Neon tube, change its color, then Same as all borders | The borders of the buff icons light up, change color and go dark at once, without a reload | ADR-0118 | |
| 534 | The same change during a fight with an easy hostile mob | No 'Interface action failed'. The icons follow after the fight | ADR-0118 | |
| 535 | Borders: Windows on Jeweled, Frames on Daylight Default. Open the chat copy window, a chat link and the damage meter's report | All three have the Jeweled border | ADR-0118 | |
| 536 | Nameplates: Execute range on Always, style Band, texture Bar texture. Open Execute range bar texture and pick Lustre Tide (Glass). Bring an easy hostile mob low | The menu has the 3D versions. The faint band has the light, and the lit band has it when the mob is low. The light ends where the band ends, also at a slanted end. The spark and the line stay on top | ADR-0120 | |
| 537 | The same with the styles Whole bar and Band, breathing, and with a mob that is not low | Whole bar: one light, never two. Breathing: the light breathes with the band. Not low: no light besides the faint band's | ADR-0120 | |

For rows 538 to 560 turn on Polestar, DaylightUI's quest tracker and Guide Tandem, and no other guide AddOn. If it asks which plugin you want to use, click Guide Tandem. That turns the other plugins off.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 538 | Look at the AddOns list; log in with a few quests | Guide Tandem's icon there is a crystal arrow in DaylightUI's colors. No question. Polestar's window has DaylightUI's colors, font and border, and the tabs Guide and Quests with the number of quests. The quest list is not in its old place | ADR-0121, ADR-0123 | |
| 539 | Click Quests, then Guide, a few times | The list fills the window at its width; the guide comes back at its old height. No flicker, no old buttons over the rows | ADR-0121 | |
| 540 | Change accent, font and border in DaylightUI (also one of Lustre's borders) | Polestar's windows follow at once | ADR-0121 | |
| 541 | Turn the look off and on | Off: the Polestar skin you had. On: DaylightUI's look | ADR-0121 | |
| 542 | Drag the window, change its width, turn on grow upward, then bars at the bottom | The list and the tabs stay in place on the window | ADR-0121 | |
| 543 | Track many quests | The window stops at its greatest height and the list scrolls | ADR-0121 | |
| 544 | Fight an easy hostile mob with a quest item in the list. Click the other tab, drag the window, use the item. Do it once on each tab | The tabs are dimmed and a click does nothing, not even after the fight. The list follows the drag. The item button works on both tabs. New numbers show at once on the open tab, with a dot on the other. No "Interface action failed" | ADR-0122 | |
| 545 | Accept a quest on Guide; then set Open Quests by itself to On a new quest and accept another | First a dot, then the Quests tab opens | ADR-0121 | |
| 546 | Turn super compact on and off; enter and leave a dungeon | The list goes to its own place and comes back | ADR-0121 | |
| 547 | Turn docking off; `/reload` | The quest tracker is exactly where and how it was | ADR-0121 | |
| 548 | In DaylightUI's quest tracker options, under Behavior, turn off "Use Daylight UI's quest tracker" and reload. On Guide Tandem's page click Turn on, and reload when DaylightUI asks | Off: the game's tracker shows, there are no tabs, and the page has the button. On: the game's tracker is gone and the tabs are back | ADR-0125 | |
| 549 | Turn Daylight Polestar on and `/reload`; then Daylight SPF as well | Guide Tandem does nothing. Its question and one line on its page name it, and with both on they name both. Chat is quiet | ADR-0122, ADR-0124 | |
| 550 | `/reload` on the Quests tab, once in a fight | Quests opens again, in a fight after it ends | ADR-0121 | |
| 551 | Turn Guide Tandem off in the AddOn list and log in | Polestar has your own skin, and the tracker its own place and size | ADR-0121 | |
| 552 | Open Polestar's settings and guide list | Buttons, tick boxes, text boxes, tabs, scroll bars and menus have DaylightUI's colors; the accent shows around a button under the mouse | ADR-0121 | |
| 553 | Pick an accent of your own in Polestar | It stays, on our lines and edges too. Border and background stay DaylightUI's | ADR-0121 | |
| 554 | Switch the Polestar profile twice, then turn Match DaylightUI's look off in each | Each profile has the skin it had before | ADR-0121 | |
| 555 | Turn on growing upward in Polestar and drag the window to the foot of the screen | The row with Guide and Quests moves over the window; you can always see and click it | ADR-0121 | |
| 556 | Open Quests, then pick a guide in each Polestar tab style, also the guide that is already open, and in the switcher's menu | The Guide tab opens each time | ADR-0121 | |
| 557 | Put the quest item buttons on the right in DaylightUI, then on the left; change Polestar's window scale | The buttons stand beside the window, not on it | ADR-0121 | |
| 558 | `/reload` in a fight with an easy hostile mob, with Guide open last | The look is there at once. The quest list is in its own place and the page says that it joins later. After the fight the tabs come, with Guide open | ADR-0122 | |
| 559 | Turn Addon Skins on, first with its part for Polestar on, then with it off; `/reload` each time | On: Guide Tandem leaves Polestar alone, asks which plugin to use, and one line on its page says why. Off: the look and the tabs are there | ADR-0122, ADR-0124 | |
| 560 | At the end, `/lbug` | No error of Guide Tandem | ADR-0117 | |

For rows 561 to 564 turn on Guide Tandem and DaylightUI's quest tracker, on a character that has not picked a guide yet.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 561 | Turn all guide AddOns off and log in; open Guide Tandem's page | No question. One line that no guide AddOn is running, with the names of the five. The quest tracker is in its own place | ADR-0123 | |
| 562 | Turn on Polestar and one more guide AddOn and log in | After the loading screen a small window asks which guide you use. Both guides look as they do without us | ADR-0123 | |
| 563 | Pick one, then the other one under "Your guide"; once more in a fight with an easy hostile mob | Only the picked one has the look and the tabs. It changes over at once, or after the fight, and the page says that it waits. The first window is whole again | ADR-0123 | |
| 564 | Before a pick: press Escape; `/reload`; start a fight while the question is open | Escape closes only the question. It asks again after the reload. In the fight it goes away, and it comes back after it | ADR-0123 | |

For rows 565 to 572 use RestedXP alone (free starter guides), once with its V1 window and once with V2. The page says "Not tested yet".

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 565 | Log in with a few quests | The tabs stand under the window. The page says where DaylightUI's own look for RestedXP is | ADR-0121 | |
| 566 | Click Quests, then Guide, a few times. In V2 let a step advance while Quests is open | Quests: the step list and the boxes of the current steps are gone and the quest list is there. Guide: all back, in V2 with the scroll bar, the mouse wheel and the current step in view. No flicker | ADR-0121 | |
| 567 | Finish a step, take a quest and hand one in while Quests is up | RestedXP goes on as usual, and no part of it shows over the list | ADR-0121 | |
| 568 | Set a hearthstone at an innkeeper on a step that asks for it, with Quests up; then `/reload` | Guide opens by itself and the home is set. After the reload Quests is open | ADR-0121 | |
| 569 | Fight an easy hostile mob on each tab and click the other one | The tabs are dimmed and the click does nothing. Numbers go on. No "Interface action failed" | ADR-0122 | |
| 570 | Drag the window, pull its corner, lock it; put the current steps below the window | The list and the tabs follow. The corner opens Guide. With the steps below, the tabs stand over the window and not on its close button | ADR-0121 | |
| 571 | Take a flight with a long quest list on Quests | The timer bars do not lie on the list or the tabs | ADR-0121 | |
| 572 | Hide and show RestedXP; `/reload`; turn docking off | Its window has the place and size it had, and the tracker its own place | ADR-0121 | |

For rows 573 to 580 use Guidelime with Questie, and DaylightUI's quest tracker, not Questie's. No other guide AddOn. The page says "Not tested yet".

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 573 | Log in and wait a few seconds | Both windows have DaylightUI's look; the tabs stand under the main one | ADR-0121 | |
| 574 | Switch tabs, then fight an easy hostile mob on each tab and click the other one | The tabs are dimmed in the fight and the click does nothing. Numbers go on. No "Interface action failed" | ADR-0122 | |
| 575 | Finish a step or gain reputation with Quests up; then pick another guide there, once in a fight | No part of the guide shows over the list. The new guide opens the Guide tab, after the fight if you were in one | ADR-0121 | |
| 576 | Try each place for the ongoing steps: above, below, pinned, movable, off. Pull them off with the mouse | The tabs never lie on them and go to the free edge; movable ones stay on both tabs | ADR-0121 | |
| 577 | Turn the look off and on; move Guidelime's slider for the background opacity | Guidelime's own look, then ours. Look at the height of the ongoing steps. The background follows the slider, and at 0 the border goes too | ADR-0121 | |
| 578 | On a step with target or item buttons look at them on both tabs, also with the buttons on the right, with and without its scroll bar | DaylightUI's quest item buttons stand one column further out than Guidelime's; each one can be clicked | ADR-0123 | |
| 579 | Make the window very low, then higher | The list goes home and the page says why; then it comes back | ADR-0121 | |
| 580 | Close and open the window with `/lime`; `/reload`. Then set DaylightUI to Questie's tracker | The tabs and the look come with it, at the place and size it had. With Questie's tracker there are no tabs, the page has a button to change it, and chat says nothing | ADR-0121, ADR-0123 | |

For rows 581 to 588 use Zygor Guides, installed by its own client. No other guide AddOn. The page says "Not tested yet".

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 581 | Log in and wait for its window | DaylightUI's border, background and font, and the two tabs over the window. Steps go on by themselves | ADR-0121 | |
| 582 | Turn the look off and on; size the window with the look on | Zygor's own look whole, then ours. The step number keeps DaylightUI's font | ADR-0121 | |
| 583 | Pick another Zygor style with the look on, then turn the look off | The new style is there | ADR-0121 | |
| 584 | Turn the look off in a fight with an easy hostile mob | It changes after the fight, and the page says that it waits | ADR-0122 | |
| 585 | Turn Zygor's fixed height on, note the height, go on a few steps on both tabs, turn the look off and `/reload` | The window has the height you noted | ADR-0121 | |
| 586 | With Quests open go through several steps, also with a quest item; then fight easy hostile mobs for a few minutes | Steps go on. Nothing flashes over the list. A dot on Guide | ADR-0121, ADR-0122 | |
| 587 | At the end of a guide, when Zygor asks how it was, open Quests and click empty spots of the list. Then open Guide | Guide had opened by itself. On Quests nothing of the question shows and nothing of Zygor's opens. It is back on Guide | ADR-0121 | |
| 588 | Drag and size the window on Quests, click its title, open its menus | The list and the tabs follow. The menus lie over the list, and the list over the steps | ADR-0121 | |

For rows 589 to 591 go on with Zygor Guides.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 589 | Let its action bar stand on the window, at two scales; drag the bar off and on, or reset the window, then fight an easy hostile mob | The tabs stand on top of the bar. No "action blocked" | ADR-0121 | |
| 590 | Let a guide end or pick another one with Quests open; `/reload` | Guide opens. After the reload Quests is open, as it was your last pick | ADR-0121 | |
| 591 | Turn "Flip viewer upside-down" on and off | The tabs go and come back, and the page says why | ADR-0121 | |

For rows 592 to 598 use Azeroth Pilot Reloaded alone, with a route loaded. The page says "Not tested yet".

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 592 | Log in; click Quests and Guide a few times | DaylightUI's border, background and font, and the two tabs over the header. Quests: the step and the optional quests are gone. Guide: all back | ADR-0121 | |
| 593 | Finish an objective and a whole step with Quests open | Nothing of the guide flashes over the list or stays on it | ADR-0121 | |
| 594 | Fold and unfold the window on each tab | Folded, the quest list is in its own place. Unfolded, it is back | ADR-0121 | |
| 595 | On a step with an item button fight an easy hostile mob, once on each tab | Numbers go on, the tabs are locked. On Quests the button and its key do nothing. No "Interface action failed" | ADR-0122 | |
| 596 | Turn on the list with the order of quests, repeat row 592, fold it, turn it off while Quests is open | It goes and comes with the guide, and stays away once it is off | ADR-0121 | |
| 597 | Take a flight on each tab; drag the window, make it wider, `/reload` | The timer does not lie on the list or the tabs. Place and width stay | ADR-0121 | |
| 598 | Turn the look off and on; then pick one of its modern themes and `/reload` | Its own look, then ours. With the modern theme our look stays off, the page says so, and the tabs work | ADR-0121 | |

For row 599 use any guide with tabs, and set DaylightUI's quest tracker to hide in dungeons.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 599 | Enter a dungeon while Quests is open, then leave it | The list fades out once, without a flash. It is back outside, and can be read | ADR-0121 | |

For rows 600 to 608 use Shortest Path Forever 1.61, and click Guide Tandem if it asks which plugin you want to use.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 600 | With Guide Tandem off, start a journey and run `/run print(ForeverTrackerHost.Debug())` | Write down where the journey stands and what is printed, to compare with row 608 | ADR-0123 | |
| 601 | Turn Guide Tandem on, without a guide AddOn | Its card has two switches. The journey stands by the quest tracker, in DaylightUI's look, not on the quest item buttons | ADR-0123 | |
| 602 | Track and untrack quests, fold parts of the list, let DaylightUI's list grow upward | The journey follows the edge of the list while it glides, without a gap or a jump at the end | ADR-0123 | |
| 603 | Turn on each guide in turn; open both tabs, drag the window, hide it | The journey stands at the free edge of the window and moves with it. With the window hidden it is by the quest tracker | ADR-0123 | |
| 604 | Drag the journey away. Then right-click its title, Tracker position, Under the quest tracker. Once more with "Lock the tracker" on, then turn our place off | It stays where you put it, and the page says so. The menu brings it back. With the place off it goes to its own | ADR-0123 | |
| 605 | Fight an easy hostile mob while a quest makes the list longer | The journey does not move in the fight, and stands right after it. No "Interface action failed" | ADR-0122 | |
| 606 | Use its menus, Clear, a click on the title, folding and the scroll bar; take a boat or zeppelin and run back from a graveyard | All work. Warnings, gray lines and the current step keep their own colors | ADR-0123 | |
| 607 | Change DaylightUI's font, accent and border; show another Forever AddOn's section in the same column | The journey follows. The other section moves with it on the same background | ADR-0123 | |
| 608 | Turn both switches off and `/reload`; run the line of row 600 again. Then `/lbug` | All as in row 600. No error of Guide Tandem | ADR-0117, ADR-0123 | |

For rows 609 to 618 install (they were missing on 2026-12-28: Daylight Polestar, Daylight SPF and Shortest Path Forever) and turn on Polestar, Shortest Path Forever, Daylight Polestar, Daylight SPF and Addon Skins with its parts for both, and no other guide AddOn.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 609 | Log in | Some seconds after the loading screen one window names all three, what they change, what is turned off for whom, and that the game reloads. It waits for the login windows of DaylightUI, Daylight Autoloot (its overlaps and its news) and Glowey's plugins (their overlaps), and makes way for them within a second | ADR-0124 | |
| 610 | Press Escape; `/reload`; click Not now; `/reload` | Only the question closes. One line in chat each time. It asks again after each reload | ADR-0124 | |
| 611 | Move the mouse on and off the Guide Tandem button a few times. Then start a fight with an easy hostile mob while it is open, with the mouse on the Guide Tandem button | The button lights up without a flicker. The window goes away and comes back after the fight. No "Interface action failed" | ADR-0016, ADR-0124 | |
| 612 | Click the button with the names of the others; `/reload` twice | No reload by itself, no question, no line in chat. The page has its line and a button | ADR-0124 | |
| 613 | Click Choose on the page, also in a fight. While it is open, click the options beside it, then drag them over the place of the question | The question opens over the options and stays in front; in a fight it comes after it, and the page says so. No click on another window reloads the game | ADR-0124 | |
| 614 | Click Guide Tandem; look at the AddOn list for this character and for another one | One click reloads the game. The two are off here and on there. Addon Skins is on; only its two switches are off | ADR-0124 | |
| 615 | Row 614 again after `/console ActionButtonUseKeyDown 0`, then after `1` (turn the others on again each time) | One click reloads each time | ADR-0124 | |
| 616 | Answer for Daylight Polestar only, with Daylight SPF off; then turn Daylight SPF on and `/reload` | It asks again and names both | ADR-0124 | |
| 617 | Turn both off yourself after that answer, `/reload`; then turn one on again | Guide Tandem works at once. It asks again when the other one is back | ADR-0124 | |
| 618 | Turn on RestedXP too, with Addon Skins' part for it on; pick RestedXP. Then `/lbug` | First the question which guide, then the one which plugin, for that part. Never two windows. No error of Guide Tandem | ADR-0117, ADR-0124 | |

### Tilted arrows and three more guides

Turn on one guide AddOn at a time. The arrows are on Lustre's Arrows page.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 619 | Turn on the arrow of the guide you use, View on Tilted, and turn all the way round on the spot, at Size 1 and at the largest | Our arrow lies in front of you, domed, with its gem set into the metal. It turns smoothly and points where the guide's own did. Write it down if you see thin lines where its four sides meet | ADR-0126, ADR-0170 | |
| 620 | Go through all sets and shapes; click View From above and Tilted | Each lies tilted with its inset in its place; Plain has none. From above it stands flat | ADR-0126 | |
| 621 | Settings for: Minimap arrow, with Its own look on | There is no View. The arrows on both maps are seen from above | ADR-0126 | |
| 622 | Zygor: turn its arrow on, follow a step, arrive, take stairs or a flight if one comes up; pick another arrow skin in Zygor; start a fight with an easy hostile mob | Ours shows on the way, Zygor's own signs at the other times. With another skin ours is back within two seconds. No "Interface action failed" | ADR-0126 | |
| 623 | Guidelime: turn its arrow on before a guide has shown one, then follow a step, with both of its arrow styles. Azeroth Pilot: the same with its one arrow | Ours comes within two seconds of theirs and points the same way. It glides, without jumps | ADR-0126 | |
| 624 | Turn each of them off again on the way; then `/lbug` | Their own arrow is back at once in its color. No error | ADR-0126 | |

### Borders for small icons, other addons and the minimap

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 625 | Before picking anything for the new places, with Windows on Bezel and Frames on Jeweled: look at icons, the minimap, Mage's Table and RestedXP | All look as before the update | ADR-0127 | |
| 626 | Other addons on Double line; `/reload`; open RestedXP's item and target boxes and Mage's Table | Their boxes have Double line; DaylightUI's own windows do not. No Lua error | ADR-0127 | |
| 627 | Minimap on Neon tube; `/reload`; wait 10 seconds | The box around the map has it, unit frames do not | ADR-0127 | |
| 628 | Small icons on Bezel; in Mage's Table's options move the button size from 24 to 56 | The buttons keep Bezel at every size, with no flicker | ADR-0127 | |
| 629 | Small icons on Neon tube, Cooldown Manager icons showing; fight an easy hostile mob and pick Daylight Default during the fight | No "Interface action failed"; the icons change after the fight | ADR-0127 | |
| 630 | Lustre and Guide Tandem, page Overview: read it, make DaylightUI's window narrow and wide, change its text scale and theme | The mascot stands at the left with the words beside him at every size; nothing overlaps or is cut off; the text takes the theme's colors | ADR-0128 | |
| 631 | Lightning Bug: click About, then Errors; `/lbug test`, then `/lbug about`; close and open the window; once more with DaylightUI turned off, and with its largest text scale | The mascot and the words take the place of the errors and give it back; after `/lbug about` the bug still glows for the new error; the window opens on the errors; no line runs out of the window | ADR-0128 | |
| 632 | Look at Lightning Bug in the AddOn list and on the minimap, then `/lbug test` | A lightning bug with a glowing yellow tail, without a disc of its own (the minimap adds its usual round border). On the button its tail light pulses until you open the window | ADR-0129 | |
| 633 | `/lbug`; look at the window's top; once more with DaylightUI turned off | The lightning bug stands before the title "Lightning Bug". No colored line along the top edge, apart from the border you picked | ADR-0129 | |
| 634 | Lustre, Borders: pick Bezel, then Shine Every 8 seconds; watch the example, a window and your unit frame | A light runs from the top left to the bottom right, on the border only. It bends round corners without a jump or a gap, and never lies on the contents | ADR-0132 | |
| 635 | Shine on When it opens: open and close your bags and DaylightUI's windows; hover over items | It runs once at each opening. Tooltips, action buttons and nameplates have none | ADR-0132 | |
| 636 | Go through all six styles with Shine on, and a frame with an angled end or a portrait set into it | The light follows each border's shape, and stops where the portrait begins | ADR-0132 | |
| 637 | Resize a window while the light runs; turn Motion effects off and on in DaylightUI; then Shine Off; `/lbug` | The next run fits the new size. With motion off nothing runs and the page says why. After Off nothing is left. No error | ADR-0132 | |

### Fonts

Restart the game first: a `/reload` does not find new files.

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 638 | DaylightUI's options, a font menu: look for the names that start with Lustre | 34 names, from Lustre Almendra to Lustre Urbanist Bold | ADR-0135 | |
| 639 | Pick Lustre Outfit, Lustre Questrial and Lustre Fondamento one after the other for the window text | The text changes each time. No letter is an empty box | ADR-0135 | |
| 640 | Pick Lustre Jost Bold for the unit frames; `/reload`; then restart the game | The font is still there both times, from the first moment. No Lua error | ADR-0135 | |
| 641 | Fight an easy hostile mob with Lustre Fira Code picked | Numbers count without jumping sideways. No Lua error | ADR-0135 | |

### The Info Bar

Restart the game first: a `/reload` does not find new files. Do these with your usual character.

#### Setting it up

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 642 | Lustre's options, the Info Bar page, with the Info Bar off | An example bar, the words "The Info Bar is switched off", and a list that already holds the first items | ADR-0137 | |
| 643 | Click "Turn it on" | One bar along the bottom, from edge to edge. DaylightUI's Data bar is gone and its action bars moved up. No Lua error | ADR-0137 | |
| 644 | Look at the icons on the bar and in the page's list | The game's own pictures, or ours in color. No green squares, no question marks | ADR-0139 | |
| 645 | Pick each look for bar 1: rock, metal, wood, glass, the nine classes, then "Like DaylightUI" | A realistic background each time, without a seam, not stretched. **Write down** where you see something repeat. Text can be read on each | ADR-0141 | |
| 646 | With Rock picked, try each choice for the text: fits the look, plain, shadow, outline, both | The text changes at once. "Fits the look" gives outline and shadow | ADR-0141 | |
| 647 | Change bar 1's thickness from the least to the most | A thin bar shows a slice of the picture, a thick one shows it larger. It is never squeezed | ADR-0141 | |
| 648 | Set the width to fit, then to a fixed length, then to the whole edge | As long as its items; then the length you set; then from edge to edge | ADR-0137 | |
| 649 | Turn on bars 2, 3 and 4. Put the four bars at the top, bottom, left and right, all with the same look | The side bars end at the top and bottom bars. The picture starts at another place on each bar and runs down the upright ones. Sections on upright bars run from Top to Bottom | ADR-0137, ADR-0141 | |

#### Items and their places

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 650 | Page: "Add..." with several bars on, then again with one bar and one section left on | It asks for the bar and the section. The second time it does not ask | ADR-0137 | |
| 651 | Page: drag an item by its line in the list to another section. Do it again and press Escape before you let go | A line shows where it will land, and it lands there. After Escape nothing has moved | ADR-0137 | |
| 652 | On the bar: drag an item with the left button, then one with the right button, also to another bar | A copy follows the pointer and it lands at the mark. No click fires | ADR-0137 | |
| 653 | Lock the positions, then drag with the left and with the right button | Left: nothing moves, a click still works. Right: it moves | ADR-0137 | |
| 654 | Turn off a section that holds items, then turn it on again | **Write down** what the page says about its items. They come back | ADR-0137 | |
| 655 | Set an item to its name in place of its icon, then to one-color icons | "Durability:" in place of the anvil; then white icons | ADR-0137, ADR-0139 | |

#### What the items show

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 656 | Loot coins, hand in a quest, sell something, repair, take a flight, then point at Currency | Each amount stands under its own source. **Write down** what lands under "Other" | ADR-0137 | |
| 657 | Wait some seconds and point at Currency again | All currencies the game has, with icons, names and how many. Battleground marks and event tokens show, also at 0. No stutter | ADR-0137 | |
| 658 | Set the money to text, then to coin icons | "2g 1s 45c"; then an icon before each number | ADR-0137 | |
| 659 | Point at Durability, first away from a vendor, then at one that repairs | Each piece with its percentage. The cost to repair, or a plain sentence that it is not known yet | ADR-0137 | |
| 660 | Point at Bags; click it; then use an item from a bag | Each bag with its room, and what is worth selling. The bags open. The item is used, with no "action blocked" | ADR-0137, ADR-0140 | |
| 661 | Point at Professions before you open any profession window. Open and close one, then point again | First it asks you to open the window once. Then the recipes that can still give a point, in the game's colors | ADR-0138 | |
| 662 | The same with Glowey's Recipes on, with Mining or Herbalism | What you can gather for points, and what comes next. Without that AddOn, one line names it | ADR-0138, ADR-0140 | |
| 663 | Skills: change your weapon and hit easy hostile mobs until a point is gained | The bars follow the weapon in your hand, and the number rises | ADR-0137 | |
| 664 | Spec and character: compare its tooltip with the character window, then kill something and hand in a quest | The same numbers. The XP of this session is right | ADR-0137, ADR-0166 | |
| 665 | Performance, Friends, Guild, Party Loot, Speed and Mail: point at each and click each | Numbers match the game's own windows. The windows open. No "action blocked" | ADR-0137 | |
| 666 | Location: walk between two zones and past a border of a subzone; click it | Name, levels and PvP color change. The world map opens | ADR-0137 | |
| 667 | Clock: try 12 and 24 hours, realm time, and the sun or moon | The time is right. The sun shows by day, the moon by night | ADR-0137 | |
| 668 | Hearthstone: point at it, click it, then click it again with "Cast on key down" off in the game's options | The inn's name. It casts once each time | ADR-0137 | |
| 669 | Lightning Bug: type `/run error("info bar test")` | The item counts one more and turns red. Pointing at it lists the error, a click opens the window | ADR-0137 | |

#### In a fight, and off again

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 670 | Fight an easy hostile mob: point at every item, and click Bags, Friends, Guild, Location and Skills | No Lua error and no "action blocked". Some lines say that they show after the fight | ADR-0137 | |
| 671 | Start to drag an item, then get into a fight | The drag ends and the item stays where it was | ADR-0137 | |
| 672 | Turn the Info Bar off during a fight, then end the fight | No "action blocked". After the fight DaylightUI's Data bar and action bars are back in their places | ADR-0137 | |
| 673 | Turn it on again, `/reload`, then restart the game | Bars, items, looks and places are kept. **Write down** the frame rate with four bars on and with none | ADR-0137 | |
| 674 | In a dungeon or a battleground, when you next go: point at Guild, Spec and Speed | No Lua error. Values the game hides are dimmed or say so | ADR-0137 | |
| 675 | Bid on something at the Auction House and get outbid; take the gold from the mail; point at Currency | The returned bid stands under the Auction House, not under Mail | ADR-0137 | |
| 676 | Settings for Currency: pick a character you no longer have, then "Take it out of the list" | It asks for a second click, then the character is gone from the list | ADR-0137 | |
| 677 | An upright bar with Currency and Location | Gold, silver and copper stand below each other. Long names wrap between words and are not cut | ADR-0137 | |

#### Day and Night

| # | Do | You should see | Checks | Result |
| --- | --- | --- | --- | --- |
| 678 | After a full restart: Lustre, Day and Night. Look at the example, then click Turn it on | In the example a day passes in half a minute: the sun rises behind the hills, sets, and the moon follows. Then the scene stands at the top of the screen, with the time. **Write down** any green or black area (a file the game does not load) | ADR-0143 | |
| 679 | Click each shape and each landscape, then each border style for it on the Borders page | Each one shows at once, cut cleanly to its shape. Nothing sticks out over the border but the sun or moon on the ring and the line | ADR-0143 | |
| 680 | Compare the scene with the world and the game's clock. Set Sunrise and Sunset so that they fit | The time is the realm's. **Write down** when it gets light and dark in the game | ADR-0143 | |
| 681 | Wait for the next minute, then look again after a quarter of an hour | The time changes with the minute, and the sun or moon has moved | ADR-0143 | |
| 682 | Point at the scene. Then hold the right mouse button on it and turn the camera | The tooltip has your time, the realm's and the resets. The camera turns | ADR-0143 | |
| 683 | `/dui unlock`: move it and scale it. Then change Width, and `/reload` | It has a handle named Day and Night. It stays where you put it | ADR-0143 | |
| 684 | Ring, Round the minimap on. Then scale or move the minimap in unlock mode | The ring lies round the map, touches it, and follows it. The map's own buttons still work. **Take a picture** | ADR-0143 | |
| 685 | Turn Round the minimap off again | The ring is back where it stood, with its handle | ADR-0143 | |
| 686 | Fade: Fades in combat. Fight an easy hostile mob | It fades and comes back. No Lua error and no "action blocked" | ADR-0143 | |
| 687 | Reset page, then switch it on and off | All settings and the place are as at the start. Off leaves nothing on the screen | ADR-0143 | |
| 688 | `/run error("color test")`, open Lightning Bug, look at the report. The same in a light style of DaylightUI | Files, line numbers and words in quotes each have a color, and all read well. **Take a picture** | ADR-0144 | |
| 689 | Press Copy, copy, paste it in a note outside the game. Then drag over a few words in the report, copy and paste those | The text turns plain while you copy, and no code like `cff5cc7ff` is in what you paste. The colors come back after a click elsewhere | ADR-0144 | |
| 690 | Type /lbug sound test, then /lbug status | You hear the buzz. The status says when it was tried and that the game says the buzz played. | ADR-0146, ADR-0151 | |
| 691 | Type /reload, wait 5 seconds, type /run error("color test"). Wait 5 seconds and type it again | The buzz plays the first time, not the second. | ADR-0146, ADR-0151 | |
| 692 | Type /lbug button never, then /run error("hidden button test"). Afterwards type /lbug button errors | The buzz plays although no bug button shows. The button comes back at the end. | ADR-0146, ADR-0151 | |
| 693 | Play until an AddOn has an action blocked, then open /lbug | One buzz for the first blocked action. Two different blocked functions of one AddOn are two rows. | ADR-0146, ADR-0151 | |
| 694 | Open /lbug, pick an error, open the tab Report | A colored report without a ```text line. Beside Copy as: GitHub, Discord, Plain text. | ADR-0146, ADR-0151, ADR-0200 | |
| 695 | Click GitHub on that tab, press the copy keys, and paste into a new GitHub issue's preview | The text is selected at once. GitHub shows a title, a table with two clean columns, the message, and a stack that folds open. | ADR-0146, ADR-0151, ADR-0200 | |
| 696 | Click Discord, press the copy keys, and paste into a Discord message | It fits in one message: a bold first line, one code block, and "What I was doing:" at the end. | ADR-0146, ADR-0151 | |
| 697 | Click Discord on the tab Report. Type /reload, open /lbug, pick an error and press Copy | The dialog Copy the report opens on Just the text, with Discord still the picked format. | ADR-0146, ADR-0151, ADR-0200 | |
| 698 | Pick an error of Lustre, Guide Tandem, Sundry or Lightning Bug, press Report, copy the address and open it in the browser | The dialog opens on the best place, GitHub. The bug form opens with the AddOn, the version, the client and the report filled in. | ADR-0146, ADR-0151, ADR-0200 | |
| 699 | With Polestar and Match DaylightUI's look on, take a step with several mobs and look at the rows under the guide window. Move the mouse over one | The rows have the color of DaylightUI's buttons, a light line on top and a thin black rim. The edge takes your accent under the mouse. | ADR-0146, ADR-0151 | |
| 700 | Walk up to a listed mob, click its row, fight it, and click another row in the fight | The row gets a green edge while the mob is close. The clicks target as before, with no "action blocked" message. | ADR-0146, ADR-0151 | |
| 701 | Look at the step that Polestar's arrow points at | An outline in your accent goes round the whole row, inside the window's border. The thin line at the far left is gone. | ADR-0146, ADR-0151 | |
| 702 | In DaylightUI's options, Guide Tandem, change Mark of the current step to Filled row, Wide bar and Polestar's own line | It changes at once. On the filled row the small gray line, such as the drop chance, can still be read. | ADR-0146, ADR-0151 | |
| 703 | With Shortest Path Forever on, set Who shows the way to Shortest Path Forever, then back to Polestar | Only the picked one shows an arrow and a route. Polestar's guide window stays. | ADR-0146, ADR-0151 | |
| 704 | With Polestar guiding, start a journey in Shortest Path Forever, open Guide Tandem's page, then type /path clear | The page says why Polestar shows no arrow. After /path clear Polestar's arrow comes back. | ADR-0146, ADR-0151 | |
| 705 | Borders page: pick a style for all borders. Look at tiny icons, small icons and a window. | The smaller the icon, the thinner its border. Windows look as before. | ADR-0147, ADR-0148, ADR-0150 | |
| 706 | Look at Mage's Table (the spell ring and the small icons on top). | Thin borders, and each picture fills its border with no empty ring. | ADR-0147, ADR-0148, ADR-0150 | |
| 707 | Go into a fight with an easy mob and out again, with Mage's Table open. | No error. The icons are still filled to the border. | ADR-0147, ADR-0148, ADR-0150 | |
| 708 | Keep Action buttons on Daylight Default and move Border width for all borders. | The action buttons do not change. | ADR-0147, ADR-0148, ADR-0150 | |
| 709 | Pick a style for Action buttons. Try square, circle, diamond, hexagon, octagon and shield. | Every shape has the border, and the icon stays inside it. A proc or a press still shows DaylightUI's color. | ADR-0147, ADR-0148, ADR-0150 | |
| 710 | Cast a spell and look at the cast bar with its icon. | No gap between icon, bar and border. This bar keeps its width whatever the slider says. | ADR-0147, ADR-0148, ADR-0150 | |
| 711 | Settings for Nameplates: set Border width to 50%, then switch between Daylight Default and a style. | The border gets thinner and the health bar always fills it. | ADR-0147, ADR-0148, ADR-0150 | |
| 712 | Change a unit frame's border thickness in DaylightUI, then set Borders back to Daylight Default. | The thickness you set is still there. | ADR-0147, ADR-0148, ADR-0150 | |
| 713 | Day and Night: look at the arch, the low arc, the line and the ring. | No rims. Each has the border of your frames, bent to its shape (rows 805 to 808). | ADR-0150, ADR-0164 | |
| 714 | Borders page, Settings for Day and Night: pick another style, then Same as Frames. | Only Day and Night changes, then it follows the frames again. | ADR-0147, ADR-0148, ADR-0150 | |
| 715 | Portraits page, your circle: set sparks to Few, then More. | Bright sparks flash on the example and on your own portrait within a few seconds. | ADR-0147, ADR-0148, ADR-0150 | |
| 716 | Turn on Reverse direction. | Every layer turns the other way, sparks too. | ADR-0147, ADR-0148, ADR-0150 | |
| 717 | Switch Width between Full and Narrow. | The circle gets smaller. The hole round your portrait stays the same. | ADR-0147, ADR-0148, ADR-0150 | |
| 718 | Log in with the settings you have now and open Lustre, Info Bar. | Every bar stands where it stood. They are called Bar 1 to Bar 4, with no edge in the name. A bar you had dragged away earlier says Place: Free. | ADR-0149 | |
| 719 | Look at "AddOns that add more" with DaylightUI's Auction House module and Auctionator on. Pick Auctionator under "Prices from", then point at Bags on the bar. | The list says who is used and why. After the pick it says "Used, your choice" at Auctionator, and the tooltip names Auctionator for the prices. | ADR-0149 | |
| 720 | Pick Automatic. On DaylightUI's Professions page set "Profit prices from" to Auctionator and come back. | The list says "Used, DaylightUI's Professions page says so" at Auctionator. | ADR-0149 | |
| 721 | Set Place of Bar 1 to Top, Bottom, Left and Right, one after the other. | It goes there. At Left and Right it is vertical with its items below each other, else horizontal. | ADR-0149 | |
| 722 | At Left, set Direction to Horizontal. At Bottom, set it to Vertical. | The bar turns and stays at its edge. The vertical bar at the bottom does not push your action bars up. | ADR-0149 | |
| 723 | Set Place to Free, type /dui unlock, drag the bar to the middle, lock, then /reload. | With Free it first stays where it was. After the /reload it is where you dropped it. | ADR-0149 | |
| 724 | Put Bar 1 and Bar 2 both at Bottom, and give Bar 2 a fixed length. In /dui unlock slide Bar 2 sideways, then drag Bar 1 up into the screen, and lock. | Before the drag the bars lie on each other. After it Bar 1 says Free, and Bar 2 still says Bottom and stands on the bottom edge. | ADR-0149 | |
| 725 | In /dui unlock make a bar bigger with the mouse wheel and lock. Attack an easy mob, change the bar's Place in the fight, and finish the fight. | No error and no "action blocked" message. The bar is in its new place at the latest after the fight, and still as big. | ADR-0149 | |
| 726 | Type a name in the Name box and press Enter. Look at "Settings for", the list of items and /dui unlock. | The name is everywhere. In unlock mode it reads "Info Bar: " and the name, without a /reload. | ADR-0149 | |
| 727 | Change the name and press Escape. Then empty the box and press Enter. | Escape keeps the old name. The empty box gives "Bar 1" back. | ADR-0149 | |
| 728 | On a vertical bar with the Rock look, point at items, drag one up and down with the right mouse button, then drag it onto a horizontal bar. | The picture is turned, not stretched. Tooltips open to the side with room. The item lands where the mark was. | ADR-0149 | |
| 729 | Open Lustre's settings, page Cursor. Watch the example, then click through all looks of Around the cursor and Trail. | A pointer moves by itself over snow, grass and a cave. Every look is clearly different and easy to see on all three grounds. All names on the tiles can be read. | ADR-0155 | |
| 730 | Turn on Around the cursor and close the settings. Move the mouse slowly and quickly, also over open windows, and click on things. | The animation follows the pointer and lies above the windows. No ring is drawn. All clicks work as before. | ADR-0155 | |
| 731 | Move Opacity of Around the cursor, of the trail and of the ring from the lowest to the highest value. For the ring, cast something meanwhile. | All go from faint to fully bright, the global cooldown and cast rings too. | ADR-0155 | |
| 732 | Turn on Trail with the look Ribbon and draw fast circles and sharp turns with the mouse, clicking now and then. Do the same with Light, Comet and Falling sparks. | The first three are one line without gaps or thin stripes, also at a click; it narrows in the sharpest turns. Sparks fly off and fall, their tails behind them. All fade away by themselves. | ADR-0155 | |
| 733 | Under When it shows pick While the mouse moves, then When you shake the mouse, then When it moves after a rest. Try each as the line below it says. | It appears only at that moment and fades out after the seconds you set. A normal quick movement does not count as a shake. | ADR-0155 | |
| 734 | Hold the right mouse button and turn the camera, then the left one. Then hold both and let go of only one while you go on turning. Then click both quickly. | Everything round the pointer is gone while the camera turns, also with one button left, and back right after the last one. A quick click does not make it flicker. | ADR-0155 | |
| 735 | Turn on Ring. Fight an easy mob: use instant spells, cast one with a cast time, and channel one if you have one. | A thin ring runs down with each global cooldown and ends with a short light. The outer ring fills with a cast, with a light at its tip, and runs down with a channel. No error in Lightning Bug. | ADR-0155 | |
| 736 | With all of ours off, turn on Cursor ring in DaylightUI (Quality of Life) and open our page. Click Turn it off, then Undo. Then turn on our Ring, and off again. | The page says that DaylightUI's ring is on. The button turns it off and Undo brings it back. There are never two rings: DaylightUI's rests while ours is on and is back once ours is off. | ADR-0155 | |
| 737 | With our Ring on, turn DaylightUI's Cursor ring off and on again in its settings. Open our page with Settings for: Ring. | Only DaylightUI's ring shows. Our page says that ours waits. Use this one brings ours back. | ADR-0155 | |
| 738 | With DaylightUI's Cursor ring on and ours off, start a fight with an easy mob and turn on our Ring during it. Look at our page, then end the fight. | Never two rings. In the fight the page says that ours shows after it. Once the fight is over, ours takes the place of DaylightUI's. | ADR-0155 | |
| 739 | Turn off Motion effects in DaylightUI, look at the pointer, then turn it on again. | The animation and the ring stand still but follow the pointer, and there is no trail. With Motion effects on, all moves again. | ADR-0155 | |
| 740 | Change the UI scale and look at the pointer again. With Trail on, hide the interface with Alt+Z, move the mouse to the other side of the screen, and press Alt+Z again. | Everything is still centered on the pointer. With the interface hidden, our pieces are hidden too. When it comes back, no line shoots across the screen. | ADR-0155 | |
| 741 | On our page set Distance from the cursor to 120, then Size of the ring to 160. | The example shows all of it, drawn smaller, and says so. On the screen it has the full size. | ADR-0155 | |

#### Round of 2026-12-30: tiles, Spec, Party XP, Activity, Banners and Scenes

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 742 | With DaylightUI on, type /lbug test, then /lbug. | One row of seven tiles under the title, no text cut off or overlapping, and five tiles above the report. | ADR-0156 | |
| 743 | Point at every tile of the top row. Drag the window by the Problems tile. | Each has a tooltip. Only Errors, Blocked and Warnings light up. The window moves. | ADR-0156 | |
| 744 | Click Errors, then click it again. | The tile gets a thicker red edge and a light red wash, and the list shows only errors. The second click brings all back. | ADR-0156 | |
| 745 | Click Blocked, leave the window open and type /lbug test. Go to About and back. Then close and open the window. | Under the list it says how many are hidden and "(1 new)", also after About. After opening again the test error is at the top. | ADR-0156 | |
| 746 | Click Warnings. Then type /lbug warnings on, and /lbug warnings off to go back. | "No warnings this session" and how to record them. The hint goes at once when you turn it on. | ADR-0156 | |
| 747 | Set DaylightUI's Text scale to 1.6 with the window open, then back to 1. | The tiles grow or take a second row and nothing is cut off. At 1 all is as before. | ADR-0156 | |
| 748 | Turn DaylightUI off, /reload, and look at the window once more. Turn it on again. | The plain window has the same tiles. | ADR-0156 | |
| 749 | Info Bar page: add Spec and character to a bar. Compare its tooltip with the talent window. | The round class icon and the name of the tree with the most points. The numbers of the talents are the same. | ADR-0157 | |
| 750 | Left-click Spec. Then attack an easy mob and click it in the fight. | The talents open. In the fight only a line in the chat, no error. | ADR-0157 | |
| 751 | With two sets of talents: right-click, pick the other one and stand still. On the page, give both sets a name. | The bar follows after the cast. The names are in the tooltip and the menu, also after a /reload. | ADR-0157 | |
| 752 | Have DaylightUI's Data bar on and the Info Bar off. Attack an easy mob and turn the Info Bar on in the fight. The next fight, turn it off. | Always one bar. A line under the switch says which one waits for the end of the fight. | ADR-0157 | |
| 753 | Add Party XP to a bar and point at it while you are alone. | An XP icon with "Party XP", dimmed. Your own row with a percent and a bar. | ADR-0158 | |
| 754 | Group with somebody without Lustre. | Their name in class color, their level and "XP not shared". If you see a percent, tell me: then the game gives it. | ADR-0158 | |
| 755 | Group with somebody who has Lustre with Party XP on a bar, or who shares with Polestar. | Their percent within about 10 seconds, marked "from Lustre" or "from Polestar". | ADR-0158 | |
| 756 | Turn off "Share your XP with your group" and gain XP. | The other player's number for you stays as it was. | ADR-0158 | |
| 757 | Add Activity to a bar, wait a minute, and click it. | A bell, no flood of entries, no error. The window opens with Today and Earlier. Escape closes it out of a fight. | ADR-0158 | |
| 758 | Play on until a guild member gains a level, joins or leaves. | The number on the bar goes up within a few minutes. The tooltip tells who and how long ago. | ADR-0158 | |
| 759 | Look whether guild news and guild achievements ever show up. | Just tell me yes or no. I do not know whether Forever has them. | ADR-0158 | |
| 760 | Enter a dungeon and point at Activity. Look again after you leave. | It says that the guild list is hidden. Nobody shows as having left. | ADR-0158 | |
| 761 | Right-click a person in the window. Mute them, then unmute them in the item's settings. | Whisper, invite and mute. A muted person is gone from the list and comes back. | ADR-0158 | |
| 762 | Turn on the card. When a guild member or friend gains a level, press Say grats. | The card waits until a fight is over. One message goes out, only on your click. | ADR-0158 | |
| 763 | Turn on sharing and read the text beside it. If a guild mate has Lustre with it too, loot or craft something rare. | The text names all that is sent. The guild mate sees the entry, with the item's name and color. | ADR-0158 | |
| 764 | Open the page and pick each style for Level up, New zone and Reputation. | The example comes in, stays and goes, easy to read on snow, grass and in a cave. | ADR-0159 | |
| 765 | Press the button that shows it on the screen, for each banner and a few styles. | Only our banner, with none of DaylightUI's letters behind it. | ADR-0159 | |
| 766 | Walk into another zone, then into a small area of it. | The full banner, then a smaller one. | ADR-0159 | |
| 767 | Gain a level, or some reputation, with a style picked. | The right level and gains, or the right standing with its bar. Never two banners at once. | ADR-0159 | |
| 768 | Press Alt+Z during a banner and again two seconds later. Once more, but wait until it must be over. | The banner is still there and goes in time. The second time nothing is left behind. | ADR-0159 | |
| 769 | Set the speed to 0.5 with Constellation for New zone, and walk between small areas. | You can still read the small banner. | ADR-0159 | |
| 770 | Scenes: preview the forge at Behind everything, Above the bars, and Above all but windows, with your bags open. | It moves in front of the bars, then in front of the frames, but never in front of the bags. Buttons still take clicks. | ADR-0159 | |
| 771 | Turn on each moving layer and preview its scene. | These lie over the scene, also over the photoreal ones. Nobody has seen them yet. Tell me for each: keep, change or drop. | ADR-0159 | |
| 772 | Preview a raised scene and attack an easy mob. | The scene goes at once. No error and no "action blocked" message. | ADR-0159 | |
| 773 | Set a banner back to DaylightUI's own and preview it. Turn off Motion effects and preview one of ours. | DaylightUI's banner is whole again. With Motion effects off, ours stands still. | ADR-0159 | |

#### Cast Bar

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 774 | Set DaylightUI's cast bar to "Between your frame and the target's". On Lustre's Cast Bar page pick Bottom, target an easy mob and cast. Then pick Top. | The lower edges line up, with the same gap at both ends. Top puts the bar exactly where it was. | ADR-0160 | |
| 775 | With Bottom, try straight, slanted and flipped frame ends, the Ribbon style, and the target frame switched off. | The bar never touches a frame. In Ribbon it lines up with the power line. | ADR-0160 | |
| 776 | In /dui unlock move the target frame lower than yours and lock. Then move it very close to yours and lock. | The bar follows your frame. With too little room it goes back to the top place. | ADR-0160 | |
| 777 | Attack an easy mob and switch between Top and Bottom in the fight. | The bar moves only after the fight. No "action blocked" message. | ADR-0160 | |
| 778 | With Bottom, fight an easy mob with your weapon and cast now and then. | Tell me if the swing timers below the bar are in the way. | ADR-0160 | |
| 779 | Turn on the spell rank and the target. Cast at a mob, at yourself, an area spell and a channel. | "Frostbolt (Rank 3) > Name". No name where there is no target. Never the rank twice. | ADR-0160 | |
| 780 | Queue a second spell on another target during a cast. | The first cast keeps its own target. | ADR-0160 | |
| 781 | Turn on "Who interrupted you". Let a mob interrupt you, if you meet one that can. Then stop a cast by moving. | Only the first names someone. | ADR-0160 | |
| 782 | Turn on the icon and the latency number, and cast a spell with a long name. | Nothing overlaps. Tell me how the fill looks behind the icon. | ADR-0160 | |
| 783 | Make several bandages or other items at once. | DaylightUI's count, such as 3/50, is unchanged. | ADR-0160 | |
| 784 | Press the buttons for DaylightUI's latency zone, channel ticks and instant casts. Then turn all of ours off and /reload. | Each opens the right place. Afterwards the cast bar is as DaylightUI has it. | ADR-0160 | |
| 785 | Put Party XP on a bar and join a group for the first time. Then /reload. | One line in the chat says that your XP is shared and where to turn it off. It never comes again. | ADR-0158 | |

#### Lustre Circles

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 786 | Open Portraits, Animated circle, before you link Lustre Circles. Press Show link on the card "More circles". | The card says the pack is not out yet. The link stands in a box, marked to copy. | ADR-0161 | |
| 787 | Run dev:link, restart the game and open the same page. | The card is gone. 17 more circles, each with the name of its talent tree. | ADR-0161 | |
| 788 | Try the circles of your mage: Pyre and Glacier. Then look through the others, large and small, narrow, on snow and grass. | Tell me for each: keep, change or drop. No square edges, no missing pictures. | ADR-0161 | |
| 789 | Pick a circle of the pack and /reload. | It is there right after login. | ADR-0161 | |
| 790 | Turn on "Follow my talents". | Your portrait shows the circle of the tree with the most points, and the note names the right tree. Off: your pick is back. | ADR-0161 | |
| 791 | Switch Lustre Circles off in the AddOn list and /reload. Then press Switch on. | Your class's first circle stands in and the page says why. Then yours is back. | ADR-0161 | |
| 792 | /reload during a fight with an easy mob, with a circle of the pack picked. Open the circles in a fight too. | The stand-in shows until the fight ends. No stutter, no error. | ADR-0161 | |

#### Realistic bar textures

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 793 | In DaylightUI pick Lustre Walnut as bar texture, then Silk, Slate, Leather and Wolf Fur. | Each looks like its material in the bar's own color. Names and numbers stay easy to read. | ADR-0162 | |
| 794 | Look at small bars, such as party frames and nameplates. Pick "Lustre Walnut (Tube)". | No flicker. The grain stays and the bar looks round. | ADR-0162 | |

#### Weather

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 795 | On Lustre's Weather page press Preview snow, then rain, then sand. | Each settles in about 5 seconds, stays 20, and goes away. Names stay readable, also under the name tab. | ADR-0163 | |
| 796 | Turn the weather on with Always snow. Walk into an inn and out again. | It grows for about 75 seconds, melts indoors in about 6 and comes back. | ADR-0163 | |
| 797 | Set it to the weather outside. In rain, snow or a sandstorm type /dui weather, once in light and once in heavy weather, and once indoors. | Send me the lines. They replace my guess for the strength. | ADR-0163 | |
| 798 | Fight an easy mob with it on. Try Hidden and As always too. | Fainter and nothing falls, until the fight ends. No "action blocked" message. | ADR-0163 | |
| 799 | Try empty action slots, round buttons, a round minimap, and square and round portraits. | Nothing floats where nothing is. The snow follows each shape. | ADR-0163 | |

#### Festive

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 800 | On Lustre's Festive page preview each of the eight holidays. | Your frames wear it for 20 seconds. Tell me which to change. | ADR-0163 | |
| 801 | Pick "During each holiday" and read the line on the page. | Until 2 January it is Winter Veil. It says if that comes from the game's calendar or from Lustre's dates. | ADR-0163 | |
| 802 | Type /dui festive outdoors, and again a few seconds later. | A list with number, title and dates. Send me the lines. | ADR-0163 | |
| 803 | Turn on Always snow with Winter Veil, change targets and fight an easy mob. In a group, compare the frame rate with both off. | Snow lies behind the garland, nothing flickers, no error. Tell me the two frame rates. | ADR-0163 | |
| 804 | Turn Motion effects off in DaylightUI. Then turn weather and decorations off. | First all stands still. Then nothing is left on any frame. | ADR-0163 | |

#### The owner's 13 points, second round (2026-12-30)

Restart the game first: there are new files. Motion effects must be on in DaylightUI.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 805 | Lustre, Day and Night: look at the shape tiles, then show the arch, the low arc and the ring for a moment each. | Real curves, on the tiles too. The border you picked for your frames follows each curve, without gaps and with clean corners at the foot. No sky sticks out. | ADR-0164 | |
| 806 | Borders page, Settings for Day and Night: with the arch on, click Bezel, Neon tube, Double line, Jeweled, Glass and Brushed metal. Add a gradient. | Each style is the one you know from frames, bent to the arch. Jeweled has four gems. Through Glass you see the world. | ADR-0164 | |
| 807 | Drag Border width up and down slowly. Then turn on the shine and wait for it. | The border gets thicker and thinner without gaps. The light runs along the curve. Tell me if the game stutters while you drag. | ADR-0164 | |
| 808 | Pick the ring and turn on Round the minimap. Turn the sky off and on. Then /reload. | The border lies on both edges of the ring. Without the sky there is no border. All is the same after the reload. | ADR-0164 | |
| 809 | Lustre, Cursor: click through all looks of Around the cursor. Drag the distance and the size to the left end. | All are smaller than before, unless you had set your own numbers. They can now get much smaller than you could make them. | ADR-0165 | |
| 810 | Pick Crossing orbits and watch it for ten seconds. | Two orbs with tails and no slanted rings. The one in front is large and bright, the one behind small and dim. | ADR-0165 | |
| 811 | Pick Orbs, Runes and Turning stars, and move the mouse over snow and over something dark. | They circle in space, and runes stay readable. Tell me if the middle of the circle is not the middle of your pointer, and which way it is off. | ADR-0165 | |
| 812 | Info Bar: look for Spec, and for Stats and XP if you had it on a bar. Point at Spec. | One item is left, where one of the two stood. It shows only your spec. Its tooltip has talents, a line, Character Stats, Experience and two buttons. | ADR-0166 | |
| 813 | Stand so that a creature is behind the tooltip. Move the pointer onto the tooltip and click Talents, then again Character. | The tooltip stays open and does not change to the creature. Each button lights up and opens its window. No "action blocked". | ADR-0166 | |
| 814 | Hold Shift over the tooltip. Compare the numbers with the character window. Let go of Shift, then kill something and hand in a quest. | With Shift it tells what each stat does and which gear gives it. The numbers are the same. Without it, "Earned this session" is right. | ADR-0166 | |
| 815 | Attack an easy mob and point at Spec in the fight. | A line instead of the buttons: they open after the fight. No error. | ADR-0166 | |
| 816 | Lustre, Banners and Scenes: pick Silk ribbon, Engraved steel and Brush stroke. Press Preview three times for each, and watch the example too. | The gradient stays in color each time. Nothing turns gray. | ADR-0167 | |
| 817 | Settings for: Scenes. Look says Photoreal. Preview all six scenes, best once over snow or sand and once at night. | Moving pictures that look real: water, forge, brewing, workshop, sewing, campfire. No thin lines, and no scene ends in a straight cut or a gray band. Each gear has its stand. Tell me for each: keep, change or drop. | ADR-0167 | |
| 818 | Go fishing and catch something. | The bobber floats in the water, the water closes in to a small pool with a ragged shore as time runs out, and the catch makes a splash. | ADR-0167 | |
| 819 | Craft five of something at a forge. Then sit at a campfire until you are rested. | The forge gets brighter from the middle outward, and the count can be read. It ends with the last one. The fire flares up when you are rested. | ADR-0167 | |
| 820 | Start a preview and press Alt+Z twice. Start one more and attack an easy mob. | The scene is right again after Alt+Z. In the fight it goes at once, with no error. | ADR-0167 | |
| 821 | Set Look to DaylightUI's own and preview one, then back to Photoreal. Press Ctrl+R and compare the frame rate without a scene, while fishing and at a campfire. | DaylightUI's picture is unchanged. Tell me the three frame rates. | ADR-0167 | |
| 822 | Lustre, Festive: Always Winter Veil. Look at one garland for twenty seconds. | Single lamps go dark and come back, each at its own time. Stars flash. It is easy to see. | ADR-0168 | |
| 823 | Turn Motion effects off in DaylightUI, look at the garland, and turn it on again. | All lamps are lit and stand still. Then they twinkle again. | ADR-0168 | |
| 824 | Weather: Always snow, with Festive still on. Look at the damage and threat meters, the arch or low arc of Day and Night, and Polestar's window. | All wear snow and garland, once each. On Day and Night they follow the curve. Polestar's text can still be read. | ADR-0168 | |
| 825 | Open Mage's Table or another plugin with its own window. Cast from it, then attack an easy mob and cast in the fight. | It has snow and garland. Every spell still works. No "action blocked". | ADR-0168 | |
| 826 | Turn on Quest tracker background in DaylightUI's options for quests. Then turn single kinds off and on, on the Weather and the Festive page. | The box gets snow and garland; without it the bare list has none. Each switch changes only its kind. | ADR-0168 | |
| 827 | Lustre, Cast Bar: look at the example, then change a bar texture or border on another page and come back. | It looks like your own frames, and a Frostbolt fills again and again. It shows the change. | ADR-0169 | |
| 828 | Switch between Top and Bottom, rank, target, latency and icon. Turn on Who interrupted you. | The example follows each switch. Every second cast is interrupted, and it says by whom. | ADR-0169 | |
| 829 | Make the options window as narrow as it goes. | The example gets smaller and stays whole. Nothing overlaps. | ADR-0169 | |
| 830 | Lustre, Arrows: a tilted arrow with a gem. Follow a waypoint and turn round on the spot. | The gem sits in a metal ring sunk into the arrow. It turns and gets flatter with the arrow, and the light on the ring stays at the upper left. | ADR-0170 | |
| 831 | Try the other gem shapes and the sets Modern, Gilded and Flat. Then View: From above. | Each gem is set into the metal. From above the arrow looks as it did before. | ADR-0170 | |
| 832 | Needs Lustre Circles, so do rows 786 and 787 first. Portraits, Animated circle: pick Bulwark and watch it for ten seconds, large and small. | The shield clearly turns, and the ring of light goes the other way. | ADR-0171 | |
| 833 | The same for Glacier, Aegis, Verdict, Concord, Moonwheel and Snare for ten seconds each. | Each clearly turns and none feels hurried. Verdict's hammers and balance stay upright. | ADR-0171 | |
| 834 | Make the options window as narrow as it goes. Look at the switches named Invert gradient on Cursor, Arrows, Banners and Scenes, and Gradients. | No name lies over the words beside it. Where there is no room, the words stand below. | none | |
| 835 | /lbug test, then /lbug. Point at Errors, Blocked and Warnings, then click each twice. | Red, orange and gold edges. Brighter under the mouse; picked, a thicker edge and a light wash in the same color. The second click takes it away. | ADR-0172 | |
| 836 | Guide Tandem, with Polestar: turn on Moving sparks. Try all four marks, and finish a step. | Two lights run round the current step, as on DaylightUI's main buttons, and move on to the next step. The text can still be read. | ADR-0173 | |
| 837 | Turn Motion effects off in DaylightUI, look at the page, and turn it on again. | The lights rest, and the page says so. Then they run again. | ADR-0173 | |
| 838 | With Lightning Bug on the Info Bar, type /lbug test. Try two or three looks of the bar, then press Clear all. | The number is white on a red badge and easy to read on each. After Clear all the badge is gone. | ADR-0174 | |

#### The owner's message of 2026-12-31

Restart the game first: there are new files. Motion effects must be on in DaylightUI.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 839 | Lustre, Day and Night: turn on Show it, if it is off. Compare the arch with the sky and with the sun or moon on the minimap. Point at it. | The same one of sun and moon. By day the sun is as high as the hour says. The tooltip says until about when it lasts. | ADR-0175 | |
| 840 | Play on past a change from day to night or back. | Sun and moon change places within a minute of the game. | ADR-0175 | |
| 841 | Lustre, Arrows, Settings for All arrows, with your usual AddOns. | A switch only for each guide AddOn that is loaded, besides the two maps and DaylightUI. | ADR-0176 | |
| 842 | Give a guide's arrow its own look, then turn that AddOn off, restart, press Reset page on Arrows, turn it on and restart again. | Gone from the page without the AddOn. Afterwards it is back with your look. | ADR-0176 | |
| 843 | Scenes, Height on Above all but windows. Close all windows and fish with the minimap showing. | The water covers the minimap, the chat, the meter and the XP bar. | ADR-0177 | |
| 844 | While fishing, open the bags and the character window and click each. | Both lie in front of the water, at most a blink after they open. The minimap stays covered. | ADR-0177 | |
| 845 | Craft something with the profession window open. | The window is in front, the minimap is covered where the picture reaches it. Tell me if the minimap shows through here. | ADR-0177 | |
| 846 | Watch a whole cast of fishing, until you catch something. Do it three times. | The float falls in with a splash, rides the waves and is nibbled at. At the catch it goes under, and a trout leaps out and dives in again. Tell me if the game stutters. | ADR-0180 | |
| 847 | Recast before the scene has ended. Then fish with Motion effects off. | The float falls in again at once. Without motion it lies still and nothing leaps. | ADR-0180 | |
| 848 | Cast Bar page: click 150% under Spell icon size. Cast two different spells. | The right icon each time, standing out above and below the bar, over its border. The name begins after it. | ADR-0178 | |
| 849 | Try 200% and Between the frames on Bottom. Then put the bar above your frame. | The icon keeps clear of your frame between the frames. Above it, it may touch the frame: say whether that looks right. | ADR-0178 | |
| 850 | Set your portrait and the target's to 3D in DaylightUI. Portraits page, Settings for 3D portrait: click 50% larger. | Your head rises over the top of the ring, the chest stays inside. No second figure, nothing outside at the bottom. If not, pick Off and send a picture. | ADR-0179 | |
| 851 | Look at the whole portrait, yours and the target's, for 20 seconds. | The lower half is there too. No line or dark band across the figure, and both halves move as one. | ADR-0179, ADR-0197 | |
| 852 | Try 25% and 75%, other portrait shapes, a ring with studs and a dragon. Target people, beasts and something very large. | The head is over all of them and is not cut off flat. Note each creature that looks wrong. | ADR-0179 | |
| 936 | (Covered by row 851) Look at a 3D portrait that steps out, yours and the target's. | The lower half is there too, with no line or dark band between the halves. | ADR-0197 | |
| 937 | Portraits page, 3D portrait: click Off, then 25% larger. | At Off the normal portrait stands in the ring of the picture. At 25% the head steps out again. | ADR-0197 | |
| 938 | Cast Bar page: wait some seconds, then click several spell icon sizes. Go to another page and back, then close the window and open it again there. | The portraits in the example are there each time and stay. | ADR-0197 | |
| 853 | **Fight.** With the portrait and a large spell icon on, fight an easy hostile mob. During the fight click Off for the portrait and Normal for the icon. | No error. What cannot change in a fight changes right after it. | ADR-0178, ADR-0179 | |

#### The questions for the game

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 854 | Turn on Lustre, DaylightUI and Lightning Bug, log in out of a fight and type /lprobe. It is linked already. | A window named Lustre Probe with eight tabs, from 1 Quick to 8 Flight. Nothing opened or changed by itself before you typed it, and Lightning Bug lists no error of LustreProbe. | ADR-0192 | |
| 855 | Press "Run all quick checks". | After about two seconds the tab says "1 Quick 10/10", and each line says done. | ADR-0192 | ok |
| 856 | Open "2 Look". Go through its six lines and press the answer that fits. Ride your mount for the mount line. | Each line says done. The round end on your unit frame goes away again when you stop that probe. | ADR-0192 | |
| 857 | Open "3 Fight". Do the lines with easy hostile mobs: a weapon hit, an instant spell, a spell that flies, and a spell over time. | Our count goes up beside the game's numbers. After "Stop all and put everything back" the game's damage numbers are as they were before. | ADR-0192 | |
| 858 | In "3 Fight", press Prepare at "Does a setting written at logout last?". Log out to the character list and come back with the same character. | The line says that the write at logout was kept or was lost. Your damage numbers are as before in both cases. | ADR-0192 | |
| 859 | Open "4 Change" and do its seven lines: sound, macro, food, gloves and mount, a buff you cast, the AddOn list, and settings. | Each line has an answer. Afterwards no macro and no gear set is named LProbeTest, and your gloves are on. | ADR-0192 | |
| 860 | Open "5 Reload". Press the first button and wait three seconds. Then show the secure button and click it at the top of the screen. | For each, either the interface reloads and the window opens with "The interface was reloaded.", or the line says that no reload came. | ADR-0192 | |
| 861 | Press "Stop all and put everything back", then "Copy the report". Press Ctrl+C (Cmd+C on a Mac), look through the text for names, and paste all of it into the chat with Claude. | The text says "Changes not put back yet: 0" and has no name of a character, realm or guild. Only lines you skipped stand under "Not done". | ADR-0192 | |

#### Presets

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 862 | Open Lustre, Presets. Click Save my look first: that is your way home, because Undo goes back one look only. Then click every tile under Looks. | The example above changes with each click. Your real interface does not change. No text is cut or lies on other text. | ADR-0187 | |
| 863 | Click Molten Forge, then Use this look. | For a moment: Changing your look... Then: Using Molten Forge. Borders, cast bar, portrait, cursor, arrows and accent change. Nothing has moved. Health and power bars keep their colors while Lustre's looks color health and power is off. Say if the game hitches. | ADR-0187 | |
| 864 | Type /reload, open the page again and click Undo. | Everything is as before, also gradients you had picked yourself. The line says: Your look is back. | ADR-0187 | |
| 865 | Use Frozen Crown. Pick another look around the cursor on the Cursor page. Go back to Presets and click Undo. Then put your own look around the cursor back. | All goes back but the cursor. The line says that Cursor stays. | ADR-0187 | |
| 866 | Turn off Borders and Portraits under What a look changes, then use Golden Oath. Click Undo and turn both on again. | Borders and portrait stay as they were. The rest changes. | ADR-0187 | |
| 867 | Attack an easy hostile mob with the page open. After the fight, click Use this look and attack another one at once. Click Undo after it. | In the first fight Use this look and Undo are gray, and a line says you can change your look after the fight. After the second fight the whole look is there. No error. | ADR-0187 | |
| 868 | Click the tile of the look you saved and give it a name with an umlaut. Log in with a character of another class and use it. | The look is under My looks with its name. If it has a class circle, the character gets one of its own class. | ADR-0187 | |
| 869 | Click Save my look once more, click the tile of this new look, then Show the text, and copy it. Double-click Delete fast and wait 3 seconds. Then click Delete, wait a second and click again. Paste the text under Bring in a look and add it. Then paste it again with the last letters missing. | The fast double click deletes nothing: the words turn amber, Click again to delete, and go back. The two slow clicks delete. Then: Added, and the tile is back. At the end: This is not a look from Lustre, or a part of it is missing. No error. | ADR-0187, ADR-0196 | |

#### Tooltips

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 870 | Quit and start the game. Open Lustre, Tooltips. Change nothing yet and point at a player. | Everything on the page is off. The example is DaylightUI's card without a picture, and the real tooltip looks as before. | ADR-0188 | |
| 871 | Turn on 'Lustre's look on tooltips'. Click all nine classes under 'Class in the example'. Then try the three colors and Strength 10 and 30. | Each class has its own drawing at the right of the card (the circles stand in for now). Color and strength change at once, and all text stays easy to read. | ADR-0188 | |
| 872 | Point at yourself and at another player. Then move at once to an item in your bag and to a mailbox. | Players have the drawing of their class behind the text, with soft edges. Nothing of it is left on the item or the mailbox. | ADR-0188 | |
| 873 | Point at an elite, then at a normal creature, and at a rare or a boss if you find one. | A gold dragon on the elite, nothing on the normal creature, silver on a rare, red on a boss. | ADR-0188 | |
| 874 | Turn on 'Large icon on items and spells'. Point at an item, hold Shift to compare it, then point at a spell. | The example changes to an item. Each real card has its own icon, large and faint, at the right. Names and numbers are easy to read. | ADR-0188 | |
| 875 | Fight an easy hostile mob. During the fight point at the mob, at yourself and at a spell. | No error in Lightning Bug. Your own card has its drawing as outside a fight. | ADR-0188 | |
| 876 | Set DaylightUI's tooltip style to Simple and open Lustre's Tooltips page. Press 'Use Rich', then point at a player. | The page says that the look needs the style Rich. After the click the line is gone and the drawing is back. | ADR-0188 | |
| 877 | On the Borders page give the frames a thick border and point at a player. Then press Undo there, go back to Tooltips and turn Lustre's look off. | The drawing ends inside the border and the cut corner is clean. After turning it off, the next tooltip is DaylightUI's own. | ADR-0188 | |

#### Combat Text

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 878 | Open Lustre, Combat Text, and change nothing. Watch the example for ten seconds. | DaylightUI's sample lines with an icon at each hit, dodge and heal, and an animation on critical ones. Lines for buffs and lit-up spells have no icon. No green squares or question marks. The line beside it says that icons and animations on you are switched off. | ADR-0189 | |
| 879 | Close the page and let an easy hostile mob hit you. | DaylightUI's combat text as always, without our icons: the part is still off. | ADR-0189 | |
| 880 | Open the page and click each tile under "Critical hits and heals". Watch the example for a few seconds after each click. | Each tile has its own picture. The next critical line plays that animation behind the number, and the number stays readable. None plays nothing of ours. | ADR-0189 | |
| 881 | Pick By school, click "Turn them on", close the page and type /dui test. | Icons beside the lines on your screen, on the free side of the text and not on top of it or of the slanted mark. | ADR-0189 | |
| 882 | Fight easy hostile mobs, with at least one that casts. Do it once on snow or bright sand. | A sword for weapon hits, the school's icon for spells, a shield when you dodge, parry or block. A critical hit on you plays one animation, once. It can be seen on bright ground too. | ADR-0189 | |
| 883 | Heal yourself during a fight, until one heal is critical. | A heal icon on each heal, and a green burst on the critical one. | ADR-0189 | |
| 884 | Set Icon size to 2, then switch Icons off, then click Undo the last change. | Larger icons, then none while the animations still play, then the icons again. | ADR-0189 | |
| 885 | Use Reset page, close the page, fight one more easy mob, then open Lightning Bug. | Everything is off again, no icon is left on any line, and there is no report from Lustre. | ADR-0189 | |

#### Lightning Bug's new window

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 886 | Type /lbug test, then /lbug. | The window opens on Bugs. The test error stands under a heading for Lightning Bug. Six tabs: Bugs, Blocks, Globals, CVars, Performance, Settings, and a button About. | ADR-0191, ADR-0202 | |
| 887 | Drag the bottom right corner as small as it goes, then very large. Type /reload, then /lbug. Then right-click the corner. | Nothing overlaps or leaves the window. Size and place are kept after the reload. The right-click brings back the first size and place. | ADR-0191 | |
| 888 | With two or more errors in the list, type part of one in the search box. Empty it and press Up, Down and Tab. Type again, then press Escape twice. | The list follows your words and a line says how many are hidden. The keys pick errors and tabs, and your character does not move. The first Escape empties the box, the second closes the window. | ADR-0191 | |
| 889 | Pin one error. Ignore another with 'This problem' and cause the ignored one again. Then double-click Clear all fast, wait four seconds, click it once, and a moment later again. | The ignored error makes no sound and no bug shows for it. The fast double click only says Click again in amber, and a line says that 1 pinned one stays. The two slow clicks empty the list. The pinned error is still there and chat names it. | ADR-0191, ADR-0196 | |
| 890 | Open the tabs Stack, Locals, Context and Report. On Locals click 'Keep locals from now on', then type /lbug test again. | Each tab shows text. Locals appear for the new error. Context names your zone and says you are not in a fight. | ADR-0191 | |
| 891 | On Report, write what you were doing. Click Copy. In Copy the report press the copy keys and paste into a text file. Then press Escape twice. | The whole report arrives with your words in it. Your character and realm names are replaced with `<me>`. The hint changes after copying. The first Escape closes the dialog, the second the window. | ADR-0191, ADR-0200 | |
| 892 | Fight an easy hostile mob. During the fight type /run ActionButton1:Hide(), open the window, resize it, change pages and close it with the X. | Everything works in the fight. Blocks has one row with 'yes' under 'In a fight', and no row blames Lightning Bug for the window. | ADR-0191 | |
| 893 | Open Settings. Click the words of each switch's row and compare with /lbug status. Then change DaylightUI's theme and text size with each of the six pages and the copy dialog open, in the smallest and the largest window. | The whole row takes the click, once. Switches and commands agree. Every page follows the theme, can be read, and nothing overlaps. | ADR-0191, ADR-0201, ADR-0202 | |

#### Items of other AddOns

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 894 | You linked the example with the start commands. Open the Info Bar page and press Add an item. | "Quests done, from Lustre Info Bar Example" stands after our own items. It is on no bar yet. The card "AddOns that add more" says "Lustre Info Bar Example: 1 item". | ADR-0190 | |
| 895 | Add it to a bar and point at it. Then turn in a quest. | It looks like the other items. The tooltip has a progress bar, says "From Lustre Info Bar Example." and ends with the line about clicking. The number goes up right after the quest. | ADR-0190 | |
| 896 | Pick the item under Settings for. Change each of its settings, then put it on an upright bar. | The item follows each change at once. The slider "Your goal" is gray while "Progress bar" is off. Nothing overlaps on the page. | ADR-0190 | |
| 897 | Click the item, choose "Start again at 0", then drag the item to another bar. | The menu opens at the item and the number goes back to 0. Dragging works as for our items. | ADR-0190 | |
| 898 | Fight an easy hostile mob. Point at the item and click it during the fight. | The tooltip and the menu work. There is no error and no message about a blocked action. | ADR-0190 | |
| 899 | Turn on "Break this item" in its settings. Then type /lbug. | The item leaves the bar and one line in chat says that it stopped because of an error in Lustre Info Bar Example. Lightning Bug names the example, not Lustre, and shows Example.lua with a line number. The other items go on. | ADR-0190 | |
| 900 | Turn "Break this item" off and type /reload. Then turn "Items of other AddOns" off and on again. | After the reload the item is back in its place with its settings. With the switch off it leaves the bar and ours stay. With the switch on it comes back to the same place. | ADR-0190 | |
| 901 | Type: /run LustreAPI.Check("LustreInfoBarExample"). Then type: /run print(pcall(EventUtil.ContinueOnAddOnLoaded, "NoSuchAddOn", print)) | The first says that it asked for Info Bar 1.0 and that Quests done is shown. The second prints true, without an error. | ADR-0190 | |
| 1048 | Turn Lustre Info Bar Example off in the game's AddOn list and reload. Open the Info Bar page. | Quests done is gone from the bar and from Add an item. Our own items stay where they were, and there is no error. | ADR-0190 | |

#### Sundry

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 902 | Log in with Sundry and DaylightUI on. Open DaylightUI's options and look under Sundry. | An Overview page with the ninja, and the pages Bags, Moments and Other players. All switches are off. The AddOn list shows a small pouch in orange, purple and blue. | ADR-0194 | |
| 903 | Turn on Picture at each level, then gain a level. | About a second and a half later the game takes one screenshot. The file is in the Screenshots folder with DaylightUI's level-up animation on it. | ADR-0194 | |
| 904 | Hit an easy hostile mob. In the fight, turn the switch off and on again, then end the fight. | No error. If you turn it on for the first time in the fight, the card says that it starts when the fight ends, and that line goes away after the fight. | ADR-0194 | |
| 905 | Turn the switch off, type /reload and open Lightning Bug. | Nothing from Sundry in the list. | ADR-0194 | |
| 906 | Carry two kinds of plain food. In Sundry, Bags, turn on Macros that keep up and press 'Make the food macro'. Then press 'Pick up the food macro' and drop it on your action bar. | The chat says that the macro was made. The button on the bar shows the picture of the better food, and the card says for example 'Food: Roasted Quail (12)'. A click eats it. | ADR-0194 | |
| 907 | Put the better food in the bank, or eat all of it. | About half a second later the macro and the card show the other food. | ADR-0194 | |
| 908 | Make the healing potion macro with two kinds of potions in your bags. In a fight with an easy hostile mob, use the last potion of the better kind. Press the macro again when potions are ready. | The second kind is used. After the fight the macro shows the second kind. | ADR-0194 | |
| 909 | Make the bandage macro and the drink macro. Target a friendly player and use the bandage. | The bandage goes on yourself, not on your target. | ADR-0194 | |
| 910 | Carry food that gives a buff as well as plain food. | The food macro takes the plain food. | ADR-0194 | |
| 911 | Open the macro window, add a line to Sundry Food and close the window. Then pick up other food. | The macro keeps your line. The card says 'You changed this macro, so it stays as it is.' | ADR-0194 | |
| 918 | Type /dui sundry and open the page Other players. | Three cards: Invite by whisper, Trade log and Thanks for a buff. All switches are off. | ADR-0194, ADR-0206 | |
| 919 | **Second player.** Turn on Invite by whisper. Ask a friend to whisper you: inv | The friend gets an invitation to your group, and there is no error. | ADR-0194 | |
| 920 | **Second player.** Ask the same friend to leave the group, wait ten seconds, and whisper: invite me please | Nothing happens. | ADR-0194 | |
| 921 | **Second player.** Ask a guild member who is not your friend to whisper: INV | They are invited. | ADR-0194 | |
| 922 | **Second player.** Ask someone who is neither a friend nor in your guild to whisper inv. Then set 'Who is invited' to Everyone and ask again. | Nothing the first time. An invitation the second time. | ADR-0194 | |
| 923 | Write another word in the box and press Enter. Click the round arrow beside it, then press Ctrl+Z. Then empty the box and press Enter. | After Enter the word stays and the arrow shows. The arrow brings back inv invite, Ctrl+Z your word. With an empty box the card says that nobody is invited. | ADR-0194, ADR-0196 | |
| 924 | **Second player.** Turn on Trade log and its chat line. Trade one item and some gold with a friend. | One line in the chat, and a new line at the top of the list with the time, the name and what each side gave. Pointing at it shows the item, and Nothing for an empty side. | ADR-0194 | |
| 925 | **Second player.** Open a trade, put in some gold, and cancel it. | No new line in the list. | ADR-0194 | |
| 926 | Type /reload and look at the list. Press Reset page. Then double-click Clear the list fast and wait four seconds. Then click it, wait a moment, and click again. | The trades are still there after the reload and after the reset. The fast double click only turns the words amber, Click again to clear, and they go back after 3 seconds. Two slow clicks empty the list. | ADR-0194, ADR-0196 | |
| 927 | Turn all switches on the page off, type /reload, and open Lightning Bug. | Nothing from Sundry in the list. | ADR-0194, ADR-0206 | |

#### The cast bar by school

| # | Do | You should see | Source | Result |
| --- | --- | --- | --- | --- |
| 928 | Open Lustre, Cast Bar. In the card Look by school turn on the switch, then click each school. | The example casts a spell of that school at each click, in its colors and with its decoration. Mage schools come first. Fire: thin flames. Frost: crystals at the corners, icicles and rime. Arcane: runes that circle the bar. Shadow: one wisp of smoke. Holy: a thread of light. Nature: a vine, and a thin arc of lightning at the second click. Physical: a glint and sparks. | ADR-0182, ADR-0195 | |
| 929 | **Fight.** Fight an easy hostile mob with a Fire, a Frost and an Arcane spell, a lower rank of one, and a channel: Arcane Missiles or Blizzard. | The bar has the school's look, also at the lower rank. The decoration leaves with the bar. In a channel it runs back. A spell without a cast time shows no bar. | ADR-0182, ADR-0195 | |
| 930 | Start a cast and press other spell keys during it. Start another and walk. | A key press does not start the decoration again. When you walk, the bar takes DaylightUI's color for an interrupt and the decoration goes at once. | ADR-0182 | |
| 931 | Use the hearthstone and then move. Craft several things in one go. | Both bars look as they did before, with no school. | ADR-0182 | |
| 932 | Set the spell icon to 200%. Cast with the bar at the top, at the bottom, under your frame, above it and on its own. | The decoration starts where the filling starts and never covers the icon. Under your frame a part of it may be cut off: tell me how that looks. | ADR-0182, ADR-0195 | |
| 933 | Pick a gradient for one school, turn its decoration off and change the strength. Press Undo after each. Then change two things and use one round arrow, then Reset page. | Each change shows in the example at once. Undo takes back the last click, the arrow only its own setting. After the reset the bar is DaylightUI's again. | ADR-0182, ADR-0195, ADR-0196 | |
| 934 | Turn Motion effects off in DaylightUI, open the page and cast. Turn them on again. | The decoration stands still and looks whole. The page says: Motion effects are off in DaylightUI, so the decorations stand still. | ADR-0182, ADR-0195 | |
| 935 | On a warlock, if you have one: pick Fire, turn on "Fel fire" and cast Immolate. | Bar and flames are green. Other classes do not have the switch. | ADR-0182 | |
| 939 | Cast Bar page, bar between the frames, spell icon off: click Circle under Spell icon shape. Then click Undo. | A clean round icon in the example, and the icon's switch is on. One Undo takes both back. | ADR-0186 | |
| 940 | Pick Circle at Normal and cast. Then turn on Border around the spell icon and cast at Normal, 150% and 200%, with Square and with Circle. | Round means round, with a smooth edge. The border is two thin lines in the same shape, even all around, with no square corners behind the circle. | ADR-0186 | |
| 941 | At 150%, turn the border off. Then go back to Square, Normal, no border, and cast again. | First an icon without lines. At the end DaylightUI's plain square icon, with nothing of ours left. | ADR-0186 | |
| 942 | Try Circle with the bar above your frame, on its own, and under your frame. | Round in the first two; the name and time stay where they were. Under your frame the icon settings are gray and say why. | ADR-0186 | |
| 943 | Look by school on, Circle with a border: cast spells of two schools. In a fight with an easy mob, change the shape, end the fight and cast again. | The decoration starts beside the icon and never covers it. The new shape comes after the fight, without an error. | ADR-0186 | |

#### The test guide of 2027-01-01

Rows 944 to 1049, 106 rows, in the order of [next-test.md](../next-test.md). That page also has the older rows from 839 on, grouped by page with these. Rows 1045 to 1049 came last and stand where they belong, not at the end. Link Sundry and the example first, and start the game again. The bold words say what a row needs: a second player, a flight, a guide AddOn, a group or a fight with an easy hostile mob.

##### The start and the welcome window

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 944 | Log in, stand still outside a fight and touch nothing for half a minute. Then click Next, and Done at the end, until the window is closed. | No error and no glowing bug. After some seconds a window opens with a chapter for Sundry. The other three have been on your computer before, so they do not open by themselves. It may also ask about your guides or about fishing. No card has an empty box where a picture is missing. | ADR-0198 | |
| 1045 | Change nothing yet. Look at your frames, bars, borders, portraits, arrows, Info Bar and cast bar. Open your guide and /lbug. | Everything looks as in the old version, with the colors, places and guide you had picked. Lightning Bug keeps its settings. Only buffs may look new: they wear the border of your small icons, if you had picked one. | ADR-0196, ADR-0204 | |
| 945 | Type /dui lustre tour. Press Next to the end. Use one switch on a page you come by. | The card goes from page to page beside DaylightUI's options. The switch changes the real setting. | ADR-0221 | |
| 946 | Walk with the keys while the window is open, then press Escape. Type /reload and wait half a minute. | You can walk. Escape closes the window and the game menu stays shut. Chat names what you have not seen yet, if anything. After the reload the window does not come back. | ADR-0198 | |
| 947 | Type /dui tandem welcome, /dui sundry welcome and /lbug welcome. Then the same four with news in place of welcome. | Each opens its own part. For news, chat says: There is no news yet. | ADR-0198, ADR-0196 | |
| 948 | **Fight.** Open /dui lustre welcome, put the mouse on a button and let an easy hostile mob attack you. In a second fight, drag the window by its head as the fight starts. | The window goes as the fight starts, with no message about a blocked action, and comes back after it. It does not stick to the mouse. After the second fight it stays closed and chat says so. | ADR-0198 | |
| 949 | In DaylightFishing's own settings turn on Hide Daylight UI's Fishing Water. In Lustre, Banners and Scenes, pick Scenes under Settings for and change a setting of the scene, its height for example. Close the options and wait ten seconds. | The window asks who does the fishing scene. Pick Lustre, press Change 1 and fish: Lustre's scene shows. Then type /dui lustre overlaps, pick Daylight Fishing and press Change 1 again: the water is hidden as before. | ADR-0198, ADR-0205 | |
| 950 | **Guide AddOn.** With two guide AddOns on, log in on a character that has not picked one. Or open /dui tandem welcome there. | The question Which guide do you use? fits its box. Not now and the X leave both guides alone. One click on a guide gives it the look and the tabs. | ADR-0198 | |
| 951 | **Only if you have it.** With another plugin on that dresses your guide, open /dui tandem overlaps, pick Guide Tandem and click Change 1 and reload, once. | The game reloads in that one click and the other plugin is off for this character. If chat says Type /reload to finish. instead, tell me. | ADR-0205 | |
| 952 | **Only if you have it.** Turn BugGrabber on, log in and type /lbug welcome, then /lbug overlaps. Pick Lightning Bug and click the button. | The first page says that Lightning Bug catches no errors yet, and why. BugSack is named only if it is there. One click turns them off and reloads. | ADR-0205 | |
| 953 | **Only if you have it.** With Daylight Aurora on, turn on a level-up or zone banner of Lustre, or the tooltip pictures. Open /dui lustre overlaps. | A row for each thing that both AddOns do. Note each one that is missing. | ADR-0205 | |
| 954 | **Group.** In a battleground, outside a fight, open /dui lustre welcome, walk and press Escape. Then click the X. | You can walk, and nothing is blocked. Here Escape goes to the game and only the X closes the window. | ADR-0198 | |

##### All settings pages

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 955 | Type /dui lustre, /dui tandem and /dui sundry. Look at the list of plugins at the side, then click through Lustre's pages. | Lustre's Overview, Guide Tandem's Guide page and Sundry's Overview open. The diamonds are violet, teal and amber. The first sentence under each title can be read in full, and the rest shows under the mouse. | ADR-0196 | |
| 956 | Lustre, Weather: change Amount, then also In combat. Click the round arrow beside each. | At the top: 1 setting on this page is changed, then 2 settings on this page are changed. Each arrow puts back only its own setting. Then the line goes away. | ADR-0196 | |
| 957 | Borders page: click one tile under Style, then another. Press Ctrl+Z once and look at Undo the last change. Click two tiles again, press our Undo, then Ctrl+Z. | Ctrl+Z takes back one whole click, and our Undo is gray after it. The second time first one click goes back, then the one before. Nothing jumps forward. | ADR-0196 | |
| 958 | Move the mouse over tiles and rows. Click the words of a switch's row, not the switch. Open the list Settings for and click it again. Then once with DaylightUI's sounds off. | Tiles and rows light up softly. The switch flips once, with one soft click. The list opens and closes. With sounds off there is no click. | ADR-0196 | |
| 959 | Type debuff, questie, then whisper in the search of the options and click a result of ours each time. | Each finds a row of Lustre, of Guide Tandem and of Sundry, and the page opens at that row. | ADR-0196 | |
| 960 | Make the options window as narrow as it goes. Look at Borders, Arrows, Cast Bar and Flights. | No words lie on each other or leave the window. | ADR-0196 | |

##### Lustre: Color, Borders, Portraits

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 961 | Color page: pick a V2 gradient for two places, press Reset page, then Ctrl+Z once. Then pick a place that takes no gradient. | Reset puts both places back, and one Ctrl+Z brings both gradients again. For the other place the tiles are faint and a bright line says why. | ADR-0196 | |
| 962 | Borders page: pick Bezel, then one plain color, and look at Invert gradient. Then pick a gradient. Click the round arrow beside Color. Look for the same arrow at the color of Trail (Cursor), of Rune circle (Banners and Scenes) and at Body color (Arrows). | With one color: One color has nothing to invert. With a gradient the words are gone. The arrow puts the color back. Each of the other pages has one such arrow when a color is picked. | ADR-0196 | |
| 963 | Set DaylightUI's Border glow to something you will know again. On Borders pick Neon tube, click two more colors, then press Ctrl+Z until all is back. At the end set Border glow to what you had. | The light follows each color at once, without a flicker. Each press takes back one click. At the end Border glow is as you set it. | ADR-0196 | |
| 964 | Borders page, All borders on Bezel. Then Settings for on Buffs and debuffs: click each style, also at 1, 2 and 4 under Border thickness on DaylightUI's page Buffs, and once with round corners. Then put the thickness and the corners back. | First the buffs follow with a thin bezel. Then only buffs and debuffs change. Time and count can be read, and the two lines of a border meet without a seam. Say which styles are not clear at 2 pixels. | ADR-0204 | |
| 965 | Set Border thickness to 0 on DaylightUI's page Buffs and go back to Borders. At the end set the thickness you had. | A line says that the thickness is 0, with the button Make it 2 pixels. One click brings the border back, and Undo takes it away again. | ADR-0204 | |
| 966 | Target yourself or a friendly player with buffs. Look at the party frames too, if you are in a group. | The same style on each buff, clean corners, and no gap between border and icon. | ADR-0204 | |
| 967 | Let an easy hostile mob give you a debuff that can be dispelled. After the fight look at it on your debuff bar. Then, with two debuffs on a target, set Debuff spacing on DaylightUI's target frame to 0 and back to 6. | The dispel color is still there, with your border as a thin line around it. At 0 our border is gone and nothing overlaps. At 6 it is back. | ADR-0204 | |
| 968 | **Fight.** Get a new buff in a fight with an easy hostile mob and change the style for buffs during it. Press Ctrl+Z or pick another style before it ends. | No error. A buff from the fight may have DaylightUI's border at first. A moment after the fight all have the style you picked last. | ADR-0204 | |
| 969 | For Buffs and debuffs pick Daylight Default, then Same as small icons, then Neon tube, then Reset page. | First DaylightUI's own look with nothing of ours left, then your small icons' style, then neon. After the reset the choice is Same as small icons again. | ADR-0204 | |

##### Lustre: Cast Bar

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 970 | Close the options and cast a fire spell with a long cast, such as Fireball or Pyroblast. Look closely at the edges. | Flames in front of the bar and behind it, so that the bar stands in the fire. The spell's name and the time can be read all the time. | ADR-0195 | |
| 971 | In DaylightUI, Unit Frames, Cast Bars, set Your cast bar position to Above the frame. Set its left end and its right end to Leans /. Cast fire and frost. Then turn on Your cast bar fills right to left and cast again. Put all of it back. | The decoration follows the slant and sticks out of no corner. With the other direction it starts at the right. | ADR-0195, ADR-0193 | |
| 972 | Cast the same three spells on snow or bright sand, then in a cave or at night. | You can tell the schools apart on both grounds. Nothing glares in the dark, and frost does not vanish on snow. | ADR-0195 | |
| 973 | On the page click Physical, then Nature twice for lightning. Then try Strength of all decorations at 40% and 100%. | Say whether these two are too quiet beside fire and frost, and which strength you would pick. | ADR-0195 | |
| 974 | Turn on the game's frame rate display. Cast five long spells with Look by school on, then five with it off. | Write down both numbers. They should be about the same. | ADR-0195 | |

##### Lustre: Arrows

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 975 | **Guide AddOn.** Arrows page, Settings for your guide's arrow: turn the arrow on, then Its own look, then click Ring, Pill and Arrow under Layout. | The example changes at once. Ring is a dark dial with a mark for north and words below. Pill is a low box with a small arrow, and the row View goes away. If Pill is missing, a line says why. | ADR-0203 | |
| 976 | **Guide AddOn.** Pick Ring, follow a target with Polestar and turn on the spot. | The arrow points at the target and the small mark stays toward north. Distance, time and name stand below. Polestar's own words do not show behind them. | ADR-0203 | |
| 977 | **Guide AddOn.** Pick Pill, walk to the target and arrive. | Distance and time count down, and the box does not twitch with each digit. At the end ours goes away and Polestar's own arrival sign comes. | ADR-0203 | |
| 978 | **Guide AddOn.** While it follows a target, switch the arrow off on the page, then on again. Do the same once with a target on another floor, if you find one. | Off: the guide's own arrow and words are as before, also its sign for up and down. On: ours again. | ADR-0203 | |
| 979 | With Ring, and then Pill, change the style on the Borders page to Neon tube and to Brushed metal. | Dial and box wear the new border, and the round one has no gaps. | ADR-0203 | |
| 980 | Use DaylightUI's own quest arrow with Ring, near an ore or herb if it points to one. Then pick Arrow. | With Ring: the distance and the name once, without flicker. With Arrow: DaylightUI's own words are back. | ADR-0203 | |
| 981 | **Guide AddOn.** Try Ring and Pill with each other guide you use. In Guidelime first turn on its distance and time. | The same words as the guide had, once each. In Azeroth Pilot Reloaded the skip button can still be clicked. | ADR-0203 | |
| 982 | **Guide AddOn.** With an arrow showing, fight an easy hostile mob, then go through a loading screen, best into a dungeon. | The arrow goes on turning. In a dungeon the mark for north may be gone. No error. | ADR-0203 | |

##### Lustre: Info Bar

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 983 | Set a bar to fade and leave the page open for a while. Use the small buttons in Bars and items. Then close the window. | The bar stays visible while its page is open and fades after you close it. The buttons look like DaylightUI's own and have tooltips. | ADR-0196 | |
| 984 | Change the look, move an item and turn on a second bar. Press Reset page, then Ctrl+Z once. | The reset turns the bar off. One Ctrl+Z brings back the look, the items and both bars. Tell me if something is missing. | ADR-0196 | |
| 985 | Put Activity on a bar. Turn on A card to say grats, change Text for grats and press Enter. Type half a sentence there and click the round arrow. Then turn the card off. | The arrow brings the first text back, and it stays. With the card off the row is faint and takes no clicks. | ADR-0196 | |
| 986 | Turn the card on, type /dui unlock, then lock. Type /dui test and untick and tick Activity card. | An example card about Anna says: An example. It sends nothing. It goes when you lock, end the test or untick it. | ADR-0196 | |
| 987 | Click the Activity item, drag its window by the head, right-click the head, press Escape. Then click the item several times fast. | The window fades in and moves. The right-click puts it back, and the tooltip says so. It never stays half visible. | ADR-0196 | |
| 988 | **Fight.** During a fight with an easy hostile mob point at Bags, Durability, Location and Professions on your bar. | The lines about clicking end with (after combat). After the fight the ending is gone and the clicks work. | ADR-0196 | |

##### Lustre: Day and Night, Cursor, Weather, Festive, Banners and Scenes

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 989 | Day and Night: turn on Show it and set Visible to Fade until mouseover. Keep the page open for ten seconds, then close it. Then set Visible to Always. | With the page open it shows in full, and after closing it fades. With Always the rows Faded opacity, Show on mouseover and Delay stay, but faint. | ADR-0196 | |
| 990 | Click another Shape and another Landscape, use one round arrow, then Reset page, then Ctrl+Z once. Type /dui unlock, click its handle and the settings button. | The arrow puts back its tiles. Reset turns it off, and Ctrl+Z brings your shape back, switched on. The button opens the page at Show it. | ADR-0196 | |
| 991 | Cursor: turn on Trail and press Ctrl+Z once. Look at the numbers of the sliders and point at the three switches. | Trail is off again. The numbers have px, x, s or %. Each switch says what it does. | ADR-0196 | |
| 992 | Weather: press Preview sand, then pick the weather that was already picked. Festive: press Preview for one holiday, then pick another under Decorations. | Each time the example leaves the preview and shows what you picked. | ADR-0196 | |
| 993 | Banners and Scenes: pick a style, then click the round arrow beside the heading over the tiles. | DaylightUI's own has the mark again. | ADR-0196 | |

##### Lustre: Flights

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 994 | Flights page: in the list Flight window pick Standard, Large and Small. Change Size, Color and the list Who carries you, and turn each switch off and on. Leave it on Standard. | The example flies and lands in about 20 seconds and follows each change. Hippogryph and Bat have no picture of their own yet. Nothing overlaps. | ADR-0199 | |
| 995 | In the list Welcome on landing pick Postcard, then Rune circle. Press Preview at A landing on the screen for each. Once more with /dui landing. Leave it on Postcard. | The card plays on your screen with the place's name, in a size you like, and leaves nothing behind. In a fight chat says that it can be previewed after the fight. | ADR-0199 | |
| 996 | Flight window on Standard: type /dui test, then /dui unlock. Move the window, scale it with the wheel and put it at the foot of the screen. | The window shows a sample and stays where you put it. The card opens in a way that does not leave the screen. | ADR-0199 | |
| 997 | **Flight.** Fly a short way without a stop. Look at the start, the middle and the end, and land at the destination. | The strip moves without jerks, the gryphon follows the line, and the time fits. The card opens out of the window without a jump. Only one thing greets you. | ADR-0199 | |
| 998 | **Flight.** Fly over two or more points and three zones. Point at a stop, click there and turn the camera. | At each dot its picture is in the middle and Now passing over has its name. Note how many seconds it is off. No large zone banner comes. The stop shows its name, and the camera still turns. | ADR-0199 | |
| 999 | **Flight.** On a long flight type /reload in the air. Later log out and in again in the air. | The window comes back with the same picture both times, and there is no error. | ADR-0199 | |
| 1000 | **Flight.** Press Land early in the window, once where the zone is new to you and once in a zone that the small line has already named. | You land at the next point. No postcard, and one zone banner. If a message about a blocked action comes, press Ignore and tell me. | ADR-0199 | |
| 1001 | **Flight.** After a landing walk into the next part of the place. Fly there again on the same day. | The name does not come twice. The second landing shows the short card. | ADR-0199 | |
| 1002 | **Flight.** Fly over snow, over sand and at night. | All words can be read, and the window does not glare at night. | ADR-0199 | |
| 1003 | **Flight.** Press Alt+Z in the air and again, and once just before the landing. Then the same with DaylightUI's Fade everything on a flight path on. | With Alt+Z all goes and comes back whole. Tell me what stays with the fade on, and whether you like it. | ADR-0199 | |
| 1004 | **Flight.** With Polestar's flight timer on, open the page. Press Switch Polestar's off, and after the flight Turn it on again. | A line says that both are at the top of the screen. After the first click only ours shows. After the second Polestar's is back. | ADR-0199 | |
| 1005 | **Flight.** In the air set Flight window to DaylightUI's own. Turn it back on at the next flight. | DaylightUI's timer is there at once, and its stops and its button work. | ADR-0199 | |
| 1006 | **Flight.** **Only if you have it.** With a druid, take the druids' flight from Nighthaven. | The window works as on any flight. Say what carries you. | ADR-0199 | |
| 1046 | **Fight.** With Welcome on landing on Postcard, stand beside an easy hostile mob. Type /dui landing and attack at once. | The card leaves as the fight starts. Nothing covers the fight and no message about a blocked action comes. | ADR-0199 | |
| 1047 | On the ground set Flight window and Welcome on landing to DaylightUI's own. Type /dui landing, then /dui test. | Both are DaylightUI's again: its plain welcome and its plain timer. Nothing of ours is left on the screen. | ADR-0199 | |

##### Lustre: Presets

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1007 | Cast Bar page: turn on Look by school, give Fire a color, and set the spell icon to 150% and Circle. Save that as your look. Use Molten Forge, click Undo, use Molten Forge again, then your look. At the end use the look from step 862. | Molten Forge puts the cast bar back to normal. Undo, and later your look, bring yours back. At the end all is as before this part. | ADR-0187, ADR-0196 | |

##### Lustre: Tooltips

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1008 | Look at the Tooltips page while the look is still off from step 877. | The settings below are faint, and a bright line says that the look is off. The two rows that pick what the example shows still work. | ADR-0196 | |

##### Guide Tandem

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1009 | **Guide AddOn.** Type /dui tandem. Change one setting and click its round arrow. Turn off the switch on the title line of the card Tabs, then turn it on. | 1 setting on this page is changed, and gone after the arrow. The card closes to its title and the quest tracker goes to its own place. Then both come back. | ADR-0196 | |
| 1010 | **Guide AddOn.** **Fight.** In a fight with an easy hostile mob point at a tab on the guide's window, then turn that switch off. | The tab says: Locked during a fight. The page says: You are in a fight. The tabs change when it ends. After the fight they go, and the line goes too. | ADR-0196 | |

##### Sundry

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1011 | Other players: turn on Thanks for a buff and press Show an example. Then once more with DaylightUI's Motion effects off. | The small card slides in with a round portrait, a ring and a sparkle. No words lie on each other, and long ones end in three dots. Nothing is sent, and it goes after about 8 seconds. Without motion it comes without sliding or sparkle. | ADR-0206 | |
| 1012 | Type /dui unlock, drag the card and make it bigger with the mouse wheel, then lock and show the example again. The wheel is DaylightUI's own and comes on top of Size of the card. | The card comes at the new place and in the new size. With Thanks for a buff off there is no handle. | ADR-0206 | |
| 1013 | **Fight.** Press Show an example while you fight an easy hostile mob. | No card. Chat says: You are in a fight. Show the example again after it. | ADR-0206 | |
| 1014 | Turn on Thanks for a buff and Whisper by itself. Click Edit messages, change one, take one out and close the window. On the row Messages for the whisper click the round arrow, then press Ctrl+Z, then click the arrow again. Turn Whisper by itself off again. | The row says that it is your own list. The arrow puts our 30 back at once, without a second click. Ctrl+Z brings your list back. | ADR-0206 | |
| 1015 | **Second player.** **Group.** With the emote, the whisper and the button all off, let a friend in your group buff you. | The card shows the name and the buff. Under the mouse it says: Gave you this buff. Clicks on it go through to the game. | ADR-0206 | |
| 1016 | **Second player.** Turn on friendly nameplates in the game's options and let a stranger buff you. | Note whether a card comes, or whether the page says that the game did not name somebody. | ADR-0206 | |
| 1017 | **Second player.** Turn on Whisper by itself and let somebody new buff you. Then type /reload and let the same person buff you again within ten minutes. | One message goes out after 1 to 3 seconds and the card says Whispered. The second time neither card nor whisper. If no whisper goes out, note what the card and the page say. | ADR-0206 | |
| 1018 | **Second player.** Turn on Emote when I click the card, with Bow. Let somebody new buff you and click the card twice. With the whisper on too, point at the card after the whisper. | One bow, and the second click does nothing. Under the mouse the card says: Click to bow to them. | ADR-0206 | |
| 1019 | **Second player.** Turn on Button to buff them back. Target somebody else, let a group member buff you and click the icon on the card. Then the same with a stranger, and once with the card made bigger. | Your Arcane Intellect lands on the one who buffed you, and your target stays. The place you can click is exactly the icon. | ADR-0206 | |
| 1020 | **Second player.** **Fight.** With that icon showing, attack an easy hostile mob. | Card and icon go at once, with no message about a blocked action. | ADR-0206 | |
| 1021 | **Second player.** Let somebody buff you and walk out of sight while another card shows. | Their card has the picture of their class, cut round inside the ring. | ADR-0206 | |
| 1022 | **Second player.** Turn Thanks for a buff off, get a buff and fight an easy hostile mob. | No card, no whisper, no error. | ADR-0206 | |
| 1023 | **Only if you have it.** Log in with a class that has no such buff, a warrior for example, and turn on Button to buff them back. | The page says that your class has no buff for this button. | ADR-0206 | |

##### Lightning Bug

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1024 | Make the window larger, drag it by its title, then right-click the title. Open and close it several times fast. Then turn DaylightUI's Motion effects off and do it again. | It goes back to the middle and keeps its size. It fades softly and is never left half visible. Without motion it comes at once and the bug glows without pulsing. | ADR-0191 | |
| 1025 | Click Report on the test error, copy the address and open it in your browser. Do not send the form. | Our bug form on GitHub, filled in. | ADR-0200 | |
| 1026 | With an error of another AddOn click Copy, then each place under Where it can go, then Copy the address. Open one address each for CurseForge, Wago and WoWInterface. | The text fits the place. Every address starts with https, stands there in full and opens the right page. Note what GitHub does when that author has a form of their own. | ADR-0200 | |
| 1027 | **Only if you have it.** With an error marked likely, click Copy. | You can pick the AddOn, and the places follow. | ADR-0200 | |
| 1028 | Type /lbug performance and wait five minutes. Click AddOns in the table until four have a line, then a fifth. Point at the graph, at a heading and at a row. Press Alt+Z, wait ten seconds and press it again. | Four lines that keep their colors. The fifth is refused with a hint. Times, values and meanings show. After Alt+Z the graph goes on by itself, with a gap. | ADR-0201 | |
| 1029 | Click Measure memory. Then again in a fight with an easy hostile mob. | A short stop of the game and the time it took. In the fight it refuses. | ADR-0201 | |
| 1030 | Turn on Keep recording always, close the window, play ten minutes with a fight and open it. Then /reload, open it again and point at a row. Turn Keep recording always off again, unless you want to keep it. | The graph has those minutes. Lightning Bug's own line stays near zero. After the reload the tooltip has Last recorded session. | ADR-0201 | |
| 1031 | Type /lbug globals, click an AddOn you know, turn on Show expected names and press Copy the list. Paste it into a text file. | No stop you can feel. Odd names have a gold edge and a reason. At most 500 names, and not your character's. Note the bottom line and which names are wrongly called odd. | ADR-0202 | |
| 1032 | Type /lbug cvars and compare three values with the game's options. Click All and search for account, then for realm. Then pick a harmless setting that differs, press Copy the reset line, paste it into the chat, press Enter and click Look again. | The values match. No setting whose name has those words. The one you reset is gone from Not the default. | ADR-0202 | |
| 1033 | **Fight.** In a fight with an easy hostile mob press Look again on Globals, then open CVars and search. Start a look at Globals once just before a fight. Afterwards open Blocks. | Globals says: Not in a fight. Try again after it. A look that runs stops as the fight starts. CVars reads without a stop. No blocked action of Lightning Bug. | ADR-0202 | |
| 1034 | On Settings turn off Group by AddOn and pick another Sound. Point at a round arrow and click it. Change two more, then click Reset settings twice, a second apart. | An arrow stands beside each changed name and the top line counts them. The arrow puts back its own. After the reset all are back, and your errors and pins are still there. | ADR-0191, ADR-0196 | |
| 1035 | Turn DaylightUI off and /reload. Type /lbug welcome, then repeat 886, 891, 893 and the steps about Performance, Globals and Settings. Turn DaylightUI on again. | A plain dark window with a thin gold edge. All words can be read, the buttons work, and the arrows are small gold ones of our own. | ADR-0191, ADR-0198 | |
| 1049 | Turn Lustre, Lustre Circles, Lustre Postcards, Guide Tandem and Sundry off in the AddOn list and reload. Look around and fight one easy hostile mob. Then turn all on again and reload. | Without them DaylightUI looks and works as it does alone, with its own borders, arrows and cast bar. No error. Afterwards all your settings are back. | ADR-0103 | |

##### Lustre Probe, tabs 6 to 8

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1036 | **Only if you have it.** Open "6 Optional" when you happen to be in a dungeon or battleground, or have a friend at hand for a trade and a whisper. | Each line you did says done. Skip the rest. | ADR-0192 | |
| 1037 | **Second player.** "7 Thanks", first line, with friendly nameplates on: press Start. Let others give you buffs you do not have yet: one in your group, a stranger who is your target, a stranger with neither target nor nameplate, and last a stranger with a nameplate. Wait two seconds and press Stop. | The line says for how many the game gave a name. | ADR-0192, ADR-0206 | |
| 1038 | **Second player.** Third line, while the last stranger is near. Target another player, best one in your group. Press Show button 1: by unit, click the button at the top of the screen once and touch nothing for 3 seconds. Then the same with Show button 2: by name. | Each says whether the buff was cast, on whom, and whether your target stayed. | ADR-0192, ADR-0206 | |
| 1039 | **Second player.** For the rank: press Use my target instead and target a friendly player of a much lower level. Do both buttons again, then Put the button away. | The line says whether the game lowered the rank. Cannot tell is a real answer. | ADR-0192, ADR-0206 | |
| 1040 | Second line: press Whisper to myself, 5 seconds from now. Hands off keys and mouse for 9 seconds. | The line says whether the whisper went out. Only you get it. | ADR-0192, ADR-0206 | |
| 1041 | Last line: target a friend or a friendly character next to you. Press Thank my target now, from this click, and wait 4 seconds. Then Thank my target, 5 seconds from now, hands off for 9 seconds. | The line says for each whether the emote came. People nearby see both. | ADR-0192, ADR-0206 | |
| 1042 | "8 Flight", on the ground: go through Do the pictures move well? with each speed and Busy picture, two sizes. Then Does the gryphon flap? | Press the answer that fits. Put the pictures away and Put it away leave nothing on the screen. | ADR-0192, ADR-0199 | |
| 1043 | **Flight.** At a flight master, with Lustre's Flight window on DaylightUI's own: press Start at What does the flight map tell?, open his map and close it. Then Start this and the next two, and fly over at least one stop. No reload, no early landing. Stand still for ten seconds after it. | The lines end by themselves and say done. | ADR-0192, ADR-0199 | |
| 1044 | **Flight.** On a second flight with a stop ahead press Land early now, at the next point. This changes your flight. Press Write down what carries me as well. | You land at the next point, or you do not: press the answer. | ADR-0192, ADR-0199 | |

#### The owner's message of 2027-01-01

Rows 1050 to 1094, 44 rows (1060 was taken out: our border styles follow the shapes now), grouped by page as in [next-test.md](../next-test.md), which also has the order best to test. Get the new version and start the game again first. Nothing of this was seen in the game, except the answer to probe 1 of the shapes: the end became round.

##### Lustre: Shapes

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1050 | On the Borders page pick Daylight Default for Frames. Open Lustre, Shapes, and look at your frames before you click. With All frames under Settings for, click Spearhead and then Rounded under Right end. Look at your health and power bars. | Before the first click your frames look as before. Then **both bars keep their full height**, and only their end is cut into the shape, with border and background. If the bars are squeezed, the end is gone, a box shows or nothing changes, stop here and tell me which. | ADR-0209 | |
| 1051 | Click every other shape under Right end, then some under Left end. Click Undo the last change. | The example and your real frames change with each click. Undo brings back the shape before. | ADR-0209 | |
| 1052 | Pick Spearhead left and Rounded right and target something. Turn Mirror on frames that face you off and on. | With it on, the target has the two ends swapped. An end under a portrait stays straight, and the page says so. | ADR-0209 | |
| 1053 | Move the depth slider of an end from 15% to 60%, then back to 0%. | The end gets shallower and deeper, and 0% is the shape's own depth. Some shapes stop earlier. Name and numbers can be read. | ADR-0209 | |
| 1054 | In DaylightUI turn the border glow on. Set a thin border, then a thick one. | Border and shadow are as wide at the end as on top, with no gap or step where they meet. | ADR-0209 | |
| 1055 | Set DaylightUI's border glow to Neon and pick Spearhead, then Rounded. Put your glow and your border back. | The thin bright line ends at the shape, above and below. It does not stick out. | ADR-0209 | |
| 1056 | Lose some health to an easy hostile mob, then heal to full. | The moving edge of the bar is upright. No color shows outside the shape, and there is no dark corner when the bar is full. | ADR-0209 | |
| 1057 | Cast with the cast bar under your frame, then between the frames at Top and at Bottom, then on its own. Then pick other ends for Cast bars under Settings for. | The bar has the ends of your frame, then its own. Between the frames it stands beside both and does not lean. | ADR-0209 | |
| 1058 | **Fight.** Pick another shape while you fight an easy hostile mob. | No message about a blocked action. The page says: Changes show after the fight. The shape comes when the fight ends. | ADR-0209 | |
| 1059 | Change the ends of the player frame on DaylightUI's own page. Open Shapes again, then type /reload. Then pick the shape again. | Your DaylightUI setting stays, also after the reload, and the page says that you set these ends there. Picking the shape again uses it. | ADR-0209 | |
| 1061 | Press Reset page on Shapes. Then put your own border back on the Borders page. | Every frame and cast bar has the ends it had before 1050. | ADR-0209 | |

##### Lustre: Borders, nameplates

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1062 | In DaylightUI open Nameplates, General, Size and look. Set Health bar left end and Health bar right end to Leans /. On Lustre's Borders page pick Nameplates under Settings for. | The example and every style tile lean at both ends, and the border follows. The words say that DaylightUI keeps friendly nameplates straight. | ADR-0107, ADR-0118 | |
| 1063 | Set the right end to Leans \\, then to Straight, and change the Slant angle. Look at the Borders page each time. Then pick Windows under Settings for. | The example follows each change. For Windows it is straight again. | ADR-0107, ADR-0118 | |
| 1064 | With both ends leaning, walk up to an easy hostile mob. Try Bezel, Neon tube, Double line, Jeweled, Brushed metal, Glass and Daylight Default. | The border follows the slant left and right, as wide there as on top. No square corner sticks out. If an end is straight here, send me a picture. | ADR-0107, ADR-0118 | |
| 1065 | Look at the nameplate of a friendly player or a guard of your side. | Both ends are straight in every style. That is DaylightUI's own rule. | ADR-0107, ADR-0118 | |
| 1066 | Set Health bar height to 16, then to about 30, and look at the hostile mob's nameplate each time. | The border follows both ends at both heights. | ADR-0107, ADR-0118 | |
| 1067 | Lower Missing health opacity below 80% and look at that nameplate in Bezel and in Glass. Put your nameplate settings back. | The ends still lean with the border on them. Glass may show DaylightUI's own border instead, but never square corners. | ADR-0107, ADR-0118 | |

##### Lustre: Presets, bar colors and Reset page

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1068 | Presets: click Save my look once, as your way home. In DaylightUI set the shared health color to One color, green, power to One color, purple, and Cast bar fill style to One color, red. Give the accent another color. Click Save my look again, then its tile under My looks. | The example has a green health bar, a purple power bar and a red cast bar. The accent shows only in what is not a bar, and in the three colors on the tile. The bar on the tile is green too. | ADR-0208 | |
| 1069 | Change health, power and cast bar to class color, power type and Daylight gradient. Click the new look on Presets, then Use this look, and cast a spell. | Health is green, power purple and the cast bar red again. The line says that you use this look, without: with changes of yours. | ADR-0208 | |
| 1070 | Click Undo on the Presets page. | Class color, power type and Daylight gradient are back. | ADR-0208 | |
| 1071 | With Lustre's looks color health and power off, click Molten Forge, then Use this look. | Borders, accent and cast bar change. Health and power keep their colors, in the example too. | ADR-0208 | |
| 1072 | Turn Lustre's looks color health and power on and use Molten Forge again. Then turn Health bars off and use Neon Nights. Put both switches back. | First health and power take the look's gradient. With Health bars off, health stays and power changes. | ADR-0208 | |
| 1073 | **Only if you have it.** Click a look you saved this morning or earlier. Then click Save over, wait a second and click again. | A line says that it was saved without the colors of your health and power bars. After Save over the line is gone. | ADR-0208 | |
| 1074 | With two looks of your own, press Reset page on Presets. Type /reload, open Presets and click Undo. | After the reset My looks is empty and your interface has not changed. After Undo both looks are back with their names. | ADR-0208 | |
| 1075 | Press Reset page on Presets again, then DaylightUI's own Undo in the options window, without closing it. At the end use the look you saved first in 1068. | Your looks come back, and so do the switches. At the end all is as before this part. | ADR-0208 | |

##### Lustre: Tooltips, the example

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1076 | Tooltips page: turn Lustre's look on tooltips on. Click several classes, colors and strengths. | The example changes with every click, while the page stays open. | ADR-0188 | |
| 1077 | Turn Dragon on elites, rares and bosses on, then Large icon on items and spells. | The example changes to an elite with the dragon, then to an item with its large icon. | ADR-0188 | |
| 1078 | Click each tile of The example shows: Player, Elite, Rare, Boss, Item, Spell. | The example is that kind of card each time, at its own width, with the picture in the right place. | ADR-0188 | |
| 1079 | Turn Large icon off, click Item, then a tile under Strength. | The example goes to a card that has a picture, and shows the new strength. | ADR-0188 | |
| 1080 | **Fight.** With the page open let an easy hostile mob attack you. Turn the look off and on in the fight, then end the fight. | The page says that it waits for the end of the fight. After it the example is there again with its picture. | ADR-0188 | |

##### Sundry: the card and its messages

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1081 | Other players, Thanks for a buff: press Show an example. | The card is about two thirds of its old size. It has two lines you can read: your name, and a buff below it. | ADR-0207 | |
| 1082 | With the example up, drag Size of the card to 50%, to 125% and back to 65%. | The card changes at once and its middle stays in place. From 95% on it has three lines. Border and portrait fit at every size. | ADR-0207 | |
| 1083 | Type /dui unlock, drag the card somewhere else and lock. Change the size, type /reload and show the example again. | The card is still where you put it. | ADR-0207 | |
| 1084 | Show the example at 65% and rest the mouse on it. | A tooltip shows the name, the full name of the buff and what a click does. | ADR-0207 | |
| 1085 | **Second player.** As a mage, priest, druid or paladin turn on Button to buff them back. Let a friend without your buff buff you and click the icon on the card. Once at 50% and once at 125%, ten minutes apart or with another player. | The whole icon can be clicked at both sizes and lights up under the mouse. Your buff lands on them, and your target stays. | ADR-0207 | |
| 1086 | Look at the row Messages for the whisper with Whisper by itself off, then on. | 30 messages, if you never changed the list. With the switch off it says that none goes out. With it on, one is whispered to each person who buffs you. | ADR-0207 | |
| 1087 | Click Edit messages. Scroll with the mouse wheel over the boxes, click a message, change it and press Enter. | The window opens in front of the options and the list scrolls. At the bottom it says: Saved. | ADR-0207 | |
| 1088 | Write a new message with {name} in it and press Enter. Click the X of another message, then Undo in the window. | The new one stands at the end of the list. The other one goes, and Undo brings it back. | ADR-0207 | |
| 1089 | Click Show one in my chat a few times. | Only your own chat shows a message, with your name and a buff filled in. Nobody gets a whisper. | ADR-0207 | |
| 1090 | Click Put our list back once and wait four seconds. Then click it twice, about a second apart. | The first time it asks in amber and goes back to normal. The second time our 30 messages are back. | ADR-0207 | |
| 1091 | With the window open and no box active, walk with your keys and press Escape. Open it again, click into a box and press Escape twice. | You can walk. Escape closes only this window, not the options. In a box the first Escape leaves the box and the second closes the window. | ADR-0207 | |
| 1092 | **Fight.** Drag the window by its title, close it and open it again. Then fight an easy hostile mob and close it with the X. | It opens where you left it. In the fight the X closes it, without an error. | ADR-0207 | |
| 1093 | **Fight.** Type /reload and open the options, but not the window. Attack an easy hostile mob and click Edit messages for the first time now. | The window opens without a message about a blocked action. If one comes, press Ignore and tell me. | ADR-0207 | |
| 1094 | **Second player.** Turn on Whisper by itself and let a friend buff you. For another try wait ten minutes, or ask somebody else. | One to three seconds later they get one of the messages, and the card says Whispered: and how it begins. | ADR-0207 | |

#### Presets with a layout, borders on the shapes, flight pictures

Rows 1095 to 1136, 42 rows, of 2027-01-01. Link the AddOns again first: Lustre Postcards is new. Nothing of this was seen in the game.

##### Lustre: Presets, second part

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1095 | Open Lustre, Presets. Click Save my look. Press Escape, click it again, type a name and press Enter. | A name box with "My look 1" filled in, and Look only picked. Escape saves nothing. Enter saves, and the new preset is shown with its name. | ADR-0210 | |
| 1096 | Click Save my look again, type the same name and press Enter twice. Then click Change the name, and Cancel. | The page asks whether to save over it. Enter does not save over it. Nothing has changed after Cancel. | ADR-0210 | |
| 1097 | Turn on the Info Bar and Day and Night, move some frames, then save with the kind Full preset (includes layout). | The preset is in the group Full presets. Its buttons are Use look and layout, and a smaller Use look only. | ADR-0210 | |
| 1098 | Move the player frame, raid frames, chat, info panel, Info Bar and Day and Night, change some sizes, and take another look. Then use the Full preset with Use look and layout. | Look, sizes and positions are as you saved them, to the pixel. Look closely at the raid frames and the info panel. | ADR-0210 | |
| 1099 | Click Undo. Use the preset again, type /reload, and click Undo once more. | Both times look and layout come back together, as they were before the preset. | ADR-0210 | |
| 1100 | Use the Full preset, move the chat by hand, then click Undo. | The chat stays where you put it and the page names it. All else goes back. | ADR-0210 | |
| 1101 | Lock the player frame in DaylightUI somewhere else, and use the Full preset. | The player frame stays, and the page says it is locked in DaylightUI. The other frames move. | ADR-0210 | |
| 1102 | **Fight.** Click Use look and layout and attack an easy hostile mob at once. Then end the fight. | If the fight came in time, the page says "The positions follow after the fight." After it all frames stand right. No error in Lightning Bug. | ADR-0210 | |
| 1103 | Open DaylightUI's unlock mode and look at a Full preset on the page. | Use look and layout is gray, and the page says to lock your frames first. | ADR-0210 | |
| 1104 | Turn off the swing timer's attachment to the player frame and turn on the chat's "match the info panel" switch. Save a Full preset, turn both the other way, then use it. | Both switches are as saved, and the sizes fit them. Undo turns them back. | ADR-0210 | |
| 1105 | With a Full preset picked, click Show the text beside Copy export text. Copy the text, turn on With the layout, and copy that one too. Import both. | The first comes in as Look only and says it was sent without its layout. The second comes in as a Full preset, and Use look and layout asks for a second click. | ADR-0210 | |
| 1106 | Under Save how it is now in this preset, pick the other kind and click Save over twice, with a short pause. | The preset moves to the other group. Before you turn a Full preset into Look only, the page says its layout is lost. | ADR-0210 | |
| 1107 | Pick a preset of yours, click Delete at the top twice with a short pause, type /reload, then click Undo. | It is gone after the second click. After Undo it is back at its old place, with its layout. | ADR-0210 | |
| 1108 | Change the UI scale or window size in the game's own settings, and look at a Full preset. | Only Use look only is offered, and the page says the preset was made on a screen of another size. | ADR-0210 | |
| 1109 | Make the options window as narrow as it goes, with a Full preset picked and with the name step open. | The buttons go to a second line. Nothing is cut off or overlaps. | ADR-0210 | |
| 1110 | Lock the Info Bar at the top of the screen. Use a Full preset that has it at the bottom. | The Info Bar stays at the top, and the page names it. | ADR-0210 | |
| 1111 | **Fight.** Use a Full preset and attack an easy hostile mob at once. Type /reload in the fight. After the fight move the chat by hand, use the Full preset again, then click Undo. | The chat goes back to where you put it by hand. No error. | ADR-0210 | |
| 1112 | **Fight.** Use a Full preset, click Undo and attack an easy hostile mob at once. Type /reload, then click Undo again after the fight. | All is as it was before the preset. | ADR-0210 | |
| 1113 | **Only if you use raid frames.** Use a Full preset, change the direction in which the raid frames grow, then click Undo. | The raid frames go back to their old place. | ADR-0210 | |

##### Lustre: Shapes, second part

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1114 | On Lustre's Borders page pick Brushed metal with a polished metal. On the Shapes page pick All frames and set both ends to Spearhead, then Rounded, Cut corners, Swallowtail, Saber and Saber turned over. | The metal goes round each end as one piece, as wide there as on top. No gap, no step, no thin line between pieces. The shading turns with the end. | ADR-0211 | |
| 1115 | Keep Spearhead, then Rounded, and pick Bezel, Neon tube, Double line and Jeweled on the Borders page. | Each style goes round the whole end. Lines meet at the corners. Jeweled has a gem in the middle of each end. | ADR-0211 | |
| 1116 | Pick Angled / at one end and Rounded at the other, then a portrait on the frame, then set the depth to its least and its most. | Both ends have their own border. The side with the portrait stays as it was before. | ADR-0211 | |
| 1117 | Set Border width to 50% and then to 200% with Rounded ends. | The border stays even along the end at both widths. | ADR-0211 | |
| 1118 | Turn on Shine (often) with Brushed metal and Rounded ends. | The light runs along the top, round the end and along the bottom, without a jump. | ADR-0211 | |
| 1119 | Pick Glass with Angled / ends, then with Spearhead. Look at the Shapes page as well. | With Angled / the glass follows and no square corner sticks out. With Spearhead the frame has DaylightUI's border, and the page says that Glass cannot follow this shape. With any other style that line is not there. | ADR-0211 | |
| 1120 | With Glass and a portrait on the frame, change the free end from Angled / to Rounded, both at 50% depth, and back. | Frame and portrait ring change together: both have DaylightUI's border, then both are glass again. | ADR-0211 | |
| 1121 | **Fight.** With Brushed metal and Spearhead ends, fight an easy hostile mob until you have threat. | The whole border turns red, the ends too, and goes back to metal after. No message about a blocked action. | ADR-0211 | |
| 1122 | Turn on snow, then a holiday decoration, with Rounded ends and then Swallowtail. | Nothing hangs in the air where the end is cut away. On Swallowtail the art may go to the corners. | ADR-0211 | |
| 1123 | On the Shapes page go back to As in DaylightUI for all frames. | The borders are as before, with nothing left at the ends. | ADR-0211 | |

##### Lustre: Color, Borders, Portraits, second part

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1124 | In DaylightUI set both ends of the nameplate health bar to lean. On Lustre's Color page pick Nameplate health, then Friendly nameplate health. | The example leans at both ends for Nameplate health, and is straight for the friendly one. | ADR-0211, ADR-0147 | |
| 1125 | On the Borders page pick Nameplates, any style of ours, and set Border width to 25%. Then click Make it wider. | A line says the border is under 3 pixels and nameplates show DaylightUI's own. After the click it is gone and your style shows on nameplates. | ADR-0211, ADR-0147 | |
| 1126 | **Fight.** With a Lustre border on your frames, fight an easy hostile mob. If you can, let something stun you or knock you back. | Lightning Bug stays quiet. This is the error you sent me: a secret number in BorderWidth.lua. | ADR-0211, ADR-0147 | |

##### Lustre: Flights, second part

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1127 | Look at the AddOn list at the character select screen. If Lustre Postcards is missing, run the link command from Before you start and restart the game. | Lustre Postcards stands there, not out of date, with its own icon: a card with an eagle's head of stone. | ADR-0212 | |
| 1128 | Open Lustre, Flights again. | The example shows Everlook, Talrendis Point, Ratchet and Theramore as paintings. The row "Pictures of the places" is gone. No error. | ADR-0212 | |
| 1129 | **Flight.** Take a real flight with at least one stop on the way. | The picture of the place you left shows within a moment of take-off. The next ones glide in and melt into each other, with no hard edge between them. The landmark of each place is in the window. | ADR-0212 | |
| 1130 | **Flight.** Watch a busy picture, such as Booty Bay or Stormwind, while it glides slowly. | It is calm. If fine lines flicker, say so: the files then need smaller copies. | ADR-0212 | |
| 1131 | **Flight.** Land at a place with a picture. | The picture opens into the postcard. Judge the pale sides of the picture on the card: are they good as they are? | ADR-0212 | |
| 1132 | **Flight.** Type /reload in the middle of a flight. | The window comes back, and its pictures show or fade in over the landscape. | ADR-0212 | |
| 1133 | **Flight.** Fly to or from Undercity or Darkshire. | The place is dark but can be read, and it melts into its neighbor by day through a darker haze. | ADR-0212 | |
| 1134 | Switch Lustre Postcards off in the AddOn list and /reload. Open Flights and press Switch on in the row about the pictures. | First landscapes, with mountains, desert and woods in about the lower half of the window, and the row says the pack is installed but switched off. After the press the pictures are back. | ADR-0212 | |
| 1135 | With Lustre Postcards off, press Preview at A landing on the screen. Switch the pack on again. | The postcard opens over a landscape, and the landscape does not jump as the card opens. | ADR-0212 | |
| 1136 | Open Lustre, Portraits, Animated circle, with Lustre Circles switched off. | The card "More circles" works as before. Its code moved into a shared file. | ADR-0212 | |

#### The shape error, the sidebar, tooltips

Rows 1137 to 1141, 5 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1137 | Open Lustre, Shapes. Pick Spear for both ends of the player frame, then two other shapes. Type /reload. | The ends change with each click and are still there after the reload. Lightning Bug stays quiet. This is the error you sent me twice. | ADR-0209 | |
| 1138 | **Second player.** With shaped ends on your frame, let a friend heal you while your health is nearly full. | The part of the heal that runs past your health ends inside the shape. No error. | ADR-0209 | |
| 1139 | Open the options and look at the pages of Lustre, then of Sundry. | Overview is first. All others follow from A to Z. | ADR-0213 | |
| 1140 | Click the dot beside Tooltips in DaylightUI's sidebar, say yes and reload. Open Lustre, Tooltips and press Turn them on. Say yes and reload again. | The page says that DaylightUI's tooltips are switched off. The button asks first and then offers the reload. After it the line is gone. | ADR-0153 | |
| 1141 | Turn on Lustre's look on tooltips and point at a player outside a fight. Then set Strength to 30% and point again. | The class drawing stands behind the words, and is easier to see at 30%. | ADR-0153 | |

#### A banner for achievements

Rows 1142 to 1151, 10 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1142 | In Lustre, Banners and Scenes, set Settings for to Achievements. Press Preview at Achievements on the screen. | The page says that the banner is off and has a button to turn it on. The example plays all the same, at the top in the middle, for about six seconds. | ADR-0214 | |
| 1143 | Press Preview at Five at once on the screen. | Three banners, one after another. The third says "and 2 more". | ADR-0214 | |
| 1144 | Pick each of the six styles and preview it. Rune circle also at Size 1.5. | The icon, the name and the points can be read on each, and nothing is cut off by the edge of the screen. | ADR-0214 | |
| 1145 | Turn the banner on. Unlock the frames, click the handle of Achievement banner and press Options. Pick another style and change Size. | The banner that stands on the screen changes with each click. Move it, lock, and preview: it plays at the new place. | ADR-0214 | |
| 1146 | Complete a challenge of the Legacy window, if possible one for exploring a zone. | Our banner shows its icon, name and Legacy Points. The game's pop-up at the bottom does not show. Note the exact words of the small line. | ADR-0214 | |
| 1147 | **Mouse.** Hold the mouse where the game's pop-ups appear while you complete a challenge. Wait for our banner to end, move the mouse away, and complete another one with the banner off. | The game's pop-up for the second one shows as always, at its usual height and not above a gap. | ADR-0214 | |
| 1148 | Complete several challenges at once, if you can. | One banner after another, and the third counts the rest. The game's pop-ups for those that wait may show meanwhile. | ADR-0214 | |
| 1149 | Preview the achievement banner, then at once preview Level up. | The achievement banner goes quickly and the level banner plays alone. | ADR-0214 | |
| 1150 | **Fight.** Attack an easy hostile mob and preview the banner. | It plays, clicks go through it, and Lightning Bug stays quiet. | ADR-0214 | |
| 1151 | Move the banner and save a Full preset. Turn the banner off, reset its place, type /reload, use the preset, and turn the banner on. | It stands where it was when you saved. The preset did not say that a frame is not there. | ADR-0214, ADR-0210 | |

#### The example on Presets

Rows 1152 to 1164, 13 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1152 | Open Lustre, Presets. Click your Full preset under My looks and compare the example with your player frame. | The same border round both bars. Health and power have their own textures and touch each other. The portrait is in the same ring at the left end, the circle goes round it as wide as on your frame, and the head steps out at the top. The cast bar is below, the arrow at the right. There is no strip of colors. | ADR-0215 | |
| 1153 | Read the line under the example while the old preset is picked. | If a frame has a texture of its own: the look was saved without the bar textures of single frames, and to add them you use this look first, then click Save over. | ADR-0215 | |
| 1154 | Click Use this look. Then click Save over under My looks, twice, as a Full preset. Pick that look again. | The line about what is missing is gone. At the top it says that you use this look, without "with changes of yours". | ADR-0215 | |
| 1155 | In DaylightUI give your player health bar another texture. Go back to Presets, pick your look and click Use this look. | Your health and power bars have the saved textures again. | ADR-0215 | |
| 1156 | Use Molten Forge, then click Undo. | With Molten Forge all bars have its ember texture, also those that had their own. Undo brings back each bar's own texture. | ADR-0215 | |
| 1157 | Click every tile under Looks, twice round. Then make the options window as narrow as it goes. | The example changes with each click, the frame in it keeps its size, and your interface does not change. Nothing is cut or lies over other text. | ADR-0215 | |
| 1158 | On the Portraits page change how far the 3D portrait steps out, and switch the circles between full and narrow. Save a new look and look at the example. | The head in the example steps out as far as on your frame, and the circle ends where it does there. | ADR-0215 | |
| 1159 | On the Textures page give health, power and cast a different 3D look. Save a new look and pick its tile. | Each of the three bars in the example has its own 3D look. The bar on the tile has the texture of your health bar. | ADR-0215 | |
| 1160 | Set the circle's color to the accent and save a look. Then pick another accent on the Color page and click the tile of the saved look. | The circle in the example has the accent the look was saved with, not the new one. | ADR-0215 | |
| 1161 | Click the tile Plain DaylightUI and compare it with your frame after Use this look. Then click Undo. | Border and bars in the example look as they do on the frame after the click, with DaylightUI's own shaded bar. | ADR-0215 | |
| 1162 | In DaylightUI pick "Lustre Ember (Tube)" as the health texture of the target frame only. Save a look on the Presets page. | The page says that a 3D look that is part of the name of one frame's texture could not be kept for that frame alone. | ADR-0215 | |
| 1163 | Give your player health bar its own texture and use Frozen Crown. Switch DaylightUI's Unit Frames off and click Undo. Switch them on again and click Undo once more. | The first Undo says that the bar texture is not back yet. After the second one your health bar has its own texture again. | ADR-0215 | |
| 1164 | On the Portraits page pick a ring and a circle, turn Stack looks on and save a look. Turn Stack looks off, then use that look. | Ring and circle show together again, in the example and on your frame. Undo turns Stack looks off again. | ADR-0215 | |

#### The chat line about ApplyStyle

Row 1165, 1 row, of 2027-01-01.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1165 | With weather or festive decorations on and Polestar loaded, log in and play for five minutes. Then change the style of Polestar's guide window in Polestar's own options. | No line "only Daylight UI's own functions can be hooked" in the chat. Snow or garland on that window stays on its edge, and goes when the window has no background. | ADR-0117 | |

#### The new tooltips

Rows 1166 to 1208, 43 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1166 | Quit and start the game. Open Lustre, Tooltips. | The look is off. The example shows DaylightUI's own card. No error in Lightning Bug. | ADR-0216 | |
| 1167 | Turn on "Lustre's look on tooltips". | The example changes: no line along the top, round corners, a picture behind the text. | ADR-0216 | |
| 1168 | Click through all twelve tiles of "The example shows". | Each draws its own card. Nothing overlaps or is cut. | ADR-0216 | |
| 1169 | Click the nine classes. | Each has its own picture, and all text is easy to read. | ADR-0216 | |
| 1170 | Move "Strength" from 0 to 100%. | The picture behind the text goes from nothing to full strength. | ADR-0216 | |
| 1171 | Press DaylightUI's Undo button. | Strength goes back one step. The look stays on. | ADR-0216 | |
| 1172 | Click the name, a label, a value, the corner picture, the bar and the right half of the card in the example. | The page jumps to the rows of that part each time. | ADR-0216 | |
| 1173 | Point at yourself, a friendly player, a creature, an item and a spell. | No colored line along the top. Four round corners without a gap or a square edge. | ADR-0216 | |
| 1174 | Point at a player, and at once at an item in your bag, then at a mailbox. | No picture or portrait of the player is left. | ADR-0216 | |
| 1175 | Move "Rounded corners" to 0, then to 24, and point at a small and a tall tooltip each time. | At 0 DaylightUI's cut corner is back. At 24 it is as round as the border allows, on small and tall cards. | ADR-0216 | |
| 1176 | On the Borders page give the frames a thick border, then point at a player. | The picture ends at the border, and the corners are still clean. | ADR-0216 | |
| 1177 | Turn "Colored line along the top" on, then off again. | The line comes back and ends where the corners begin, then goes. | ADR-0216 | |
| 1178 | On DaylightUI's Tooltips page switch its cut corner on, then open Lustre's Tooltips page. | The cut corner stays. Our page says that DaylightUI's own switch decides. "Use Lustre's" brings the round corners back. | ADR-0216 | |
| 1179 | Point at your own character and compare with your Player frame. | Health and power have the same texture, colors and empty part. | ADR-0216 | |
| 1180 | Set the Player frame's health color to Daylight gradient, then to Accent color, and point at yourself each time. | The tooltip follows both times. | ADR-0216 | |
| 1181 | Target one creature and point at another. Do it once with the Target frame on Class gradient. | The bar looks like the Target frame, in the color of the creature under the mouse. There is no power bar. | ADR-0216 | |
| 1182 | Fight an easy hostile mob and keep the mouse on it. | The health bar goes down smoothly. No error. The corner picture may be missing in the fight, as in DaylightUI. | ADR-0216 | |
| 1183 | Point at the dead mob. | The bar has the color of the dead. | ADR-0216 | |
| 1184 | Point at a creature you need for a quest. | The quest's progress bar is DaylightUI's own, at its usual height. | ADR-0216 | |
| 1185 | Set "Height of health and power" to 3x and point at a player. | Both bars are higher, cover no text, and there is only one bar at each place. | ADR-0216 | |
| 1186 | Set "Corner picture of players" to "3D portrait" and point at a player nearby. | First the flat portrait, a moment later the 3D one. | ADR-0216 | |
| 1187 | Look away, then point at the same player again. | The 3D portrait comes again. This is the most important step: nobody knows yet whether the game does it. | ADR-0216 | |
| 1188 | Point at a player far away. | A flat picture. No empty or white square. | ADR-0216 | |
| 1189 | Set "Corner picture of creatures" to "3D portrait" and move the mouse quickly over several creatures. | Never the face of the creature before. | ADR-0216 | |
| 1190 | Turn on "Fade out world tooltips" in DaylightUI and look away from a player. | Picture, 3D portrait and round corners fade together with the card. | ADR-0216 | |
| 1191 | Set "Size of the corner picture" to 2x and point at a player with a long name. | The picture is larger and the name moves aside. | ADR-0216 | |
| 1192 | Point at an elite, and at a rare if you find one. | Its own portrait behind the text at the right, with a soft edge. The dragon on the top right corner, gold or silver. Tell us if the portrait is too blurry. | ADR-0216 | |
| 1193 | Set "Size of the dragon" to 1.5 and point at an elite with a long name. | The tail is not over the words. The jaw may touch the end of the name. | ADR-0216 | |
| 1194 | Point at an elite near the right edge of the screen. | Tell us if the wing is cut off and if that bothers you. | ADR-0216 | |
| 1195 | Point at an ordinary creature. | No picture behind the text and no dragon. | ADR-0216 | |
| 1196 | Set "Portrait behind creatures" to "Every creature" and point at an ordinary creature. | Its portrait behind the text, still without a dragon. | ADR-0216 | |
| 1197 | Set "Which picture" to "Their portrait" and point at a player nearby. | The player's portrait behind the text. | ADR-0216 | |
| 1198 | Turn on "Large icon on items and spells". Point at an item, hold Shift to compare, then point at a spell. | The thing's own icon, large, behind the text of each card. | ADR-0216 | |
| 1199 | Point at a macro on your action bar that casts a spell. | Behind the text the same icon as in the corner of the card, or none. Never another one. | ADR-0216 | |
| 1200 | Set "Color of the name" to "Your own color", pick one, and point at a player with two names. | Both words have your color. | ADR-0216 | |
| 1201 | Turn on "Name in capitals" and point at a player and an item. | The player's name is in capitals. The item's name keeps its letters and its quality color. | ADR-0216 | |
| 1202 | Pick your own color for labels, values and small text. | Each part changes on its own. Each reset arrow puts its part back. | ADR-0216 | |
| 1203 | Turn Portraits off on DaylightUI's Tooltips page and open Lustre, Tooltips. | A line says so. "Turn on" brings them back. | ADR-0216 | |
| 1204 | Set DaylightUI's tooltip style to Simple and move "Size of the corner picture" on our page. | The page says the look needs Rich. The example still shows the new size. | ADR-0216 | |
| 1205 | Press "Use Rich". | The look is back on real tooltips. | ADR-0216 | |
| 1206 | Press "Reset page". | All rows of the page are back at the start, and the look is off. | ADR-0216 | |
| 1207 | Turn the look on. In a dungeon, point at your group, an elite and a boss. | Pictures as outside, or none. No error. Note what the boss shows. | ADR-0216 | |
| 1208 | Turn the look off and point at a player. | DaylightUI's own tooltip at once: its line, its cut corner, its bars and colors. | ADR-0216 | |

#### Tooltips in a preset

Rows 1209 to 1214, 6 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1209 | Update and restart the game. Turn Lustre's look on tooltips on, change its strength, corners and a color. Open Lustre, Presets and click your Full preset. | The line under the example says the look was saved without your tooltip settings. | ADR-0217 | |
| 1210 | Click Use this look, then Save over, twice, as a Full preset. Pick it again. | The line is gone. Your tooltips did not change. | ADR-0217 | |
| 1211 | Change strength, corners and the color of the name on the Tooltips page, and turn the look off. Use your preset, then point at a player. | The tooltip looks as you saved it, colors too. Presets says you use this look, without "with changes of yours". | ADR-0217 | |
| 1212 | Click Undo on Presets. | The look on tooltips is off again, with the changes of the last step. | ADR-0217 | |
| 1213 | Under The parts switch Tooltips off and use your preset. Then switch the part on again. | Your tooltips stay as they are. | ADR-0217 | |
| 1214 | With the look on tooltips on, use Molten Forge, then Plain DaylightUI, then Undo. | Molten Forge leaves tooltips alone. Plain DaylightUI turns our look on them off. Undo turns it on again. | ADR-0217 | |

#### Lights over the Info Bar

Rows 1215 to 1217, 3 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1215 | Set the festive decorations to Always Winter Veil, with the Info Bar at the bottom under the experience bar. Switch Info Bar off in the list of frames, then on. | Off: nothing lies on the Info Bar, also no lights from the bar above it. The garland on top of the experience bar stays. On: the Info Bar has its own garland. | ADR-0168 | |
| 1216 | Turn the whole Info Bar off on its own page, wait two seconds, and turn it on again. | Without it the lights hang below the experience bar. With it they are gone again. | ADR-0168 | |
| 1217 | The same place with snow as the weather. | No icicles hang onto the Info Bar. | ADR-0168 | |

#### The round spell icon

Rows 1218 to 1220, 3 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1218 | Cast Bar page, bar between the frames, round icon. Try Normal and two larger sizes, with and without border, and cast. | The icon sits right against the slanted end, with no empty gap before it. The end's border stays whole. Name and fill start right after the icon. | ADR-0186 | |
| 1219 | On the Shapes page give the cast bar a Rounded, a Spearhead and a Saber left end, one after the other. | The round icon touches each end and never sticks out past it. | ADR-0186 | |
| 1220 | Set the icon to square. | It stands where it did before, its upper corner clear of the slope. | ADR-0186 | |

#### The figure and the circle in the Presets example

Rows 1221 to 1224, 4 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1221 | Open Lustre, Presets and click your Full preset. Look at the example. | The whole 3D figure is there, with chin and shoulders, and steps out at the top. No black half below the eyes. | ADR-0215 | |
| 1222 | On the Portraits page turn on Follow my talents, with a circle picked that is not the one of your talents. Go back to Presets and click two presets that have a circle. | Both examples have the circle of your talents, as your real frame has it. | ADR-0215 | |
| 1223 | Turn Follow my talents off and look at the same two presets. | Each example has the circle saved in it. After Use look only, your frame has that one too. | ADR-0215 | |
| 1224 | Look at the lower part of the Presets page. Search the options for import, then for bring in a look. | The card is called Import, and the row under My looks is called Copy export text. Both searches find the card. | ADR-0187 | |

#### An icon on objects, a gold ! on quests

Rows 1225 to 1231, 7 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1225 | On the Tooltips page set the corner of creatures to 3D portrait. Click Creature, Elite and Boss under the example. | Each icon says 3D in game, and the line below says that a made-up creature has nobody to show in 3D. | ADR-0218 | |
| 1226 | Point at a real creature near you. | The 3D portrait is in the corner, without those words. | ADR-0218 | |
| 1227 | Point at a herb, an ore vein, a locked chest, a mailbox and a campfire. | Herb, pick and key for the first three, a gear on the others. No icon is a green square or empty. Name and lines stay readable. | ADR-0218 | |
| 1228 | Turn Large icon on items, spells and objects on and point at the herb again. | The same icon is large and soft behind the text. | ADR-0218 | |
| 1229 | Point at something you have to collect or use for a quest, then at a creature you have to kill for one, with Portrait behind creatures at None. | A gold ! stands behind the text at the right, whole, and no word is hard to read. The object's icon has a golden edge. | ADR-0218 | |
| 1230 | Turn Icon on objects and Gold ! behind quests off and point at the same things. | DaylightUI's plain tooltips are back. | ADR-0218 | |
| 1231 | Use one of your presets that you saved over today, then look at the two switches. | They are as they were when you saved. | ADR-0218 | |

#### Three new banners, and the ribbon

Rows 1232 to 1240, 9 rows, of 2027-01-01. Nothing of this was seen in the game.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1232 | Open Banners and Scenes. Look at the styles of each banner. | Old scroll, Rune circle, Silk ribbon, War banner, Golden wings and Crystals. None is empty. | ADR-0219 | |
| 1233 | Pick Silk ribbon and play it. | It is bent to a low arch, and the words stand in its middle. | ADR-0219 | |
| 1234 | Pick War banner, once with a gradient as its color. | The pole comes first, then the cloth rolls down. It has both colors, and the pole has no gaps. | ADR-0219 | |
| 1235 | Pick Golden wings. | The wings open from behind the black stone. All words are inside the frame. | ADR-0219 | |
| 1236 | Pick Crystals. | The crystals grow out from behind the slab and glint. They rest in your color, not gray. | ADR-0219 | |
| 1237 | Show each of the three over snow and in the dark, then let it go. | All words are readable, and nothing is left on the screen. | ADR-0219 | |
| 1238 | Use the presets Frozen Crown, Molten Forge and Wild Grove. | Their banners are Crystals, Golden wings and War banner. | ADR-0219 | |
| 1239 | Turn weather or the festive decorations on, for Nameplates too, with an Info Bar shown. Log in near creatures with nameplates and wait 15 seconds. | No error in Lightning Bug. The nameplates and the other frames have their art. | ADR-0117 | |
| 1240 | With weather on and set to The weather outside, stand outdoors in real rain for a minute and a half. Then type /dui weather. | Rain runs and drips on your frames. Send me the line from the chat. | ADR-0163 | |

#### The welcome on one page, and the Overview in boxes

Rows 1246 to 1255, 10 rows, of 2027-01-01. Nothing of this was seen in the game. Rows 1241 to 1245 are gone: they tested the welcome that the tour replaced.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1246 | Log in on an account that has none of our AddOns' welcomes yet, or type /dui lustre tour and go on with row 1247. | One small window with the ninja, and nothing else opens. With several new AddOns it lists them, each with a Show me button. | ADR-0221 | |
| 1247 | Type /dui lustre tour. Press Next to the end. | DaylightUI's options open. A card with the ninja stands beside them and counts 1 of 8 to 8 of 8. Each step shows the page that the card names, and the row it means lights up. | ADR-0221 | |
| 1248 | On the last card press See 8 more, then Back and Next a few times. | The tour goes on through Lustre's other pages. Nothing of your settings changed by itself. | ADR-0221 | |
| 1249 | Start the tour four times. End it with End tour, with the X, with Escape, and by closing the options. | It ends at once each time, and one line in chat says how to start it again. After Escape the options stay open. | ADR-0221 | |
| 1250 | Start the tour. Drag the card somewhere else and press Next. Then make DaylightUI's window large and start the tour again. | The dragged card stays where you put it. Without room beside the options the card lies over their lower right corner. | ADR-0221 | |
| 1251 | **Fight.** Start the tour and attack an easy hostile mob. Then start it again, and unlock DaylightUI's frames and lock them. | The card goes away and comes back at the same step, or the tour ends if the options closed. No error. | ADR-0221 | |
| 1252 | Type /dui sundry tour and /dui tandem tour. | Each goes through its own pages. Without a guide AddOn, Guide Tandem says which ones it works with. | ADR-0221 | |
| 1253 | Type /lbug tour, also with DaylightUI turned off. Press Make a test error on the first card. | The tour runs in Lightning Bug's own window, four steps. The test error comes into the list. | ADR-0221 | |
| 1254 | Open the Overview page of Lustre, Sundry and Guide Tandem. Click a name, then Start the tour. Make DaylightUI's window narrow, then wide. Type /lbug about as well. | The names stand in boxes, three side by side, and fewer when there is no room. A click opens that page. The tour starts from there. | ADR-0221 | |
| 1255 | Update Sundry while you are off your mount. Open its Overview page, then look through its pages. | The ninja kneels beside a leather pouch and holds up a red potion. He is no longer the jeweler of Lustre. The page Bags has only Macros that keep up, and nothing says Riding set. | ADR-0222 | |

#### New flight pictures

Rows 1256 to 1258, 3 rows, of 2027-01-01. Nothing of this was seen in the game. The files are new, so restart the game fully.

| # | Do | You should see | Decision | Result |
| --- | --- | --- | --- | --- |
| 1256 | Open Lustre, Flights, and look at the example. Look at the icon of Lustre Postcards in the AddOn list. | The paintings of Everlook, Talrendis Point, Ratchet and Theramore are new. The icon shows a whole stone eagle. | ADR-0223 | |
| 1257 | **Flight.** Take flights to places you know well, such as Ironforge, Stormwind or Orgrimmar. Compare each picture with the real place. | The shape of the place is right: Ironforge has one gate and one steep road, Orgrimmar is a full town. Write down the name of each place that is off, and what is wrong. | ADR-0223 | |
| 1258 | **Flight.** Fly to or over Undercity or Darkshire, and The Sepulcher if you can. | The dark pictures can be read, and the joins to their bright neighbors are soft. | ADR-0223 | |

## Session 19: Finish

Do this last, after Session 27. Goal: write the SavedVariables and confirm nothing was lost.

| # | Do | Expect | From | Result |
| --- | --- | --- | --- | --- |
| 286 | `/lbug` | No Lightning Bug errors from any row above, other than the test errors you made on purpose | Run a session 7 | |
| 287 | `/reload` | Your settings are kept; no errors. The game writes `LightningBugDB` now | Run a session 7; First load 11 | |

Then tell the agent the run is done. The agent reads `LightningBugDB` through a shell glob, so the account folder name is never typed.

## Notes to report

Report these even when every row passed.

- Anything that printed in chat at login, and whether the bug and its glow ring look right (both are PNG files).
- Which sound the bug played in row 8: the buzz or the raid-warning sound.
- The exact chat lines in Sessions 3 and 4; the exact AddOn names in rows 17 and 18; whether the reload happened by itself in rows 29 and 32, and any Blizzard popup.
- How the buttons of Lightning Bug's window and its copy dialog look together; the three GitHub answers from row 164.
- Where the bug's menu opened in Sessions 21, 25 and 26, and how the icon looks in the broker display and on the minimap.
- How the AddOn-list icons look at the list's size.
- In Session 27, what each row asks you to write down, and any drop in frame rate.

## What to paste back

1. The branch and commit.
2. Pass or fail per row number, with a few words on anything odd. "Not run" and why for rows you skipped.
3. Your notes from "Notes to report".
4. The screenshots, named by row number.

## Steps left out

| Source step | Why | Where it went |
| --- | --- | --- |
| First load 1 | The same as the first rows of Session 27 | Row 339 |
| First load 11 | The generic closing `/reload` | Row 287 |
