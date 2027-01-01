# ADR-0202: Lightning Bug shows globals and CVars, and changes neither

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wish), agent (how)
- **Related:** plan: [lightning-bug.md](../plan/lightning-bug.md)

## Context

The owner wants to see globals and CVars (the settings the game keeps) beside the errors.

## Decision

- Globals asks the game who wrote each name last, and puts first what looks like a forgotten `local`. It reads only the type of a value, so no code of others runs. It never looks in a fight.
- CVars lists the settings and their defaults. Settings with names that sound private are never read.
- Lightning Bug never sets a CVar. It offers the line for the player to type.
- Nothing of either page is saved. A copied list has at most 500 names.

## Consequences

- Who changed a CVar is not shown: that needs a hook that was not tested in the game yet.
- The game names the last writer, so a name of the game can stand under an AddOn.
