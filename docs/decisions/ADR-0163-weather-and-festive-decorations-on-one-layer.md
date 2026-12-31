# ADR-0163: Weather and festive decorations on one layer over the frames

- **Status:** Accepted; which frames, and how lights are drawn, is amended by [ADR-0168](ADR-0168-weather-and-festive-find-frames-by-their-border.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (both features); agent (which frames, defaults, dates; reversible, open to the owner's veto)
- **Related:** [the plan](../plan/lustre.md), [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md) (combat and secret values), [ADR-0051](ADR-0051-sources-policy-rows-for-the-media-references.md)

## Context

The owner wants the weather of the zone on the frames, and decorations for the holidays. Both hang art on the same frames.

## Decision

1. **One shared layer, `FrameArt/`,** knows each frame's size, shape and free edges, and takes art off again. `Weather/` and `Festive/` are art and rules on top. Nothing that is not ours is moved, shown or changed.
2. **Both are off at first.** Nameplates, tooltips and bag slots are off even then, because they are many. The game's own windows and the locked buff buttons are never dressed.
3. **Names come before art.** The edge under a name tab stays bare. Button shapes without fitting art get none.
4. **Weather:** snow, rain and sand, settling in about 75 seconds and going indoors. In a fight it is fainter and nothing falls, by choice also hidden or as always. The game tells nothing about fog, wind or heat, so there is none.
5. **The weather's intensity is not trusted,** because its scale is unknown. A wrong guess can never show nothing or too much. `/dui weather` writes the raw values.
6. **Eight holidays.** The game's calendar comes first: a known number near our dates, the English title, or dates that fit exactly one holiday. Else Lustre's own dates decide, and the page says which. `/dui festive` lists the calendar's holidays, never what players planned.
7. **Snow lies behind the garland** when both are on.

## Consequences

- The numbers of the holidays on Forever and the scale of the weather have to be read in the game.
- Our own dates can be a few days off the game's. They count only where the calendar is silent. Checked against [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Holiday): the Lunar Festival of 2026 began two weeks before the new moon, so a number is trusted up to 16 days away.
- Many decorated frames cost frame rate. How much is not measured.
- Two fields of DaylightUI (`frame.tab`, `portrait.bare`) are internals. Without them the art covers a name tab, without an error.
