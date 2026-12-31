# ADR-0160: A Cast Bar page that fills the gaps, and a cast bar at the bottom of the frames

- **Status:** Accepted; the example is amended by [ADR-0169](ADR-0169-the-cast-bar-example-is-daylightuis-preview.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (features in the manner of Quartz, the choice of top or bottom); agent for the details below (reversible, open to the owner's veto)
- **Related:** [Cast Bar plan](../plan/cast-bar.md), [note 41](../research/41-cast-bars-and-quartz.md), [ADR-0103](ADR-0103-lustre-a-daylightui-plugin.md) (a plugin of DaylightUI), [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md) (combat and secret values)

## Context

The owner misses features of Quartz, a popular cast bar. DaylightUI already has most of them, some switched off at first. It places the bar between the player and target frames by their upper edge only.

## Decision

1. **Lustre adds only what DaylightUI lacks:** the rank of your spell, the target of your cast, who interrupted you, the spell icon between the frames, and the latency as a number. Each is off at first.
2. **What DaylightUI has is not built again.** The page points to its switches.
3. **Top or Bottom** is a setting of ours. Top is DaylightUI's place, untouched. For Bottom we change the anchors after DaylightUI has set them, only outside combat, with the same gap at both ends.
4. **If the function we need is missing** after an update of DaylightUI, the bar stays at the top and the page says so.
5. **Names that may be secret are shown, never read.** Nothing compares or shortens them.
6. **Everything is our own work.** Quartz is under the GPL and Lustre is All Rights Reserved, so its code stays unread.

## Consequences

- Rank, target and latency work for your own bar only: the game hides those facts of others.
- With too little room between the frames, or an error of ours, the bar goes back to the top.
- The icon between the frames covers the first stretch of the fill.
- Bottom leans on a few internals of DaylightUI, so it has to be looked at after its updates.
