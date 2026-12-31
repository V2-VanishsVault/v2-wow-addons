# ADR-0166: Spec and character are one item, with real buttons in its tooltip

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (one item, the stats in its tooltip, the two buttons); agent (the layout, Shift, how the buttons work, old layouts; reversible, open to the owner's veto)
- **Amends:** [ADR-0157](ADR-0157-the-spec-item-and-one-bar-at-a-time.md) (the tooltip and the clicks)
- **Related:** [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md) (combat and taint), [ADR-0137](ADR-0137-how-the-info-bar-is-laid-out.md), [Info Bar plan](../plan/info-bar.md)

## Context

The Info Bar had two items for one subject: Spec, and Stats and XP. The owner wants one. The game's tooltip takes no mouse and closed as soon as the pointer left the item, so nothing in it could be clicked.

## Decision

1. **One item, "Spec and character".** The bar shows the class icon and the spec, nothing else. Stats and XP is no item any more.
2. **The tooltip has** the talents, a line, Character Stats with the level and ten stats, and Experience.
3. **Holding Shift** shows what each stat does, the gear that gives it and its change this session, in place of talents and XP. All at once would not fit on the screen.
4. **Two real buttons at the bottom:** Talents and Character. The tooltip stays while the pointer moves onto it, and closes shortly after it leaves.
5. **The buttons press the game's own ones.** DaylightUI's secure button lies over ours, only outside a fight, so none of our code runs in the window that opens. In a fight a line says that they work after it.
6. **A left click on the item** still opens the talents, and a right click still changes the set.
7. **Old layouts move by themselves.** Stats and XP becomes Spec where it stood. If both were there, the one the player sees stays.

## Consequences

- XP no longer shows on the Info Bar itself through this item.
- The old item's switches for single stats do nothing now. They stay saved.
- With two talent sets the tooltip is long and can fill much of a small screen. "Tooltip: your other talent set" shortens it.
- Other items can use such buttons too (`tip:Buttons` and `tip:Rule` in `Tip.lua`).
- Not proven: that the secure button lies exactly over ours in the real tooltip.
