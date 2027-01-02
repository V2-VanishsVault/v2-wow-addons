# ADR-0221: A tour of the settings pages in place of the welcome's pages

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (a tour that can be left at any point), agent (how)
- **Related:** [ADR-0198](ADR-0198-one-window-for-welcome-news-and-overlaps.md) and [ADR-0205](ADR-0205-the-welcome-window-as-built.md), whose pages of the welcome it replaces, [ADR-0220](ADR-0220-one-welcome-page-until-there-are-pictures.md), which it supersedes, [the plan](../plan/welcome-and-overlaps.md)

## Context

The welcome described each feature on pages of its own, with a switch and a button. The owner called these pages boring and asked for a tour of the real pages, with a way to leave at any point.

## Decision

- The first login with a new AddOn shows **one small window**: the mascot, a sentence, "Show me around" and "Not now". Several new AddOns share it, in a list. Nothing else opens before a click.
- **The tour** opens one settings page after the other. A card beside the options says what the page does and what to try, and the row it means lights up. The card has Back, Next, "3 of 8", End tour and an X. Escape and closing the options end it too.
- **Eight stops at most.** The last one offers the others: "See 8 more".
- A fight, a loading screen, moving frames or a question of another AddOn hides the card until that is over. A page that does not open is left out. A reload in the middle goes on at the same stop.
- It changes no setting. The player uses the real controls.
- Lightning Bug has its tour in its own window, because it works without DaylightUI.
- `/dui lustre tour`, `/dui tandem tour`, `/dui sundry tour` and `/lbug tour` start it again. The old word `welcome` does the same.
- **The Overview page** has the mascot, "Start the tour" and the names of the features, where a click opens the page.
- **No screenshot is in an AddOn.** The pictures are for the store pages only.
- The news and the questions about overlaps stay as they were.

## Consequences

- The AddOns stay smaller: no pictures of 67 KB each.
- Flights and the thank-you card cannot be shown on demand. Their pages have an example.
- The card is our own frame. It is anchored to DaylightUI's options window, which is not protected. If that window gets another name, the tour ends at once; the pages still open.
- Where there is no room beside the options, the card lies over their lower right corner. It can be dragged.

## Alternatives considered

- Adding stops to DaylightUI's own tour: its plugin API offers no way to do that.
- All 16 pages of Lustre in one go: too long. Most players would leave before the end.
