# ADR-0214: A banner of our own for achievements

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wish), agent (the details)
- **Related:** [ADR-0142](ADR-0142-the-announcer-is-lustres-banners.md), [ADR-0159](ADR-0159-banners-and-scenes.md), [the plan](../plan/lustre.md)

## Context

The owner asked for banners for achievements too, such as fully exploring a zone. On Forever they are the challenges of the Legacy window. ADR-0142 says that DaylightUI decides when a banner plays and that Lustre changes only how it looks. DaylightUI has no banner for achievements, so there is nothing to restyle. The game shows a pop-up of its own at the bottom of the screen.

## Decision

- Lustre gets a banner for achievements that is wholly ours: we decide when it plays, for how long and where. ADR-0142 still holds for the banners of a level, a zone and a reputation.
- It is off until the player turns it on. While it is off it does nothing.
- It gives way to every other banner, a flight's welcome, a film and the AFK screen, and plays afterwards.
- Of several at once three get a banner, and the third counts the rest.
- While ours shows, the game's pop-up for the same challenge is see-through and takes no clicks. We never hide it or touch its animations. It keeps noticing the mouse, because one that came up under the mouse only ends once the mouse leaves.
- We do not work out ourselves whether a zone is explored. If the game has a challenge for it, that one gets the banner.

## Consequences

- We have a queue of our own to look after, and a list of what else takes the top of the screen.
- A challenge that waits for its banner shows the game's pop-up first, so it can be seen twice. None is lost.
- We lean on how the game's pop-up is built. After an update of the game it has to be looked at again.

## Alternatives considered

- **Only restyle the game's pop-up:** it stays at the bottom among the loot, and is not what the owner asked for.
- **Hide the game's pop-up, or keep the game from making it:** its end frees the place for the next one, and replacing the game's functions can block its buttons.
- **Count the explored areas ourselves:** the game gives no dependable answer to what a whole zone is.
