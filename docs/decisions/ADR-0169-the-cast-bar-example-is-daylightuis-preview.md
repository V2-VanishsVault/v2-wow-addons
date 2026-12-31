# ADR-0169: The Cast Bar example is DaylightUI's own preview

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (an example that looks like the player's own frames); agent (how; reversible, open to the owner's veto)
- **Amends:** [ADR-0160](ADR-0160-the-cast-bar-page.md) (the example on its page)
- **Related:** [Cast Bar plan](../plan/cast-bar.md)

## Context

The example was drawn from plain colored boxes of fixed sizes. Nothing in it came from the player's settings.

## Decision

1. **DaylightUI draws the example,** with the code of its own previews: the player's frame, the target's frame and the cast bar, in the player's settings.
2. **It plays a cast** that repeats. With "Who interrupted you" on, every second cast is interrupted.
3. **The bar stands where it is set:** between the frames, below or above the player's frame, or on its own.
4. **These are copies.** The real frames are only asked for their size and place. Nothing hangs from them.
5. **In a narrow window** the bar gets shorter first, then everything gets smaller. Auras and the target's own cast bar are left out.
6. **If DaylightUI's parts are missing or fail,** the plain drawing comes back and the error is reported once.

## Consequences

- The example leans on internals of DaylightUI, as "Bottom" does. Look at it after its updates.
- That Lustre's borders and 3D looks show on the copied cast bar is expected, not proven.
- The names in the example are English in every language of the game.
