# ADR-0142: The Announcer is a part of Lustre: its banner styles

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner
- **Related:** [ADR-0112](ADR-0112-the-info-bar-is-a-part-of-lustre.md), [the plan](../plan/lustre.md)

## Context

The plan listed the Announcer, new looks for the notices of a level, a zone and reputation, as an AddOn of its own. The owner then asked for new styles and animations for DaylightUI's banners, which are those same notices, and for its scenes. Both could not own them.

## Decision

- **There will be no Announcer AddOn.** What it was to do becomes the banner styles of Lustre. The owner never meant a second AddOn.
- DaylightUI keeps deciding when a banner plays. Lustre changes how it looks and moves.

## Consequences

- One AddOn less to version, release and explain.
- The player finds banners beside Lustre's other looks.
- The work is not started. Its place in the order is open.

## Alternatives considered

- **An AddOn of its own:** two plugins would change the same three frames, and the player would have to choose between them.
