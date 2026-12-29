# ADR-0037: Keep the full V2 gradient packs out of the repository

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Owner (keep the full packs out of the public repository; commit only the picked gradients). Agent, within that decision: the file layout, the commands and the checks
- **Related:** [ADR-0024](ADR-0024-v2-palette-data-keeps-its-own-license.md), [ADR-0033](ADR-0033-ship-a-sampler-of-the-v2-gradient-packs.md) (this ADR amends its source copies), [ADR-0136](ADR-0136-only-the-gradients-lustre-uses.md) (later: fewer still), [research 16](../research/16-textures-gradients-animation.md)

## Context

ADR-0033 ships a sampler of the owner's six paid V2 gradient packs: at most 6 gradients per group, 668 of 2,183. At first it kept full copies of every pack in `tools/v2-gradients/`: each pack's design-token JSON (all 2,183 CSS values) and its whole stylesheet. Those files are the paid product. ADR-0033 left open whether a public repository may carry them, and release was blocked on that question.

Nothing had been published yet. The owner decided: trim the repository. The full packs stay in the owner's private catalog (in the `vanishs-vault` repository). The public repository holds only the gradients that ship.

The build needs very little from the packs: each picked gradient's CSS value and kind. The picker (`gradients:pick`) is the only step that needs every gradient and every stylesheet, and only the owner runs it.

## Decision

We will read the full packs only from the owner's catalog, and commit only what the AddOn build needs.

### Where the catalog is

The scripts look for the catalog in this order:

1. `--catalog <dir>`;
2. the `V2_GRADIENTS_CATALOG` environment variable;
3. the default, `~/Developer/vanishs-vault/products/design-products/catalog` under the home folder of whoever runs the script.

Each pack's files are read in place (`<catalog>/<pack>/dist/<pack>/`). Nothing is copied from the catalog except each pack's license. When a command needs the catalog and finds none, it fails with a message that names the folder it tried and all three ways to give one.

### What is committed in `tools/v2-gradients/`

| File | What it is |
| --- | --- |
| `picks.json` | The ids that ship, by pack and group. Unchanged shape; editable by hand |
| `sampler.json` | Generated. Per pack: its total gradient count, and per picked group, each picked gradient's name, CSS value and kind, in `picks.json` order. Nothing about unpicked gradients except the counts |
| `LICENSE.<pack>.md` | Each pack's license, copied from the catalog. |
| `README.md`, `NOTICE.md` | What the folder is and its licenses |

`bun run check:gradients` refuses any other file in the folder. That allow-list is the guard that stops the full packs from being added back. The check also refuses any field in `sampler.json` or `picks.json` beyond the known ones, so pack data cannot ride inside an allowed file either. Every build rewrites both files with only their known fields. `.gitignore` also ignores `tools/v2-gradients/*.css` and `tools/v2-gradients/v2-*.json` as a second guard; the check is the real one. macOS's `.DS_Store` is allowed, because `.gitignore` keeps it out of Git.

### The commands

- `bun run gradients:pick --max 6 [--preview <file>] [--catalog <dir>]` runs the picker over the catalog. It writes `picks.json` and `sampler.json` and copies the licenses.
- `bun run gradients:build [--catalog <dir>]` needs the catalog. It refreshes `sampler.json` from `picks.json` and the catalog, naming every picked id the catalog lacks, and refreshes the license copies.
- `bun run lustre:build` and `bun run textures:build` write what ships from the committed `sampler.json` alone. They need no catalog, so contributors can run them. `check:lustre` and `check:textures` find data that no longer matches.
- `bun run check:gradients` runs in CI and needs no catalog. It fails when `sampler.json` and `picks.json` differ (membership, group or order, naming the ids), when a group holds more than 6, when a sampled value does not parse or its kind is wrong, when a license or the notice is missing, when `sampler.json` or `picks.json` holds a field beyond the known ones, or when the folder holds a file outside the allow-list. When it finds a catalog, it also checks `sampler.json` and the licenses against it.

### Tests

Tests that need the full packs skip, with a message, where no catalog is found: every one of the 2,183 gradients parses, the error bound holds over every pack gradient, the port matches DisplayVault's 838 picks exactly, and the preview. The owner's machine runs them. Everything else runs in CI on a small synthetic catalog built in a temporary folder, or on the committed `sampler.json`.

### What this changes in ADR-0033

Only where the sources are: `tools/v2-gradients/` does not hold each pack's JSON and stylesheet. The sampler, the picker, the limit of 6 and `picks.json` are unchanged.

## Consequences

- The public repository holds 668 gradient values (the sampler), not 2,183, and no stylesheet.
- CI and contributors never need the catalog. `bun run check` passes without it; the catalog-only tests show as skipped.
- Changing the selection (re-picking, or adding a hand-picked id) needs the catalog, so only the owner can do it. Removing an id by hand needs it too, because `sampler.json` must be refreshed; the check names the id until then.
- After a pack update in the catalog, `bun run gradients:build` refreshes `sampler.json`. On the owner's machine, `check:gradients` reports a `sampler.json` that no longer matches the catalog.
- The parser test over every pack gradient, the error-bound test and the 838-pick match no longer run in CI. They run wherever the catalog is, so the owner should run `bun run check` locally before a release.

## Alternatives considered

- **Keep the full copies in the repository (ADR-0033 as written):** puts every paid gradient and stylesheet in a public repository.
- **A private Git submodule or a separate private repository for the packs:** adds access setup for CI and contributors, for files only the picker needs.
- **Commit only `picks.json` and require the catalog to build:** CI and contributors could not build or check the Lua at all.
