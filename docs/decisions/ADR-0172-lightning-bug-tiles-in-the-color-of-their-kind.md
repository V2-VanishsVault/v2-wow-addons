# ADR-0172: The three tiles that filter have the color of their kind

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (colored edges); agent (the colors, the picked state; reversible, open to the owner's veto)
- **Amends:** [ADR-0156](ADR-0156-lightning-bugs-tiles.md) (the look of the three tiles)
- **Related:** [ADR-0105](ADR-0105-lightning-bugs-window-takes-daylightuis-look.md)

## Context

All tiles had the same gray edge, so the three that can be clicked looked like the others.

## Decision

1. **Errors has a red edge, Blocked an orange one, Warnings a gold one,** in the plain window and in DaylightUI's look. Light themes get deeper colors.
2. **Under the mouse** the edge is at full strength.
3. **A picked tile** has a thicker edge and a light wash in its own color. DaylightUI's accent is not used there any more, because it could clash with the kind's color.

## Consequences

- The colors stand in one place, `Tiles.EDGES`.
- The words on the tiles still say which kind it is, so nothing depends on color alone.
