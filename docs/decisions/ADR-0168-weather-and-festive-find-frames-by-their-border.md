# ADR-0168: Weather and decorations find frames by their border, and the lamps go out

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (more frames, lamps that twinkle); agent (which kinds, how they are found, how the lamps are drawn; reversible, open to the owner's veto)
- **Amends:** [ADR-0163](ADR-0163-weather-and-festive-decorations-on-one-layer.md) (which frames; how lights are drawn)
- **Related:** [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md) (combat and taint), [the plan](../plan/lustre.md)

## Context

Snow and garlands were missing on meters, Mage's Table, the guide's window and Day and Night. We dressed only the frames that DaylightUI tells plugins of, and it does not tell of these. The lamps of Winter Veil did not seem to twinkle: they were painted lit, and only a faint light over them changed.

## Decision

1. **Everything that wears DaylightUI's border can be dressed.** `FrameArt/Sources.lua` looks for the borders, not for a list of AddOns, so new plugins work without us.
2. **Eight new kinds, all on:** damage and threat meters, Day and Night, the guide window, other addons in DaylightUI's style, the quest tracker, buffs and reminders, the Cooldown Manager, and timers and other DaylightUI frames. Each has its switch on both pages.
3. **No art twice.** A frame that lies in a dressed one gets nothing of its own.
4. **No edge, no art:** not on the quest list without its box, on Polestar without a background, or on Day and Night without its sky.
5. **A border that DaylightUI marks as locked or shown by the game stays bare,** such as a single buff button.
6. **Snow and garlands follow the curve** of the arch and the low arc.
7. **A light that twinkles changes itself,** never only a glow over a lit picture. The lamps are painted dark, and a second picture lights them.

## Consequences

- This leans on internals: DaylightUI's `Style.Shells`, `Style.LayoutShell`, `Style.GetShell`, `Style.GetSlant` and the keys of its movers, and Polestar's `GuideFrame.ApplyStyle`, `Minimal` and `Transparent`. Without them the frames found this way have no art.
- DaylightUI's box round the quest tracker is off at first, so the quest list stays bare until the player turns it on.
- More frames cost more frame rate. How much is still not measured.
- Our art also hangs on frames with spell buttons. We change nothing of theirs, but only a fight in the game can prove that nothing is blocked.
