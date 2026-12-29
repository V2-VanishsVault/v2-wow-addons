# ADR-0114: Lightning Bug is All Rights Reserved

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (the license); agent (its wording and which files it covers; open to the owner's veto)
- **Related:** ADR-0024 (changed by this ADR for Lightning Bug only), ADR-0092, ADR-0111 (the same for Lustre)

## Context

Lightning Bug was under the repository's MIT license. After Lustre, the owner wants All Rights Reserved for it too. No version has been released. Its code has been readable on GitHub since 2026-12-20, in a public repository with an MIT license file. On 2026-12-28 that repository had no forks and no releases.

## Decision

- **`addons/!LightningBug/LICENSE`** holds the license, in the same words as Lustre's.
- **It covers** `addons/!LightningBug/`, `tests/LightningBug/` and `tools/lightning-bug-art/`.
- **It does not cover `Libs/`.** Those libraries keep the licenses beside them. All Rights Reserved on our part takes nothing away from them.
- **Contributions** follow the terms ADR-0111 set for Lustre (`CONTRIBUTING.md`).

## Consequences

- Only versions from this change on are reserved. Whoever copied the earlier code from GitHub under MIT may keep using that copy.
- Every release needs the library notices in its package, as before. `licenseText` in `scripts/build.ts` lists them after our license.

## Alternatives considered

- **MIT, as before:** other authors could build on it, but could also publish it as their own.
