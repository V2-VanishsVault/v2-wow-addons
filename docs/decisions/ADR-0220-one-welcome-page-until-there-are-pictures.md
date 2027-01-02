# ADR-0220: One welcome page until there are pictures, and screenshots on the Overview

- **Status:** Superseded by [ADR-0221](ADR-0221-a-tour-instead-of-welcome-pages.md)
- **Date:** 2027-01-01
- **Decided by:** Owner (screenshots on both, or else one page with the buttons), agent (how)
- **Related:** [ADR-0128](ADR-0128-an-overview-page-with-the-mascot.md), whose "no other picture in the game" it takes back, [ADR-0198](ADR-0198-one-window-for-welcome-news-and-overlaps.md) and [ADR-0205](ADR-0205-the-welcome-window-as-built.md), whose pages of the welcome it changes, [the plan](../plan/welcome-and-overlaps.md)

## Context

The welcome had a cover and pages of two or three features, made for a picture beside each. No picture exists yet, so the pages were mostly empty. The owner saw them and called them barren. The Overview page had only words, in one long list. Flights and the thank-you card were on neither.

## Decision

- While any feature of an AddOn's welcome has no picture, that welcome is **one page**: the mascot, the first words, and every feature two side by side with its switch or button. Once all of them have one, the cover and the pages with pictures come back by themselves. The window looks at the words it is given, so nobody has to switch anything.
- The Overview page shows each feature in a cell, two side by side, with its picture above the words once there is one. Lightning Bug's "About" has three side by side, because its window is fixed in height.
- Both use the same files, `Media/welcome/<picture>.blp`. The Overview names three that the welcome does not: `lustre-circles`, `lbug-performance` and `lbug-globals`.
- New on both: Flights in Lustre, with a switch, and the thank-you card in Sundry. The card has three ways to answer, each with a switch of its own, so its button opens the settings.
- A release needs every picture of both, looked at for names.

## Consequences

- 32 pictures in all, 67 KB each. Lustre may have 17, Sundry 6, Lightning Bug 5, Guide Tandem 4.
- With one picture missing, the welcome shows none. Half the pages with pictures and half without would look broken.
- Lustre's one page has to be scrolled.

## Alternatives considered

- Our own drawings in place of screenshots: refused. They would show something that the game does not, and they would be thrown away later.
