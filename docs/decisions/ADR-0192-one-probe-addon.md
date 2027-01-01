# ADR-0192: One probe AddOn answers the open questions of all plans

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Agent (reversible, open to the owner's veto)
- **Related:** [tools/probe](../../tools/probe/README.md), [unit-shapes.md](../plan/unit-shapes.md)

## Context

Several plans wait for answers only the game can give. Lines to type by hand would be many and easy to get wrong.

## Decision

- **One test AddOn, Lustre Probe,** in `tools/probe/`, with a button for each question and one report to paste. It never ships and is not in `scripts/addons.ts`.
- **Every change is noted before it is made and put back.** A report never holds names.
- **The shapes of unit frames wait for it.** Their pictures stay in `dist/shapes/` until the answer is there.

## Consequences

- If the game crashes while a setting is held, it may stay changed. The README names the five settings.
