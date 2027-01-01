# ADR-0175: Day and Night follows the sky of the game

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (show the time of day in the game); agent (how the hours are learned; reversible, open to the owner's veto)
- **Related:** [ADR-0143](ADR-0143-day-and-night-is-a-part-of-its-own.md), [research 42](../research/42-the-day-in-wow-forever.md)

## Context

The owner saw the sun set at 18:05 while it was still day in the game. Both choices, realm and local, were clock times, and sunset was our own slider at 18:00. Research 42: a day in Forever is as long as a real one and goes by the realm's clock. The game says only whether it is day or night, never when that changes.

## Decision

- **The sun and the moon follow the game's own signal,** `C_DateAndTime.IsDayTime()` and the event `DIEL_CYCLE_CHANGED`. When the signal and our picture disagree, the signal wins.
- **The height of the sun comes from the realm's clock** between a sunrise and a sunset. They start at 5:30 and 21:00, which players report, and are corrected whenever the game says otherwise. What was learned is saved for all characters. The sun waits at the horizon for at most 15 minutes; if the game is further off, the reported hour is taken again.
- **The sliders for sunrise and sunset are gone,** and the choice between realm and local time is only about the text.
- **The tooltip says until about when** the day or the night lasts.

## Consequences

- On a realm whose sky does not go by its clock, the sun or the moon is still the right one, only its height is a guess. The tooltip then names no hour.
- The first sunset may be off by some time until the game has shown it once.
