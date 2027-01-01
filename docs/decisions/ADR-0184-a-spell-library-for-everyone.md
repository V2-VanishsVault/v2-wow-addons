# ADR-0184: A spell library for everyone, from the game's own tables

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (that we make it, for any developer); agent (what it holds and the source; reversible, open to the owner's veto)
- **Related:** [the plan](../plan/spell-library.md), [ADR-0182](ADR-0182-the-cast-bar-by-school.md), [ADR-0134](ADR-0134-the-whole-repository-is-all-rights-reserved.md)

## Context

The game does not tell AddOns the school of a spell, and we found no library for Forever that does. DaylightAurora has such a list inside, which other AddOns cannot call. The owner wants one that any developer can use, and offered to scrape the data from web sites.

## Decision

- **We make a library, loaded through LibStub.** It holds only what the game's own calls do not give.
- **The data comes only from sources that allow it:** Talents Forever (CC BY 4.0) and the list of DaylightAurora (MIT) for the spells of players, later the client's tables for all. We do not scrape sites. wow-forever.gg forbids it without written permission.
- **The tables never enter the repository,** only the facts our script takes from them.
- **Its name is LibForeverSpells** (the owner, 2026-12-31). The date is open, and nothing is published before the owner says so. The license is decided in [ADR-0185](ADR-0185-the-spell-library-is-mit.md).

## Consequences

- Both sources are credited, in the library and in everything that carries its data.
- The data is exact for one build, and must be made again after a patch.
- Its open license is an exception to ADR-0134.
