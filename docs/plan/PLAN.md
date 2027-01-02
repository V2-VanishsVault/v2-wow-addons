# Plan

What comes next for Lustre, Guide Tandem and Lightning Bug. The goals are in [BRIEF.md](BRIEF.md), the decisions in [`../decisions/`](../decisions/README.md), and where the work stands in [WORKLOG.md](../WORKLOG.md). When an item is done, tick it here and log it there.

Details: [Lustre's build plan](lustre.md), [the Overview and store pages](overview-pages.md).

## What is and is not doable

Read this first; it sets expectations for everything below.

| Wish | Verdict | Why |
| --- | --- | --- |
| Give DaylightUI's windows, bars and portraits other looks | **Mostly** | Through its public plugin API, and a few guarded internals listed in the ADRs. An update of DaylightUI can change those ([ADR-0103](../decisions/ADR-0103-lustre-a-daylightui-plugin.md)) |
| Any gradient, blur or shader | **Partly** | The game blends two colors along one axis. More colors take several textures side by side. There is no blur and no shader ([research 08](../research/08-wow-rendering-capabilities.md)) |
| Change protected frames in a fight | **Not doable** | Combat lockdown. The change waits until the fight ends ([ADR-0016](../decisions/ADR-0016-combat-taint-and-secret-value-rules.md)) |
| Logic on health, auras, cooldowns or the combat log | **Not doable** | Secret values, and a combat log that is closed to AddOns ([ADR-0016](../decisions/ADR-0016-combat-taint-and-secret-value-rules.md)) |
| Raw Lua typed in by a player | **Rejected** | Functions and named commands instead ([ADR-0008](../decisions/ADR-0008-actions-are-functions-and-named-commands.md)) |
| Catch errors from any AddOn | **Partly** | Uncaught errors only, not those inside another AddOn's `pcall`. While BugGrabber is on, no other AddOn can catch errors, so Lightning Bug offers to turn it off ([ADR-0022](../decisions/ADR-0022-lightning-bug-replaces-buggrabber.md)) |
| Report an error to its AddOn's author for the player | **Partly** | A filled-in GitHub link the player copies and submits, when the AddOn names its repository. An AddOn cannot send it: the game gives it no network, browser or clipboard ([ADR-0055](../decisions/ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md)) |
| Copy to the clipboard with one click | **Not known, assume no** | `CopyToClipboard` is meant for Blizzard's own code. We select the text; the player presses the keys ([ADR-0096](../decisions/ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md)) |
| Divide and Conquer (AddOn bisect) | **Risky until tested** | Each step needs a reload of the interface. Whether AddOn code may start one on Forever is not tested |

## Now: the in-game test

Everything is checked with the headless tests only, unless the work log says otherwise. The game has the last word.

- [x] Lustre: [lustre-quick-test.md](../lustre-quick-test.md).
- [x] Guide Tandem: [guide-tandem-quick-test.md](../guide-tandem-quick-test.md). Each guide AddOn its store page names must have been tried.
- [x] Lightning Bug: the open rows of [the test run](../agents/in-game-test-run.md).
- [x] The owner played with the second 13 points: "Everything else looks fantastic!" (2026-12-31).
- [ ] What the owner found then, rows 839 to 853 (ADR-0175 to ADR-0180).
- [ ] Fix what the test finds, and go through it again.

## Before the first release: the features

Owner, 2026-12-31 ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)). Each has a plan first; what only the game can show is tried there first.

