# ADR-0174: A number that warns stands on a red badge

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the red number cannot be read); agent (the badge, where it is used; reversible, open to the owner's veto)
- **Related:** [ADR-0137](ADR-0137-how-the-info-bar-is-laid-out.md), [ADR-0141](ADR-0141-realistic-looks-for-the-info-bar.md)

## Context

The Lightning Bug item wrote its number in DaylightUI's red. The owner: "It's nearly impossible to read." Thin red letters lie straight on the bar, which can be wood, leather or stone.

## Decision

- **A text in the color "BAD" is white on a solid red badge,** on every item: Lightning Bug, durability, full bags, a very low frame rate and a very slow connection. The contrast is 6.2 to 1, whatever the bar looks like.
- **Yellow and green stay colored letters.** They are light enough, and a badge for each would make the bar restless.
- **The badge is three plain boxes,** which gives small rounded corners without a picture.

## Consequences

- An item gets 10 units wider while it warns.
- A value the game keeps secret stays in colored letters, because it cannot be measured.
