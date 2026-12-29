# ADR-0033: Ship a curated sampler of the V2 gradient packs

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Owner (a curated sampler, not the full packs; at most 6 per group; start from the DisplayVault method; `picks.json` may be edited by hand). Agent, within that decision: the port and the file layout
- **Related:** [ADR-0021](ADR-0021-build-our-own-unless-noted.md), [ADR-0024](ADR-0024-v2-palette-data-keeps-its-own-license.md), [ADR-0037](ADR-0037-keep-the-full-v2-gradient-packs-out-of-the-repository.md) (amends "Source copies"), [ADR-0136](ADR-0136-only-the-gradients-lustre-uses.md) (later: the repository holds only what Lustre uses), [research 08](../research/08-wow-rendering-capabilities.md), [research 16](../research/16-textures-gradients-animation.md)

## Context

The owner sells six V2 gradient packs: Color, '80s Synthwave, Cyberpunk, Pastel, Pop and Rare Earth. Together they hold 2,183 CSS gradients: linear, radial, conic and mesh, with `oklch()`, `rgb()` and `rgba()` colors. The packs are under a Standard Commercial License, which forbids redistributing them in a way that lets end users extract them. The owner is the licensor.

An earlier plan shipped all 2,183 gradients. Anyone could then extract every one of them from the public repository or the packaged AddOn, so the paid packs would become free.

The owner decided: ship a curated sampler, not the full packs. Start from the selection method the owner built earlier for DisplayVault, the owner's own project, and ship at most 6 gradients per group (DisplayVault shipped 8).

DisplayVault's picker works per **group**, a section of a pack's stylesheet marked by a comment such as `/* ===== FIRE GRADIENTS ===== */`. It reads each gradient's colors as hex from the stylesheet, samples the gradient at 9 points as a two-color texture chain would draw it, and scores it in OKLab: lightness change near 0.3, color, no muddy middle, not too dark or pale, few stops. It takes the best-scoring gradient first, then each next one most unlike those taken (weighted by score), and never two near-copies.

## Decision

We will ship only a curated sampler: at most 6 gradients per group, chosen by a faithful TypeScript port of DisplayVault's picker, and editable by hand.

- **The port.** `scripts/gradient-picks.ts` holds the grouping and the picker as pure functions, separate from the gradient parser. It feeds the picker what DisplayVault fed it, and copies Python's behavior where it changes the result (round half to even, stable sort). A test checks that at 8 per group it picks exactly the 838 gradients DisplayVault stored, in order.
- **The selection file.** `bun run gradients:pick --max 6` writes `tools/v2-gradients/picks.json`: `{ max, generatedFrom, packs: { <pack>: [ { group, ids } ] } }`. `--preview <file>` also writes a self-contained HTML page of the picks.
- **Hand edits.** The owner may edit `picks.json` by hand: drop gradients, swap one for another, or shrink a group. The build names each bad id: unknown, wrong pack prefix, duplicate, or an empty or duplicate group name.
- **6 per group is a ceiling, not a target.** A cut is a `picks.json` edit and a rebuild; no code changes.
- **Ids** are `"<pack>/<name>"`, such as `"pop/carnival"`.
- **Parsing at build time.** The parser accepts only the CSS the packs use and fails the build on anything else, naming the gradient.
- **Color fidelity.** Browsers blend `oklch()` gradients in OKLab; the game blends in sRGB. The build adds stops where straight sRGB pieces would differ from the browser's blend. A test holds every gradient to 8/255 of the browser.
- **Licenses.** Wherever gradient data ships, each pack's license and a `NOTICE.md` go beside it, as ADR-0024 does for the palette.

At 6 per group the sampler holds 668 of 2,183 gradients (about 31%) from 114 groups:

| Pack | In the sampler | Of | Groups |
| --- | --- | --- | --- |
| Color | 174 | 580 | 29 |
| '80s Synthwave | 90 | 416 | 15 |
| Cyberpunk | 36 | 321 | 6 |
| Pastel | 126 | 248 | 22 |
| Pop | 66 | 246 | 11 |
| Rare Earth | 176 | 372 | 31 |
| **Total** | **668** | **2,183** | **114** |

Lustre ships a part of the sampler: the gradients, gradient palettes and metals that its own records choose ([ADR-0106](ADR-0106-a-gradients-page-that-applies-v2-gradients.md) and later). The way an earlier project drew each kind of gradient is not part of this record any more; what the game can draw is in research 08 and 16.

## Consequences

- Players get a varied cross-section of the packs. About 69% of the gradients, and every pack in its CSS form, stay available only to buyers.
- The sampler is reproducible: running the picker on the same files gives the same picks. A pack update can change them; the build names any hand-picked id that disappears.

## Alternatives considered

- **Ship all six packs:** gives the paid packs away.
- **Ship no pack gradients:** protects the packs fully, but loses what makes them worth showing, and gives buyers no reason to look.
- **A new picker of our own:** the owner asked to start from the DisplayVault method, and an exact port lets the result be checked against DisplayVault's stored picks.
- **Feed the picker our parsed model (OKLab-refined stops):** gives different picks from DisplayVault's, so the port could not be verified.
