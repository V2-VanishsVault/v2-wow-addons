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
| Copy to the clipboard with one click | **Not known, assume no** | `CopyToClipboard` is meant for Blizzard's own code. We select the text; the player presses the keys ([ADR-0096](../decisions/ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md)) |
| Divide and Conquer (AddOn bisect) | **Risky until tested** | Each step needs a reload of the interface. Whether AddOn code may start one on Forever is not tested |

## Now: the in-game test

Everything is checked with the headless tests only, unless the work log says otherwise. The game has the last word.

- [ ] Lustre: [lustre-quick-test.md](../lustre-quick-test.md).
- [ ] Guide Tandem: [guide-tandem-quick-test.md](../guide-tandem-quick-test.md). Each guide AddOn its store page names must have been tried.
- [ ] Lightning Bug: the open rows of [the test run](../agents/in-game-test-run.md).
- [ ] Fix what the test finds, and go through it again.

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

Our own info bar in place of DaylightUI's Data bar, as a page of Lustre with **one Enable switch**, off at the start ([ADR-0112](../decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md), [research 32](../research/32-info-bars.md)). It waits for the owner's list of what goes on the bar.

- [ ] The owner sends the list.
- [ ] A plan for the blocks and the page, then the build.

## Later

- **Announcer**, a plugin of its own for DaylightUI ([lustre.md](lustre.md)). Not started.
- **Lightning Bug: time and memory.** What each AddOn costs, from the game's own `C_AddOnProfiler`: recent and peak time, slow frames, memory while the window is open.
- **Lightning Bug: Divide and Conquer**, only if a test shows that a reload can be started. Turn off half of the AddOns, see if the problem stays, go on with the right half; put everything back at the end.
- **Player pages on vanishsvault.com/learn** ([ADR-0036](../decisions/ADR-0036-player-and-developer-documentation-on-vanishsvault-com-learn.md)).

## Open questions for the owner

| Question | For |
| --- | --- |
| Should the page warn about red, orange and pink in a circle's own colors too? Red also means threat in DaylightUI | Lustre |
| Rings and circles run a gradient from top to bottom, borders from left to right. Should they match? | Lustre |
| Import the errors saved by the old `!BugVault`, or start clean? | Lightning Bug |
| Alpha builds on the stores, or test versions on GitHub only? | Releases |

## Risks

| Risk | What we do about it |
| --- | --- |
| A DaylightUI update breaks a plugin | Public calls first. Every internal is checked before use and listed in an ADR. Errors reach Lightning Bug |
| A guide AddOn changes its window | All code about one guide is in one file in `Guides/`, and turns itself off when something is missing |
| Blizzard closes more combat data | We show values and never read them |
| Taint from touching other frames | The rules of ADR-0016, a review by the `taint-auditor` agent, a fight in every in-game checklist |