- [ ] Tooltips: our look on DaylightUI's rich card, with a picture for each class ([lustre-tooltips.md](lustre-tooltips.md)). Page built, class circles stand in; the nine pictures are open (ADR-0188).
- [ ] The cast bar by school, with moving decorations ([cast-schools.md](cast-schools.md)).
- [ ] Presets: whole looks with one click ([presets.md](presets.md)). Built, with Full presets that hold the layout (ADR-0187, ADR-0208, ADR-0210). Not seen in the game.
- [ ] New shapes for unit frames ([unit-shapes.md](unit-shapes.md)). Built for unit frames and cast bars, the probe is answered, not seen in the game (ADR-0209). Lustre's own borders follow them (ADR-0211).
- [ ] Combat text with spell icons and new animations ([combat-text.md](combat-text.md)). On you: built. On the target: waits for the probe (ADR-0189).
- [ ] The Info Bar SDK, for items of other AddOns ([info-bar-sdk.md](info-bar-sdk.md)). Built; three questions for the owner (ADR-0190).
- [ ] The AddOn of small helpers ([helpers-addon.md](helpers-addon.md)). It is Sundry (ADR-0183). Five helpers built (ADR-0194, ADR-0206); three wait for the probe. The riding set moved to a later AddOn for the wardrobe ([wardrobe-addon.md](wardrobe-addon.md), ADR-0222).
- [ ] Lightning Bug's bigger window: tabs, search, pages, graphs, reports to authors ([lightning-bug.md](lightning-bug.md)). Pages, tabs, search, Pin and Ignore are built (ADR-0191). The owner's wishes are under "Lightning Bug: the details" below.
- [ ] One window for the welcome, the news and the overlaps ([welcome-and-overlaps.md](welcome-and-overlaps.md)). Built, not seen in the game (ADR-0198, ADR-0205). The 27 pictures are open.
- [ ] Arrows in two more layouts, Ring and Pill ([lustre.md](lustre.md), "Two more layouts"). Owner, 2026-12-31. Built, not seen in the game (ADR-0203).
- [ ] Border styles on the icons of buffs and debuffs ([lustre.md](lustre.md), "Buff and debuff icons"). Owner, 2026-12-31. Built, not seen in the game (ADR-0204).
- [ ] A thank-you when somebody buffs you, in Sundry ([helpers-addon.md](helpers-addon.md), "Thanks for a buff"). Owner, 2026-12-31. Built, not seen in the game (ADR-0206).
- [ ] Flights with pictures of the places, and a postcard on landing ([flights.md](flights.md)). Steps 1 to 9 built, not seen in the game (ADR-0199): 58 pictures, painted again after looking at the places (ADR-0223), are in the pack Lustre Postcards. Left: the owner looks at them, and the other five styles.

## Then: the store pages

- [ ] The owner reads the Overview pages in the game and says what to change.
- [ ] The owner takes the pictures and clips; we crop and place them ([list](overview-pages.md)).
- [ ] The release set-up on GitHub: the app, the variable and the secret, the branch rules ([RELEASING.md](../RELEASING.md)).
- [ ] The owner reserves the names on CurseForge and Wago and makes the projects.
- [ ] First releases, 0.1.0 of each AddOn. Then the uploads to the stores.

Before a release of Lightning Bug, the owner decides on two license questions:

- LibDataBroker states no license ([ADR-0028](../decisions/ADR-0028-embed-libsharedmedia-callbackhandler-and-libdatabroker.md)).
- LibDBIcon states two that disagree ([ADR-0091](../decisions/ADR-0091-embed-libdbicon-for-the-minimap-button.md)). Asking its author would settle it.

## Next: the Info Bar, inside Lustre

Our own info bar in place of DaylightUI's Data bar, as a page of Lustre with **one Enable switch**, off at the start ([ADR-0112](../decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md), [research 32](../research/32-info-bars.md)). Brief and design: [info-bar.md](info-bar.md).

