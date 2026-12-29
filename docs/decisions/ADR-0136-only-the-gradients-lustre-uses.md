# ADR-0136: The repository holds only the gradients Lustre uses

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Agent, within the owner's decision in ADR-0037 that the public repository holds only the gradients that ship (open to the owner's veto)
- **Related:** [ADR-0033](ADR-0033-ship-a-sampler-of-the-v2-gradient-packs.md) (its picker and limit stay; its 668 picks were the start), [ADR-0037](ADR-0037-keep-the-full-v2-gradient-packs-out-of-the-repository.md), [ADR-0133](ADR-0133-a-repository-of-their-own-for-the-three-addons.md)

## Context

The six V2 gradient packs are paid products. The sampler of 668 gradients was made for an AddOn that shipped all of them. That AddOn is not in this repository, and Lustre uses only a part of the sampler. The rest would be public here for no reason, and this repository's history starts now.

## Decision

- `tools/v2-gradients/picks.json` and `sampler.json` hold the **129 gradients Lustre's files are made from**: its gradients, its gradient palettes, its metal and gem faces, and the colors of its arrows. None is from the Pastel pack.
- A pack may have no picks. Its license copy stays.
- To choose new gradients, run `bun run gradients:pick --max 6` with the owner's catalog, choose, and cut `picks.json` back before the commit. A test counts the picks.

## Consequences

- Lustre's files did not change by a byte.
- Whoever works on Lustre's gradients needs the catalog, because the choice is no longer in the repository.

## Alternatives considered

- **Keep all 668:** nothing to do, but 539 paid gradients would be published that no player ever sees.
