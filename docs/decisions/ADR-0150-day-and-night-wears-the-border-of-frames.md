# ADR-0150: Day and Night wears the border of the player's frames

- **Status:** Accepted; how the arch, the low arc and the ring wear the border is amended by [ADR-0164](ADR-0164-day-and-night-borders-follow-its-shape.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (the borders of frames instead of the rims, or a place on the Borders page); agent (what each shape does, the ring; reversible, open to the owner's veto)
- **Related:** amends [ADR-0143](ADR-0143-day-and-night-is-a-part-of-its-own.md) (the rims, the masks); [ADR-0147](ADR-0147-borders-as-wide-as-their-box-allows-and-on-action-buttons.md); [the plan](../plan/day-arc.md)

## Context

The owner on Day and Night: "LOVE this, but I don't love the rims. Can we simply have the widget inherit the borders set for frames already? Or provide a way to set them on our Borders page?" The rims were drawn wires in gold, silver and so on, and matched nothing else on the screen.

## Decision

- **Both.** Day and Night looks like the player's frames, and is a place of its own on the Borders page, "Day and Night", which follows Frames until a style is picked.
- **The arch, the low arc and the line stand in a rectangular frame.** It is a real border of DaylightUI's, so every style, finish, glow and width works. The scene fills the rectangle. The sun still goes in an arc.
- **The ring gets two thin round borders in the border's color**, one at each edge, with the same outline, light and width rule. A style's own shapes (gems, turned metal, tube) are rectangular and do not show on it.
- **The rims are gone.** A saved `dayArc.rim` stays in the settings and does nothing.
- **Without a sky there is no border:** only the sun or moon.
- **The line is a little higher** (a twelfth of its width, before a sixteenth), so that sky is left between its borders. The way of the sun in the low arc is a little flatter, so that the border does not cut it at noon.

## Consequences

- Whoever had a rim sees the border of frames after the update.
- Seven textures go and two come (a disc and a hole).
- Also in the example and on the tiles the border is the real one, a little thinner because they are smaller.

## Alternatives considered

- **The player's portrait ring round the ring:** those are drawn for a portrait and get thicker with their size. Round a ring of 200 they would cover most of the sky.
- **Our styles bent to an arch:** each style, finish and gem would need art for each shape.
