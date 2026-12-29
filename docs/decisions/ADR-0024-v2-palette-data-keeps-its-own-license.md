# ADR-0024: MIT for everything, except the V2 palette data, which keeps its own license

- **Status:** Accepted; its MIT part is superseded by [ADR-0134](ADR-0134-the-whole-repository-is-all-rights-reserved.md)
- **Date:** 2026-12-17
- **Decided by:** Owner
- **Related:** [ADR-0007](ADR-0007-license-everything-under-mit.md) (superseded by this ADR), [ADR-0021](ADR-0021-build-our-own-unless-noted.md), [ADR-0023](ADR-0023-colors-from-the-v2-palette-with-themes-from-any-family.md). Later: Lustre ([ADR-0111](ADR-0111-lustre-is-all-rights-reserved.md)), Lightning Bug ([ADR-0114](ADR-0114-lightning-bug-is-all-rights-reserved.md)) and Guide Tandem ([ADR-0121](ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md)) are All Rights Reserved now

## Context

ADR-0007 licensed the whole repository under MIT, copyright DreamScape Visionery, LLC.

ADR-0023 brings in the V2 Color Palette, © 2026 Vanish's Vault. V2 ships under its own license. Its README calls it the "Free Use License"; the license file itself is titled "Personal License for V2 Color Palette by Vanish's Vault". That license allows using the palette in products and changing it, but it forbids reselling the palette or derivatives of it. MIT would let anyone resell anything in the repository, the palette included.

## Decision

Everything in ADR-0007 stands, with one exception:

- **The V2 palette data keeps V2's license and copyright.** It is not MIT. The data is:
  - the copies of V2's token files and its HEX stylesheet in `tools/v2-palette/`;
  - the Lua generated from them, today `addons/Lustre/Data/Palette.lua`.
- **Each of those two folders holds:**
  - V2's `LICENSE.md`, copied unchanged from the V2 Color Palette product;
  - a short `NOTICE.md`, which says the files in that folder are V2 Color Palette by Vanish's Vault, © 2026 Vanish's Vault, under that license rather than the repository's MIT license.
- **The packaged zip** of an AddOn that ships the data includes both files.
- **The code that uses the palette stays MIT.**
- **`docs/THIRD-PARTY.md`** lists the palette with its license.

## Consequences

- The repository has two licenses: MIT for code and docs, V2's license for the palette data and its source copies.
- Other authors may use the palette in their AddOns, but may not resell it or derivatives of it.
- The two names for V2's license, "Free Use License" and "Personal License", are the owner's to reconcile. We ship the license file's text as it is.

## Alternatives considered

- **MIT for the palette too:** one license and simpler reuse, but anyone could copy the color values out and sell them.
- **Leave the palette out and ask players to install V2 themselves:** no such WoW AddOn exists, and it would contradict ADR-0021.
