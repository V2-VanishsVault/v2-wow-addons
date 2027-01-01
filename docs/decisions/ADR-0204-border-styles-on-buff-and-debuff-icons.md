# ADR-0204: Border styles on buff and debuff icons

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wish), agent (how)
- **Related:** adds to [ADR-0127](ADR-0127-borders-for-more-places.md), [ADR-0147](ADR-0147-borders-as-wide-as-their-box-allows-and-on-action-buttons.md); plan: [lustre.md](../plan/lustre.md), "Buff and debuff icons"

## Context

The owner wants the border styles on these icons too. The game makes the buttons and locks them in a fight. The line around a debuff is its dispel color: it says what can be taken off.

## Decision

- The Borders page gets the place "Buffs and debuffs". It follows Small icons until the player picks.
- It is drawn through DaylightUI's `Paint` for plugins, in `AuraBorders.lua`. For buffs we claim `edge` and `border`.
- **A debuff's line is never claimed or covered.** Our border goes around it: at most 2 pixels, and at most half the gap to the next icon.
- The thickness is the player's DaylightUI setting for these icons. Where that is 0, we draw nothing.
- No shine, glow, gems or finish: the lines are too thin for them.
- The place is not in `PLACES` of `BorderLooks.lua`, so a pick lays out no window or frame again.

## Consequences

- On the buff bar our color replaces DaylightUI's color by category. The page says so.
- Whoever already has a border style for Small icons sees it on buffs at once.
- An icon made in a fight has DaylightUI's border until the fight ends.
- An icon does not say on which frame it is. So the smallest gap of the rows that are on counts, and one tight row makes the border thinner on others too.
- The gaps, and a hook that keeps our color on unit frames, are internals of DaylightUI. An update may change them.
- Nothing was seen in the game yet. The cost in a large raid was not measured.

## Alternatives considered

- **Our color on the debuff's line.** The player could no longer see what can be dispelled.
- **A width of its own.** DaylightUI sizes the icon to fit its own line.
