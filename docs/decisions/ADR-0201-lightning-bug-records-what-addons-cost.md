# ADR-0201: Lightning Bug records what AddOns cost

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wish), agent (how)
- **Related:** plan: [lightning-bug.md](../plan/lightning-bug.md); numbers: [research 43](../research/43-answers-of-the-probe-addon.md)

## Context

The owner asked for performance as graphs. The game has a profiler that is always on. Reading the times of 91 AddOns took 0.02 ms; counting memory took 174 ms.

## Decision

- The Performance page uses that profiler, and never `scriptProfile`.
- It records only while the page is open. "Always" is the player's choice.
- Memory is counted only for a click, and never in a fight.
- The last 5 recorded sessions are saved, with 10 AddOns each.

## Consequences

- With the page closed and the setting as it comes, no timer runs.
- Each `/reload` counts as a session.
