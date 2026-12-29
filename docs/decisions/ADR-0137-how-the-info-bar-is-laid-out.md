# ADR-0137: Up to four bars, five sections each, and items that are moved by hand

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (bars, widths, sections, items, icons or labels, prompts, both ways to order, the lock, tooltips, looks, the Currency and Lightning Bug items); agent (the details marked "ours", reversible)
- **Related:** ADR-0112, ADR-0138, [the plan](../plan/info-bar.md), [research 35](../research/35-info-bar-data.md)

## Context

ADR-0112 put the Info Bar inside Lustre and left open what goes on it. The owner has now sent the list.

## Decision

- **Up to four bars,** horizontal or vertical. The width fits the contents, is fixed, or is the whole edge.
- **Five sections on each bar.** Each can be turned off. Items of a section that is turned off are kept and come back with it (ours).
- **An item stands in one place at a time** (ours): adding it asks for the bar and the section, each only when there is a choice.
- **Two ways to order:** a list with handles on the page, with up and down buttons beside them (ours, for who cannot drag), and dragging on the bar. Right-click and drag always moves. Left-click and drag moves unless positions are locked. A click without a drag is the item's own action.
- **Each item shows an icon or a label.** Icons are one color, drawn by us, or full color, the game's own by reference. Where the game has none that we could confirm (anvil, frames per second, ping, memory, stats, speed, sun, moon) we draw the color one too.
- **A new bar follows DaylightUI.** Rock, metal, wood, glass and the nine class looks are picked for each bar and drawn by us.
- **Gold is the Currency item.** Its tooltip lists every currency of the game version, with icon, name and amount, also those at zero, and the marks and tokens that are items in the bags.
- **Lightning Bug is an item.** Lustre reads the one object Lightning Bug already publishes for displays, by its name, when it is there. This narrows "No LibDataBroker" of ADR-0112: Lustre still ships no copy and reads no other object.
- **Room at the screen's edge** is made at the bottom only. DaylightUI has nothing for the other edges, so a bar there lies over what is there.

## Consequences

- Settings are saved in DaylightUI's profile. Lists start empty there and are filled once by code, because DaylightUI takes default values out of saved lists.
- Gold history belongs to characters, not profiles, so Lustre gets a saved variable of its own.
- In combat the game may hide character stats and speed from AddOns. Such a value is shown alone or stands still, dimmed.
- The game does not say why money changed. What we cannot tell is counted as "Other".

## Alternatives considered

- **The same item on several bars:** makes "move" and the settings of an item unclear.
- **Order by number or dropdown,** as other bars have it: slower than dragging, and the owner asked for dragging.
- **A list of other AddOns' LibDataBroker objects:** ADR-0112 says why not.
