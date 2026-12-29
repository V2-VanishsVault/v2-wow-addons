# ADR-0135: Lustre ships open-licensed fonts

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (fonts in Lustre, and which); agent (sources, names, languages, budget; open to the owner's veto)
- **Related:** [ADR-0051](ADR-0051-sources-policy-rows-for-the-media-references.md), [ADR-0092](ADR-0092-use-common-community-libraries.md), [ADR-0103](ADR-0103-lustre-a-daylightui-plugin.md), [ADR-0134](ADR-0134-the-whole-repository-is-all-rights-reserved.md)

## Context

The owner's earlier media AddOn held ten curated font families. It is parked, and the owner wants the fonts in Lustre, plus clean fonts like Century Gothic in regular and bold, and readable fantasy fonts. DaylightUI's font menus list every font that LibSharedMedia knows, so Lustre needs no page of its own for them.

## Decision

- **Lustre ships 20 families, 34 files,** all under the SIL Open Font License 1.1:
  - from the earlier AddOn: Source Sans 3, Lexend, Overpass, Public Sans, IBM Plex Sans Condensed, Atkinson Hyperlegible Mono, Fira Code, Exo 2, Oxanium and Cinzel;
  - clean: Outfit, Urbanist, Poppins, Jost and Questrial;
  - fantasy: Philosopher, Caudex, Almendra, Metamorphous and Fondamento.
- **Not Century Gothic.** It is a commercial font of Monotype, which we may not pass on. Questrial is the owner's choice in its place. It has no bold.
- **Files are unmodified:** static TTFs, never renamed, cut down, converted or made from a variable font. Several of these licenses reserve the font's name, so a changed file could not keep it.
- **Each file comes from the designer's or foundry's own repository.** Where that has no static file, it is Google's release in `google/fonts`. `tools/fonts/fonts.json` pins the commit and the SHA-256, and `bun run check:fonts` compares them.
- **Each family has its license and a `NOTICE.md` beside it.** Lustre's own license says it does not cover the fonts.
- **Menu names are "Lustre Outfit" and "Lustre Outfit Bold".** DaylightUI saves the name in the player's settings, so a name never changes after a release.
- **Languages:** every font is offered to clients in western languages. A Russian client gets only the fonts that have every Russian letter. Korean and Chinese clients get none.
- **Budget:** 6 MiB of font files. They use 5.4 MiB.

## Consequences

- Lustre's download grows by the size of the fonts. The game reads a font file only when something uses it.
- A player who removes Lustre sees DaylightUI's own font again where one of these was picked.
- New files need a full restart of the game, not a `/reload`.

## Alternatives considered

- **A media AddOn of its own:** one more download, for fonts only DaylightUI's players use.
- **TeX Gyre Adventor for Century Gothic:** closer in shape and with a bold, but an OpenType file from another source that would need a check in the game. The owner chose Questrial.
