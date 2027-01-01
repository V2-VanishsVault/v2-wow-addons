# ADR-0198: One window for the welcome, the news and the overlaps

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (a welcome in short pages, news in the same form, a question about overlaps in our own style, a way to try each feature, no news for small fixes, screenshots only in the welcome, quiet after "Not now"); agent (one window of our own, how the AddOns share it, when it shows; reversible)
- **Related:** amends [ADR-0124](ADR-0124-a-question-which-plugin-to-use.md), [ADR-0128](ADR-0128-an-overview-page-with-the-mascot.md), ADR-0022, ADR-0092, ADR-0117. Plan: [welcome-and-overlaps.md](../plan/welcome-and-overlaps.md)

## Context

The owner wants a window that greets a player when one of our AddOns first loads, with two or three features on each page, and the same form for what is new after an update. A question about features that overlap with other AddOns should come in our own style.

DaylightUI lets a plugin add pages to its setup guide (`me.AddInstaller`). That window dims the screen, takes the mouse, closes one plugin at a time, and is not there for Lightning Bug alone.

## Decision

1. **One window of our own** for all four AddOns: a welcome, the news, and the overlaps as its last page. Several new AddOns are chapters in it.
2. **Each AddOn ships the same generated file**, registered with LibStub. The newest copy leads. No new global.
3. **The player can leave at any time.** It waits for a quiet moment, and never opens in a fight or over another window.
4. **Each feature has one sentence and a switch or a button to its settings.**
5. **Screenshots only in the welcome.** They rarely change. News pages add no pictures to the AddOns.
6. **News only for what is worth a look,** never for a pure fix, and the player can turn it off.
7. **Overlaps:** nothing changes before the click, each answer can be changed later, and the old values come back.
8. **"Not now" keeps the window closed.** It does not open by itself again for the same overlap. One line in chat at each login says that a choice is open, until the player has made it. A new overlap is asked about once.

## Consequences

- It must be in the first release. Later, some players who already have the AddOns would be greeted as new.
- The owner takes 27 screenshots. None may show a name or chat.
- This changes one part of ADR-0124: Guide Tandem no longer opens its question again at each login.

## Alternatives considered

- **DaylightUI's setup guide.** See above.
- **A window for each AddOn.** Four windows for a player who installs all.
- **Pictures in the news.** Each release would make the download larger.
