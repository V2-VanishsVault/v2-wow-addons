# ADR-0051: Sources policy rows for the font, bar, texture and glow references

- **Status:** Accepted
- **Date:** 2026-12-18
- **Decided by:** The owner, 2026-12-18, on an agent's proposal
- **Related:** [ADR-0019](ADR-0019-sources-policy-for-agents-and-contributors.md) (this ADR adds rows to its table; it does not change any existing row), [ADR-0021](ADR-0021-build-our-own-unless-noted.md), [ADR-0048](ADR-0048-texture-budgets-and-a-bar-kind.md), [ADR-0093](ADR-0093-visual-elements-stay-our-own-unless-a-library-offers-more.md), research [20](../research/20-procedural-texture-catalogue.md) and [21](../research/21-glows-alerts-and-lueur.md)

## Context

On 2026-12-18 the owner gave five references as inspiration: the ForeverForge font pack, Smooth Animated Bars (SAB) and TrueTextures in `~/Downloads`, and, by name, the Lueur AddOn. Research 21 also read LibCustomGlow. ADR-0019's table says what agents may read and reuse, but has no rows for these. Its MIT row would, on its own, allow reusing SAB, Lueur and LibCustomGlow; ADR-0021 (our own work unless an exception ADR) is what rules that out. The owner said plainly: "I obviously don't want to steal their work."

A review also found that our working names for effects and textures repeated many of the references' names, and that renders of TrueTextures' art had been made in a scratch folder while designing.

## Decision

We will add these rows to the sources table, read together with ADR-0019:

| Source | Licence found | May agents read it? | May we reuse code, text, art or names? |
| --- | --- | --- | --- |
| ForeverForge font pack (third-party AddOn) | Code "All Rights Reserved"; fonts under their own licences | Yes, to learn | No files from it |
| Smooth Animated Bars | MIT | Yes, to learn | No (ADR-0021). Ideas only, described in our own words |
| TrueTextures | None stated (all rights reserved) | Yes, to learn | No. No renders of its art are kept while our textures are designed or drawn |
| Lueur | MIT (CurseForge listing) | Its public listing; no local copy | No. Feature ideas only |
| LibCustomGlow | MIT | Yes, to learn | No (ADR-0021) |

And these working rules:

- **Our own names.** Effect ids, texture keys and LibSharedMedia names must not reuse a reference's effect, texture or option names. Generic words for a concept (fire, frost, marching ants) are fine; a reference's own label for an effect is not.
- **Provenance check.** A local script, `scripts/check-provenance.ts`, hashes every font and texture in `addons/` and fails if any matches a file in `~/Downloads/ForeverForge_Fonts`, `~/Downloads/SmoothAnimatedBars` or `~/Downloads/TrueTextures`. It skips folders that do not exist, so it is a no-op in CI; it runs in `bun run check` on the owner's machine.

## Consequences

- The table answers "may we use this?" for every reference the owner has given so far.
- The provenance check only catches byte-identical copies; review still matters.

## Alternatives considered

- **Rely on ADR-0019's MIT row and ADR-0021 together:** already correct in effect, but easy to misread.
- **Reuse the MIT references with their notices:** allowed by their licences, but against ADR-0021 and the owner's wish.
- **A CI-side provenance check with committed hashes of the reference files:** works everywhere, but keeps a list of third-party files in the repository for little gain.
