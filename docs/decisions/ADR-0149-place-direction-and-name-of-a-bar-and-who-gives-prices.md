# ADR-0149: A bar's place, direction and name are three settings, and the player may pick the helper AddOn

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (any bar horizontal or vertical, five places with Free, no edge in the name, names by the player, a choice of the AddOn for prices); agent (the details marked "ours", reversible)
- **Related:** amends [ADR-0137](ADR-0137-how-the-info-bar-is-laid-out.md) (edge and direction) and [ADR-0140](ADR-0140-helper-addons-fill-what-the-game-does-not-tell.md) (who is asked); [ADR-0141](ADR-0141-realistic-looks-for-the-info-bar.md); [the plan](../plan/info-bar.md)

## Context

After the test in the game the owner had two points.

- One setting, the edge, said where a bar is and which way it runs, and the edge was part of its name: "Bar 1 (bottom)".
- The page said "Used" at DaylightUI for the prices, while the owner had chosen Auctionator. The order was fixed in our code. It read no setting of any AddOn.

Two settings can say "Auctionator" there. DaylightUI has "Profit prices from" on its Professions page. It is about the profit of recipes only: the prices its Auction House module gives to others always come from its own scans, and that module has no choice of a source. Glowey's Recipes has a choice of its own, which its answers follow.

## Decision

### Bars

- **Place:** Top, Bottom, Left, Right or Free. **Direction:** Horizontal or Vertical. Left and Right start vertical, the others horizontal. A direction the player picked against that stays when the place changes (ours).
- **A bar that turns gets a thickness that fits:** 24 flat, 64 upright (ours, as before).
- **Bars on one edge lie on each other** in their order. One turned against its edge counts with its whole length (ours).
- **Length:** "the whole edge" means nothing on a free bar or one turned against its edge. Those have a length of their own, at first as long as the items (ours).
- **Free** is moved in DaylightUI's unlock mode. Picked on the page, the bar stays where it is. A bar dragged off its edge becomes Free by itself, and so does one that was dragged away before this change. Sliding a bar along its edge keeps the edge (ours).
- **A bar with an edge stands on it.** When a new thickness or another bar would leave a slid bar off its place, it goes back to the middle of its edge and keeps its size (ours).
- **Only the bar the player drags becomes Free.** Others that move because of it, or because of a setting, keep their place. In unlock mode they go back to their edge when it is locked. A place picked in a fight is taken after it (ours).
- **Room for DaylightUI's frames is made at the bottom only.** DaylightUI has no call for the other edges. The page says so. An upright bar at the bottom makes no room, or the action bars would go up by its whole length (ours).
- **Names:** "Bar 1" to "Bar 4" until the player types another, at most 24 letters. Color, picture and link codes are taken out when it is saved and when it is read. DaylightUI shows "Info Bar 1", or "Info Bar: " and the name, because its action bars have numbers too (ours).
- **Looks:** each suits both directions. An upright strip is turned with texture coordinates, never stretched. There are no separators (ADR-0141).

### Helper AddOns

- **"Prices from":** Automatic, or one of the AddOns that are on. The same choice appears for any kind of data with more than one AddOn.
- **Automatic** follows "Profit prices from" of DaylightUI when it says Auctionator and Auctionator is on. Else it is the first in the order of ADR-0140.
- **A picked AddOn that is not on** stays picked, and Automatic stands in for it.
- **The list says who is used and why.** Answers are still never mixed.

## Consequences

- The saved `edge` moves to `place` at login, once. An old profile that comes in later is read as it was.
- The new name of a mover needs two internals of DaylightUI, `Movers.Get` and `Movers.Handle`, under a guard of its own (`ns.infoBarNameError`). Without them the name is there after a `/reload`.
- DaylightUI cannot tell a plugin whether "Daylight" was picked or is only the default of its setting. Both mean our order, with DaylightUI first.
- A free bar takes no room, also when it stands at the bottom.

## Alternatives considered

- **Read Glowey's Recipes' setting as well:** its answers follow it already, so the player picks Glowey's Recipes and gets that AddOn's prices.
- **Ask for another AddOn's price where the first has none:** more prices, but nobody could tell where the sum comes from.
- **A bar dragged away keeps its edge,** as before: the page would name a place where the bar is not.
- **Making room at the other edges ourselves:** we would have to move DaylightUI's frames, some of them protected.
