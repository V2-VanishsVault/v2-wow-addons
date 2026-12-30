# Media packs, the talent tree, and tooltips

Research note 40. Status: desk research, 2026-12-30. Nothing in this note was run in the game.

- **Checked against:** client 1.60.1 (Interface 16001), `bun run api` (docs build 1.60.1.71427), and the DaylightUI and DaylightAurora copies installed on that day. Their files were read to learn how they behave. No code, art or text was taken.
- **Why now:** the owner asked for a circle for each talent tree, for art as separate downloads, and for rich tooltips with a picture for each class.
- **Used by:** [ADR-0152](../decisions/ADR-0152-one-optional-pack-for-the-circles-of-the-talent-trees.md), [ADR-0153](../decisions/ADR-0153-our-look-on-daylightuis-tooltips.md) and the plans [packs](../plan/lustre-packs.md), [circles](../plan/lustre-spec-circles.md) and [tooltips](../plan/lustre-tooltips.md).

Tags:

- **verified (Blizzard source)**: the pinned Blizzard UI source or API docs.
- **verified (local)**: this repository, a measurement, or an installed AddOn's file, read.
- **unverified**: an inference. Only the game can show it.

## Summary

- **Lustre is 15.7 MiB in 987 files, and 10.4 MiB as a zip.** Fonts are the largest part (5.5 MiB), the twelve circles 1.7 MiB. verified (local)
- **Size on disk costs no memory** for a picture that is never shown. The gain of a split is a smaller download. unverified for this client in numbers; it is how the game loads textures.
- **An AddOn can load another one that is marked "load on demand".** It cannot download one. verified (Blizzard source)
- **A pack can hand over its data without a new global name**, through `C_AddOns.GetAddOnLocalTable`. verified (Blizzard source) that the call exists; unverified that it answers an AddOn.
- **The game names three trees for a class and counts the points in each.** It has no call for "the specialization". DaylightUI takes the tree with the most points. verified (Blizzard source, local)
- **DaylightUI lets a plugin paint its Rich tooltip card**, and tells it the unit, item or spell. verified (local), its `API.md`
- **Aurora does not paint that card. It switches DaylightUI's tooltip module off** and draws its own. So the two cannot be mixed. verified (local)

## 1. Sizes

Measured in `addons/Lustre` on 2026-12-30. The zip is `bun run build Lustre`.

| Part | On disk, bytes | In the zip, bytes |
| --- | --- | --- |
| Fonts, 20 families | 5,732,775 | 2,667,705 |
| Bar textures, borders, rings, effects (the root of `Textures/`) | 4,088,659 | 3,017,831 |
| Info Bar art; 1,734,408 of it are the 26 looks | 1,910,410 | 1,580,540 |
| Circles, twelve designs, 194 files | 1,803,074 | 1,761,251 |
| Scenes of Day and Night | 793,629 | 599,795 |
| All of Lustre | 16,422,068 | 10,954,759 |

- A circle takes 117 to 222 KB. The nine that are not a mage's average 128 KB (125 KiB). They hardly shrink in a zip, because PNG is packed already.
- For comparison: DaylightUI takes about 80 MB on disk and DaylightAurora 9.8 MB. verified (local)

## 2. AddOns that load on demand

| Call | What it gives |
| --- | --- |
| `C_AddOns.DoesAddOnExist(name)` | Whether the folder was there when the game started |
| `C_AddOns.IsAddOnLoadable(name, character, demandLoaded)` | `loadable, reason` |
| `C_AddOns.GetAddOnEnableState(name, character)` | Whether the player has it ticked |
| `C_AddOns.LoadAddOn(name)` | `loaded, value`; the value is the reason when it failed |
| `C_AddOns.IsAddOnLoaded(name)` | `loadedOrLoading, loaded` |
| `C_AddOns.GetAddOnMetadata(name, field)` | A line of its `.toc`, also before it is loaded |
| `C_AddOns.EnableAddOn(name, character)` | Ticks it |
| `C_AddOns.GetAddOnLocalTable(name)` | The private table of an AddOn whose `.toc` says `AllowAddOnTableAccess: 1` |

All verified (Blizzard source), `AddOnsDocumentation.lua`. None takes a secret from an AddOn.

- The docs say of the last call that AddOn code cannot ask for tables of Blizzard's AddOns. That suggests that it can ask for others. No installed AddOn uses it. unverified
- Many installed AddOns mark parts `LoadOnDemand: 1`, among them BigWigs, Polestar and EasyFind. verified (local)
- `OptionalDeps` in a `.toc` only orders loading. It installs nothing. CurseForge and Wago can list an optional or required project on the page of another ([note 13](13-monorepo-and-release-tooling.md)).
- The game reads the list of AddOns and their files when it starts. After an install while it runs, a restart is needed, not only `/reload`. unverified here, long-known behavior.
- **A release tag here is letters and digits**, then the version (`_publish.yml`). So a pack's component is `LustreCircles`, without a space or underscore. verified (local)

**Links.** `LaunchURL(url)` exists with `HasRestrictions = true`, and only Blizzard's own code calls it. Whether an AddOn may is unknown, like `CopyToClipboard` ([note 27](27-copying-to-the-clipboard-from-addon-code.md)). A box with the link selected works: the player presses Ctrl+C or Command+C. DaylightUI has `API.Input` for such a box. verified (Blizzard source, local)

**Fonts and bar textures** are registered with LibSharedMedia while the files load, because DaylightUI asks for them at login. Their names are saved in DaylightUI's settings. A pack that loads later would be too late, and a missing one would change the player's text. verified (local), `addons/Lustre/Fonts.lua`

## 3. The talent tree

