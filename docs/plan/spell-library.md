# A spell library for AddOn authors

Owner, 2026-12-31: one AddOn with the spell data of WoW: Forever that any developer can add and use. Design only, nothing is built. Decision: [ADR-0184](../decisions/ADR-0184-a-spell-library-for-everyone.md).

The proper term is a **library**: an AddOn without a window of its own, whose only job is to answer other AddOns. It is loaded through LibStub, the small loader that keeps one copy, the newest, when several AddOns bring the same library. Its name is `LibForeverSpells`, and `LibForeverSpells-1.0` for LibStub.

## What it holds

Only what the game does not tell an AddOn. Name, icon, cast time, range, cost and description come from `C_Spell`, in the player's language and with talents counted. A copy of those would be larger, in one language, and wrong after a patch.

| Data | For which spells | Table and column of the client |
| --- | --- | --- |
| School, as bits | All | `SpellMisc.SchoolMask` |
| Dispel type: magic, curse, disease, poison | All | `SpellCategories.DispelType` |
| Mechanic: stun, root, fear and so on | All | `SpellCategories.Mechanic`, `SpellEffect.EffectMechanic` |
| Base duration | All | `SpellMisc.DurationIndex`, `SpellDuration` |
| Channeled or not | Spells of players | Attributes in `SpellMisc`. To be proven |
| Class, and the other ranks | Spells of players | `SkillLineAbility` (`SkillLine`, `ClassMask`, `SupercedesSpell`) |

The column names are from [WoWDBDefs](https://github.com/wowdev/WoWDBDefs), which lists layouts for the builds of Forever. The owner saw 30,605 spells on a fan site. That number must include far more than the spells of players. One letter for each school keeps the whole list small: an estimate of well under half a megabyte, to be measured.

## Where the data comes from

**Only from sources that allow it.** Two do, so a first version for the spells of players needs no scraping at all.

| Source | What it has | May we? |
| --- | --- | --- |
| [Talents Forever](https://talentsforever.com/terms) | Spell books of the nine classes: cast times, channels, ranks. Read from the game's files, by its own words of build 1.60.1.71619 | **Yes.** CC BY 4.0: free use, also changed and commercial, with a credit and a link. Blizzard's texts are not covered, and we take none |
| DaylightAurora, an installed AddOn: `Tooltip/Data/Schools.lua` | The school of each class and racial spell, all ranks. Made from the client's tables, build 1.60.1.70938 | **Yes.** Its `LICENSE` is MIT: the notice goes along. It is a file inside that AddOn, not a library others can call. The owner is removing that AddOn, so a copy is in `tools/spell-sources/` |
| The game's own tables | Everything above for all spells, and dispel type, mechanic and duration | For the facts, yes. Read with [wow.export](https://github.com/Kruithne/wow.export) (MIT) from the owner's installed game. To be checked: macOS, Forever, and saving as CSV. Or saved by hand from [wago.tools](https://wago.tools/db2/SpellMisc), whose terms we have not read |
| wow-forever.gg | 30,605 spells | **No.** Its [robots.txt](https://wow-forever.gg/robots.txt) asks for written permission for scraping and datasets. Who does the scraping makes no difference |
| Wowhead | | Not used. We did not find its terms on this |

**Version 1:** the spells of players, from the first two sources. **Later:** all spells, from the tables `SpellName`, `SpellMisc`, `SpellCategories`, `SpellEffect`, `SpellDuration`, `SpellCastTimes`, `SkillLineAbility` and `SkillLine`, all of one build.

A script in `tools/` turns them into one Lua file and writes the build number into it. The tables themselves are Blizzard's and never enter the repository. After each patch: save again, run the script, look at the differences.

## How others use it

```lua
local Spells = LibStub("LibForeverSpells-1.0", true)
local school = Spells and Spells:GetSchool(spellID) -- 4 is fire
```

- Unknown spell: `nil`, never a guess. A **secret** ID, one the game lets an AddOn hold but not read: `nil` too, never an error.
- It says which build its data is from.
- A promised call is never changed within `1.0`. New ones are only added.
- It makes no frame, listens to no event and saves nothing.

## Limits

- It cannot reveal what an enemy casts where the game keeps that secret.
- Base values only: no talents and no gear.
- New data needs a new release after a patch.

## Build steps

1. The script, its tests and version 1 from the two open sources, each checked against the other.
2. All spells, once the owner has saved the tables.
3. Documents, an example and type notes for editors.
4. Lustre's cast bar may use it. Until then it keeps its own list and waits for nothing.

## What the owner decides

1. **The license.** Decided on 2026-12-31: MIT for this one folder, with the credits of both sources in its `NOTICE.md` ([ADR-0185](../decisions/ADR-0185-the-spell-library-is-mit.md)). All else stays All Rights Reserved.
2. **The name.** Decided on 2026-12-31: `LibForeverSpells`. Look for it on CurseForge and Wago before anything is published.
3. **When.** Recommended: after the first release, since nothing in it depends on this.