- [x] The owner sends the list.
- [x] A plan for the blocks and the page, then the build.
- [x] The owner tests it in the game (rows 642 to 677 of [the test run](../agents/in-game-test-run.md)).
- [x] Day and Night: the Clock's line as a part of its own, with the sun on an arc ([day-arc.md](day-arc.md), [ADR-0143](../decisions/ADR-0143-day-and-night-is-a-part-of-its-own.md)).
- [x] The owner tests Day and Night in the game (rows 678 to 687).
- [x] Lightning Bug: a row of tiles across the top, and tiles for the picked problem ([lightning-bug.md](lightning-bug.md), ADR-0156). Owner, 2026-12-30. Not seen in the game yet.
- [x] Info Bar item **Party XP**: an XP icon and the label "Party XP". The tooltip has a row for each group member with name, level, a progress bar and the percent done or left (a setting). Sources in order: the game, XP shared by other Lustre users, Polestar's shared XP if it can be read safely. Without any: the level and "XP not shared". Sharing has a switch. Owner, 2026-12-30.
- [x] Info Bar item **Spec**, now with the character's stats and XP in its tooltip (ADR-0166): the class icon with the current spec's name. Forever has no fixed specs, so the talent tree with the most points stands for one. The tooltip lists the points in each tree and both talent sets where the character has two. A click opens the talents. Read from the game, no other AddOn needed. Owner, 2026-12-30.
- [x] Info Bar item **Activity**: what guild members and friends did (owner, 2026-12-30, after seeing the store page of Guild & Friends Activity by Foofi, All Rights Reserved: ideas only). The label shows how much is new. The tooltip lists the last entries with their age. A click opens a history window with Today and a page for each person. A right-click on a person: whisper, invite, mute. Options, off by default: lines in the chat, and a small card with a "Say grats" button. It is a click of the player that sends the message, never the AddOn alone.
  - Read from the game: level-ups, joins and leaves (from the guild's list). To be tried in the game: the guild news and achievements.
  - Only from members who share it with Lustre: quests, rare loot, crafted items, boss kills and cleared dungeons. Sharing is a switch, off until the player turns it on.
  - In dungeons, raids, boss fights and PvP matches the game hides the guild's list from AddOns: the item keeps what it had and says so.
  - Party XP and Activity use one shared message channel of Lustre, with a version and a limit on how often it sends.
- [x] **Cursor**: animations around the cursor without a ring, trails with an opacity slider, and a ring of our own in place of DaylightUI's ([cursor.md](cursor.md), ADR-0155). Not seen in the game yet.
- [x] The owner's 13 points of 2026-12-30, built and read twice (ADR-0146 to ADR-0151). Not seen in the game yet.
- [x] The owner's second 13 points of 2026-12-30, from playing (ADR-0164 to ADR-0173). Not seen in the game yet: rows 805 to 837 of [the test run](../agents/in-game-test-run.md).
- [x] A circle for each talent tree: 17 new ones in an optional AddOn, Lustre Circles, and "Follow my talents" (ADR-0161). Not approved by the owner yet ([lustre-spec-circles.md](lustre-spec-circles.md), [lustre-packs.md](lustre-packs.md)).
- [x] Banners and Scenes, with photoreal scenes ([lustre.md](lustre.md), ADR-0159, ADR-0167). Not seen in the game yet.
- [ ] The words of the Overview and store pages do not name the Cursor page, Banners and Scenes, the photoreal scenes, the Cast Bar page, weather, festive decorations or the new items yet. Do it before the first release.
- [x] Fourteen realistic gray bar textures (ADR-0162). Not seen in the game yet.
- [x] Weather and festive decorations on the frames (ADR-0163). Not seen in the game yet. Then: the real numbers from `/dui weather` and `/dui festive`.
- [ ] When Lustre Circles is released: set `out = true` in `addons/Lustre/Packs.lua`. Before that, the owner adds the check "LustreCircles CI" to the branch rules.
- [ ] The same for Lustre Postcards: `out = true` of `postcards`, and the check "LustrePostcards CI".
- [x] Cast Bar page (not seen in the game yet): top or bottom between the frames, spell rank, target, interrupter, icon, latency ([cast-bar.md](cast-bar.md), ADR-0160). Owner, 2026-12-30.

## Lightning Bug: the details

The owner's wishes for the bigger window, which is part of the first release.

- **Lightning Bug: performance as graphs** (owner, 2026-12-29). Only what AddOns cost, not the game's own frame rate or ping: those belong to the Info Bar.
  - For each AddOn: time per frame now, recent, peak, slow frames, and memory. A graph over time for one AddOn or a few side by side, and a list of the most expensive. Processor time comes from the game's own `C_AddOnProfiler`.
  - Memory comes from `UpdateAddOnMemoryUsage`, which is itself slow: read it only while the window is open, seldom, and not in combat.
  - The game keeps no history. A graph starts when we start to record, so we decide how long to keep it and what recording may cost.
- **Lightning Bug: report to any AddOn's author** (owner, 2026-12-29). Today Report works for our own AddOns only ([ADR-0055](../decisions/ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md)); this needs an ADR that changes that.
  - Find the author's contact in the AddOn's `.toc` file with `C_AddOns.GetAddOnMetadata`: `X-Github`, `X-Website`, `X-Curse-Project-ID`, `X-Wago-ID`, `X-Discord`, `X-eMail`. A GitHub repository comes first, because an issue can be opened there.
  - Seen on the owner's computer (2026-12-29): 20 `.toc` lines give a GitHub address, 37 a CurseForge project. Some AddOns are made of several folders, so the number of AddOns is lower. Others give nothing.
  - **An AddOn cannot send anything.** The game gives AddOns no network, browser or clipboard. The nearest is what Report does now: a link with the issue filled in, which the player copies, opens and submits.
  - **No companion program on the computer** (owner, 2026-12-29).
  - **Copy opens a dialog** (owner, 2026-12-29) that says how to use what was copied and where to paste it, from the author's contact details: a GitHub issue, a Discord server, a CurseForge or Wago page, a website or an email address. Many authors give support on Discord, so it is a place of its own. Each address can be copied too, because an AddOn cannot open it. Without any contact the dialog says so and gives general help.
  - Discord has a limit on the length of a message (2,000 characters without a subscription; check it when building), so the dialog offers a short version for it.
  - **Support details from the authors themselves** (owner, 2026-12-29: `.toc` fields, not an SDK): a few documented fields in an AddOn's `.toc` file, not a library to put in. They need no code, load nothing, and still work when the AddOn breaks while it loads, which is when they matter most. For example `X-LightningBug-Report` (where to report), `X-LightningBug-Discord` and `X-LightningBug-Note` (what the author wants to know). They win over the common fields above, which stay as the fallback. Names not final.
  - A second step, only if authors ask for it: a small optional call that adds an AddOn's own details to a report, such as its settings. The author's code would run while an error is handled, so it needs a time and length limit, and the player must see the text before it is copied.
  - To settle first: only a GitHub issue can be filled in by link, and another author's form has fields we do not know, so title and text only; not every repository takes issues; authors should not get the same report many times; names stay removed; an error is sometimes blamed on the wrong AddOn, so the player confirms.
- **Lightning Bug: Divide and Conquer**, only if a test shows that a reload can be started. Turn off half of the AddOns, see if the problem stays, go on with the right half; put everything back at the end.

## Later

- [ ] LibForeverSpells, a spell library that any developer can add ([spell-library.md](spell-library.md)). MIT (ADR-0185). After the first release.
- **Player pages on vanishsvault.com/learn** ([ADR-0036](../decisions/ADR-0036-player-and-developer-documentation-on-vanishsvault-com-learn.md)).

## Open questions for the owner

None. The last ones were settled on 2026-12-30 ([ADR-0154](../decisions/ADR-0154-tested-and-decided-up-to-2026-12-30.md)).

## Risks

| Risk | What we do about it |
| --- | --- |
| A DaylightUI update breaks a plugin | Public calls first. Every internal is checked before use and listed in an ADR. Errors reach Lightning Bug |
| A guide AddOn changes its window | All code about one guide is in one file in `Guides/`, and turns itself off when something is missing |
| Blizzard closes more combat data | We show values and never read them |
| Taint from touching other frames | The rules of ADR-0016, a review by the `taint-auditor` agent, a fight in every in-game checklist |
