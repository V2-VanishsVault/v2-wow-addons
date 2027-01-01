# ADR-0218: Icons on objects, a gold ! for quests, and plain words about 3D

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wishes), agent (how)
- **Related:** [ADR-0216](ADR-0216-the-tooltip-look-in-pieces.md), which it adds to, [ADR-0217](ADR-0217-presets-hold-the-tooltip-look.md), [the plan](../plan/lustre-tooltips.md)

## Context

The owner saw three things on the Tooltips page. With the 3D portrait on, the example of a creature showed none. Tooltips of objects looked bare beside those of items. Those of quests should be fancier, with a gold ! in the background.

## Decision

- **3D on a made-up creature:** it can't be shown, because the game loads a 3D figure only for somebody who is there. The icon in the example says "3D in game", and the line below the example says why.
- **Icon on objects,** on at first: an icon at the top left, as on an item. The game has no picture for an object and tells none. So the icon goes by the skill that the tooltip names: herbalism, mining, fishing or lockpicking. All else has a gear.
- **Large icon on items and spells** holds for objects too, and stays off at first.
- **Gold ! behind quests,** on at first: on an object, an item or a creature that counts for a quest of the player's. Our own drawing. A portrait behind the text comes first. An object of a quest also gets a golden edge round its icon.
- What a tooltip is about comes from the game's own marks on its lines, never from guessing at words.

## Consequences

- A tooltip that the map or an AddOn such as Questie writes as plain text has no marks, so it gets no !.
- A chest that needs no skill, a mailbox and a campfire all have the gear.
- The names of the skills come from the game in the player's language. Where it does not tell one, the gear stands in.
