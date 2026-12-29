# ADR-0134: The whole repository is All Rights Reserved

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (the license); agent (its wording and what a contributor may do; open to the owner's veto)
- **Related:** [ADR-0024](ADR-0024-v2-palette-data-keeps-its-own-license.md) (its MIT part is superseded by this ADR; the V2 data still keeps its own license), [ADR-0111](ADR-0111-lustre-is-all-rights-reserved.md), [ADR-0114](ADR-0114-lightning-bug-is-all-rights-reserved.md), [ADR-0115](ADR-0115-the-repository-stays-public.md), [ADR-0121](ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md), [ADR-0133](ADR-0133-a-repository-of-their-own-for-the-three-addons.md)

## Context

The three AddOns were All Rights Reserved already. The shared scripts, tools, tests and docs were still under MIT, as in the earlier monorepo. The owner wants the new repository to be All Rights Reserved.

## Decision

- **The `LICENSE` in the root is All Rights Reserved,** © 2026 DreamScape Visionery, LLC. It covers the shared scripts, tools, tests and docs, and anything no other license covers.
- **Each AddOn keeps its own `LICENSE`,** which is All Rights Reserved too and says what a player may do. That is the file in its download.
- **What is not ours keeps its license:** the third-party libraries and fonts, and the V2 colors and gradients of Vanish's Vault. Each has its license or notice beside it.
- **The repository stays public** (ADR-0115). Everyone may read it, build the AddOns for their own use, and fork it on GitHub to offer a change.
- **Contributors keep the rights in what they send,** and let DreamScape Visionery, LLC use it as part of this repository and its other work, without payment and for good.
- `package.json` says `"license": "SEE LICENSE IN LICENSE"`.

## Consequences

- One rule for all of our own work, instead of a table of folders.
- Nobody may reuse the scripts elsewhere without asking.
- GitHub's terms let every GitHub user view and fork a public repository. No license can take that away while it is public.
- Shared files that were public under MIT in the earlier repository stay under MIT for whoever took a copy then.

## Alternatives considered

- **MIT for the shared files, as before:** others could learn from and reuse the tools, but the owner does not want that.
- **A private repository:** nobody could copy anything, but there would be no public issues, and ADR-0115 decided against it.
