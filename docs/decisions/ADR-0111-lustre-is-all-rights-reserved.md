# ADR-0111: Lustre is All Rights Reserved

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (the license); agent (its wording and which files it covers; open to the owner's veto)
- **Related:** ADR-0114 (the same for Lightning Bug), ADR-0134 (the same for the rest of the repository; it supersedes "Everything else stays MIT" below), ADR-0024 (changed by this ADR for Lustre only), ADR-0033, ADR-0103, ADR-0109, ADR-0110

## Context

ADR-0024 puts the whole repository under MIT, apart from the V2 colors. The owner wants All Rights Reserved for the DaylightUI plugins. MIT would let anybody publish Lustre or its art as their own product.

- DaylightUI's license says a plugin is its author's own work, under the author's own license. Three conditions: no copy of DaylightUI's code or art in it, a name that ends in "(DaylightUI Plugin)", and everything we share stays free for everyone. Donations are allowed.
- Blizzard's AddOn policy of 2009 asks for AddOns that are free and whose code can be read. This was read in summaries, not in Blizzard's own text.
- Lustre has not been committed or released yet, so no copy of it is out under MIT.
- The repository is public. All Rights Reserved does not hide the code. GitHub's terms let other users see a public repository and fork it on GitHub.

## Decision

- **`addons/Lustre/LICENSE`** holds the license: free to use in the game, no sharing or reuse without permission. Screenshots, profiles, and AddOns that work with Lustre without copying from it are allowed.
- **It covers** `addons/Lustre/`, `tests/Lustre/`, `tools/lustre-art/`, `tools/lustre-arrows/`, `scripts/circles/`, and the scripts only Lustre uses: `lustre.ts`, `bar-textures.ts`, `sharp-textures.ts`, `wisps.ts`, `futhark-runes.ts`, `arcane-circle.ts`, `moonscript-strip.ts`, `bar-lights.ts`, `border-textures.ts`, `ring-textures.ts`, `glass-textures.ts`, `metal-textures.ts`, `stud-textures.ts`, `ornament-engine.ts`, `ornament-textures.ts`, `pinned-textures.*`, and their tests. The scripts count, because whoever runs them has the art.
- **It does not cover** the V2 colors and gradients (`Data/`, `Textures/metal/`), which keep their own licenses, or libraries, if Lustre ever carries one.
- **The package's `LICENSE`** starts with the AddOn's own license when it has one (`licenseText` in `scripts/build.ts`).
- **Contributions to Lustre** give the copyright holder the right to use and relicense them (`CONTRIBUTING.md`).
- **Everything else stays MIT**: the shared scripts and the docs. (Lightning Bug and Guide Tandem followed in ADR-0114 and ADR-0121.)

## Consequences

- Some of Lustre's textures were published before under MIT, in an earlier project of the owner's. Those files stay free to use from there. The same goes for the owner's Display Vault originals.
- The realistic portrait images are AI-made. In some countries such pictures may have little or no copyright of their own.
- Lustre can't take code or art from others without their permission, and it can't take GPL code at all.
- A later plugin gets the same license by having its own `LICENSE` file.

## Alternatives considered

- **MIT, as before:** the simplest, but anybody may publish the art.
- **MIT code, reserved art:** common, but the owner wants both reserved.
- **A private repository for Lustre:** hides the scripts and the originals. Possible later; the AddOn's Lua can be read by every player in any case.