- `C_ClassTalents.GetActiveConfigID()` gives the talents in use, `C_Traits.GetConfigInfo(id).treeIDs` their tree, `C_Traits.GetGroupDisplayInfoByTreeID(treeID)` the three groups with `groupID`, `orderIndex`, `displayName` and `icon`, and `C_Traits.GetGroupCurrencyInfo(id, groupIDs)` the points of each. Blizzard's own talent window for this game uses the last two. verified (Blizzard source), `Blizzard_PlayerSpells/Camelot/ClassTalents/`
- `C_SpecializationInfo.GetActiveSpecGroup()` says which of two talent sets is in use. verified (Blizzard source)
- Which event comes after a point is spent: `TRAIT_CONFIG_UPDATED(configID)` and `PLAYER_TALENT_UPDATE()` exist; DaylightUI listens to the first. verified (Blizzard source, local)
- DaylightUI has no public call that names a player's tree. Its class icons can have one picture for each tree (`specs` in `me.AddClassIcons`), but that is only for icons. For other players it asks the game with an inspect, one at a time, out of combat. verified (local), its `API.md` 1.33
- Whether `orderIndex` follows the classic order of the trees is not written anywhere we looked. The names come in the player's language. unverified, needs a probe.

## 4. DaylightUI's tooltip card

- **Two styles.** Rich is its own card over the game's tooltip. Simple is the game's tooltip in its look. `API.TooltipStyle()` gives `"rich"`, `"simple"` or nil when its tooltips are off. `TooltipStyleChanged(style)` tells of a change.
- **Painting:** `me.Paint("tooltip", fn, { owns = ... })` runs after each new layout of the Rich card. `fn(frame, parts, info)`; `parts` has `panel`, `light`, `banner`, `icon`, `title`, `bar` and `dps`; `info` has `kind` (`unit`, `item`, `spell`, `other`) and `unit`, `link` or `spellID`. Only `light`, `bar` and `title` can be claimed. The first plugin keeps its claim.
- **It does not run in two cases:** when the card shows only its frame, because the game hid the lines or another AddOn put its own frame in, and for the small bar that can stand in for the card in a fight.
- **One card serves many things.** The same frame shows a player and then an item. So a painter has to undo itself.
- **The panel** has one corner cut, unless the player switched that off. A card is 300 wide for a player, 260 for a creature, 290 for an item, before the player's own scale.
- **Lines:** `me.AddTooltipLines(kind, fn)` adds rows, text, chips and tiles, in both styles.

All verified (local), `API.md` and `DaylightUI_Tooltip/Rich/`.

What the card shows today:

| For | Pieces |
| --- | --- |
| A player | Face, name, title, level, class and tree, race, guild and rank, zone, item level, target, health, power, buffs |
| A creature | Face, name, level, kind, elite or rare tag, health, quests, facts |
| An item | Icon, name, quality, numbers, stats, effects, set, where it is from, comparison |

## 5. Aurora's tooltips

- The switch "Enable Aurora Tooltip" disables the AddOn `DaylightUI_Tooltip` for the character and asks for a reload. Switching it off brings DaylightUI's back after a reload.
- A player's card has the faction's crest at the top right, about 200 x 200 at 12 percent, running off the edge. Elites and rares have the game's dragon. Items have a texture of cloth, leather, mail or plate.
- With it on, `API.TooltipStyle()` is nil and no painter runs.

All verified (local). The same is true of PrettyTooltip as an AddOn of its own.

## 6. What is secret in a fight

A secret value is one that the game lets an AddOn show but not read.

| Call | Secret |
| --- | --- |
| `UnitIsPlayer`, `UnitClassification` | Not marked secret |
| `UnitClass`, `UnitClassBase`, `UnitRace`, `UnitPVPName`, `UnitCreatureType` | When the unit's identity is restricted: not player-controlled and not in your group |
| `UnitIsAFK`, `UnitIsDND` | While chat is locked down |
| `C_UnitAuras.GetAuraDataByIndex` | In a fight; it also raises an error without access to the unit's auras |
| `GetWidth` and the like of a tooltip | When it is anchored to something secret |
| `C_Item.GetItemIconByID`, `C_Spell.GetSpellTexture` | The results are not marked secret |

- `C_Secrets.ShouldUnitIdentityBeSecret(unit)` answers beforehand.
- Nine pictures can share one mask and be tinted in the game: `CreateMaskTexture` and `AddMaskTexture` cut the shape, `SetDesaturated` makes gray, `SetVertexColor` colors.
- `TooltipDataProcessor.AddTooltipPostCall` runs after the game filled a tooltip. It is in Blizzard's code, not in the docs.

All verified (Blizzard source).

## Probes

| Try | It answers |
| --- | --- |
| `/dump C_AddOns.GetAddOnLocalTable("Lustre")` with `AllowAddOnTableAccess: 1` in a test build | Whether a pack can do without a global name |
| `/dump C_Traits.GetGroupDisplayInfoByTreeID(C_Traits.GetConfigInfo(C_ClassTalents.GetActiveConfigID()).treeIDs[1])` on each class | The names and the order of the trees |
| A painter that prints `info.kind` and `parts.panel.chrome`, in the open and in a dungeon | When the card is only a frame |

## Open questions

The probes above. None blocks a plan: each has a way that works if the answer is no.

## Sources

- `bun run api` and `bun run api:grep`, build 1.60.1.71427.
- DaylightUI's `API.md`, sections Class icons, Tooltips and Paint; `Specs.lua`; `DaylightUI_Tooltip/Rich/`. DaylightAurora's `Tooltip/`.
- This repository: `scripts/addons.ts`, `.github/workflows/_publish.yml`, `scripts/textures.ts`, `scripts/blp.ts`.
