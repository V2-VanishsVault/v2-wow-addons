# ADR-0194: Sundry as built, with five helpers

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Agent (details of ADR-0145 and ADR-0183; reversible, open to the owner's veto)
- **Related:** [ADR-0145](ADR-0145-the-helpers-addon-repeats-nothing.md), [ADR-0183](ADR-0183-the-helpers-addon-is-sundry.md), [the plan](../plan/helpers-addon.md), [research 43](../research/43-answers-of-the-probe-addon.md)

## Context

Eight helpers are planned. Five need no answer from the game before they are built.

## Decision

- **Built:** Macros that keep up, Riding set, Invite by whisper, Trade log and Picture at each level. Each is off at the start.
- **One register.** A helper is a file that calls `ns.Helper`. Its switch, card, events and timers come from there, and stop with it. A helper with an error stops alone.
- **Macros:** only ones Sundry made and the player did not change are written. None is deleted.
- **Riding set:** your own gear is noted before anything changes, and the note outlives a reload. A slot you change yourself stays yours.
- **Invite:** the whole whisper must be the word. Friends and guild only, unless the player picks everyone. One invite for a person in 10 seconds, five in all.
- **Trade log:** a trade is kept only when the game says that it is complete. The newest 200, on this computer only.
- **Waiting for the probe:** unwanted buffs, muted sounds and the battleground timer.
- **No helper for standing up or dismounting:** the game does both itself.

## Consequences

- The store text names only what is built.
- The mascot's pose is still a stand-in.
