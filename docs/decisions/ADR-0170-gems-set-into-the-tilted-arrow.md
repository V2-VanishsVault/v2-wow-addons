# ADR-0170: The gem is set into the tilted arrow

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (a gem that sits in the arrow); agent (the setting, the pictures, the budget; reversible, open to the owner's veto)
- **Amends:** [ADR-0126](ADR-0126-arrows-that-show-the-way-lie-tilted.md) (the raised inset), [ADR-0113](ADR-0113-arrows-in-lustre.md) (the pictures), [ADR-0162](ADR-0162-realistic-gray-bar-textures.md) (the texture budget)
- **Related:** [ADR-0164](ADR-0164-day-and-night-borders-follow-its-shape.md) (the other new textures)

## Context

The gem was a body of its own on top of the arrow's peak, bent over its slopes. The owner found that it looked stuck on.

## Decision

1. **The stone lies level in a round metal setting,** cut into the arrow, with a rim, a dark wall and a shadow on the stone.
2. **The setting does not turn,** so its light stays at the upper left. The stone turns and gets flatter with the arrow.
3. **All gem shapes share the round setting** when tilted. The hole drawn for each shape would show beside it.
4. **The arrow seen from above is unchanged.**
5. **Ten new pictures:** six cut stones, a setting for each set, and a soft spot. `tools/lustre-arrows/build.ts` draws them, and they are pinned by hash.
6. **The texture budget rises from 7.73 to 7.82 MiB,** for these and for the bent borders of Day and Night (ADR-0164).

## Consequences

- `STONES` in `ArrowTilt.lua` holds the size of each stone. A new gem shape needs an entry there and a cut picture.
- `tools/lustre-arrows/tilt.ts` runs the AddOn's own Lua, so its drawing no longer has numbers of its own.
- Nearly all of the budget is used. The next texture needs a higher one.
