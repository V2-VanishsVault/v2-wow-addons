# Fonts

`fonts.json` pins every font file Lustre ships: 34 static TTFs from 20 families, all under the SIL Open Font License 1.1 ([ADR-0135](../../docs/decisions/ADR-0135-lustre-ships-open-licensed-fonts.md)). `scripts/fonts.ts` fetches and checks them.

## Rules

- **From the designer's or foundry's own repository** where it holds a static file. Where it holds only sources or variable fonts (Poppins, Caudex, Almendra, Questrial, Metamorphous, Fondamento), the file is Google's release in `google/fonts`. Every URL is pinned to a commit.
- **Static files only.** A variable font (one with an `fvar` table) is refused. We never cut a static instance out of a variable font: that would be a Modified Version under the OFL.
- **Unmodified.** No renaming, subsetting, conversion or hinting changes.
- **The licence comes from the file.** `check:fonts` reads nameID 13 and 14 of each file and fails when they disagree with `licence`.
- **Never from `~/Downloads`** or another AddOn (ADR-0051). `check:provenance` fails on a byte-identical copy of a file in the owner's reference folders.

## Commands

| Command | Does |
| --- | --- |
| `bun run fonts:fetch` | Downloads every file and its licence text, checks each SHA-256, and writes `addons/Lustre/Fonts/<Folder>/` with the font, the licence and a `NOTICE.md`. On any mismatch it writes nothing |
| `bun run fonts:build` | Reads the fetched files and writes `addons/Lustre/Fonts/Catalog.lua` |
| `bun run check:fonts` | Hashes, versions, licences, licence and `NOTICE.md` files, no unlisted or variable fonts, the budget (6 MiB, font files only), the catalog current |
| `bun run check:provenance` | No shipped font or texture is a copy of a file in `~/Downloads/ForeverForge_Fonts`, `SmoothAnimatedBars` or `TrueTextures`; missing folders are skipped |
| `bun scripts/fonts.ts pin` | After changing a pin (`commit` and the URLs): downloads, and writes `sha256`, `licenceSha256`, `version` and `fetched`. Nothing is written to `addons/` |

To move a family to a newer upstream version: change `commit` and the URLs, run `bun scripts/fonts.ts pin`, `bun run fonts:fetch`, `bun run fonts:build`, then `bun run check:fonts`, and update `docs/THIRD-PARTY.md` if anything but the version changed.

## Fields

`key` (stable, for example `atkinson-next-regular`), `family` (the family's key), `familyName`, `folder` (the folder under `Fonts/`), `name` (the LibSharedMedia name; players' settings save it, so it never changes once released), `weight` (400 or 700), `repository`, `commit`, `url`, `version` (the file's own nameID 5), `fetched`, `sha256`, `licence` (`OFL-1.1` or `Apache-2.0`), `licenceUrl`, `licenceFile`, `licenceSha256`, and optionally `noticeUrl`, `noticeSha256` (Apache, when upstream has a `NOTICE`), and `licenceNote` (a line for `NOTICE.md`).
