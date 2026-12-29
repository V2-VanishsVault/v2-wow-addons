# The minimap, the game windows and icon files

Research note 26. Status: desk research, 2026-12-21. Nothing in this note was run in the game.

- **Checked against:** client 1.60.1 (Interface 16001), the pinned Blizzard UI source in `.cache/wow-ui-source/` (pin 1.60.1.71427), and `bun run api` (docs build 1.60.1.71427).
- **Built from:** read-only studies of a minimap button, the game windows on Forever and icon files, then the spot checks listed under Verification. They were made for an earlier project; the parts about that project's own code, budgets and settings pages are left out here.
- **LibDBIcon-1.0** (MINOR 57, bundled with another AddOn on this machine) was read to learn only. Nothing from it was copied for the note; the library itself is embedded in Lightning Bug since (see the addendum).
- `bun run api` needs `.cache/forever-api/index.json`, which a fresh worktree does not have. The studies ran it from the main checkout, which has the same build.

Paths in `Blizzard_*` folders are relative to `.cache/wow-ui-source/Interface/AddOns`. Other paths are relative to the repository.

Tags:

- **verified (Blizzard source)**: the pinned Blizzard UI source or API docs, with path and line.
- **verified (local)**: this repository, `bun run api`, or a number worked out from the repository's own formulas.
- **prior art**: another AddOn's code, read to learn.
- **unverified**: an inference, kept as a hypothesis for a probe.

## Summary

- **A minimap button is doable without touching Blizzard's frames.** An unnamed Button parented to `Minimap`, positioned by angle with `SetPoint`, is our own unprotected frame. verified (Blizzard source); unverified that `Minimap` never reports protected at run time.
- **`Minimap` is 198 by 198 units and Edit Mode scales its container, not its width.** A button's radius must be read from `Minimap:GetWidth()` each time. verified (Blizzard source), `Blizzard_Minimap/Mainline/Minimap.xml:56-63`, `Mainline/Minimap.lua:418-425`.
- **The rim is crowded at 57, 185, 225 and 310 to 320 degrees.** 150 degrees is clear. verified (Blizzard source).
- **Blizzard does not define `GetMinimapShape`.** It is a community convention read by minimap-button libraries. verified (Blizzard source), no match in the pinned source or the API docs; prior art.
- **Following the rim while dragging needs per-frame updates**, which our rules allow only as a named exception. verified (local), `.claude/rules/forever-lua.md:59`.
- **Forever has its own micro menu of 14 buttons**, without Achievements, the combined spells button or retail PvP. verified (Blizzard source), `Blizzard_MicroMenu/Camelot/MicroMenuContainerOverrides.lua:2-21`.
- **20 game windows are worth an icon on Forever.** Encounter Journal, Housing, retail PvP and the retail group finder do not load there. verified (Blizzard source).
- **AddOn code cannot open most game windows in combat**, and opening them out of combat leaves taint in the panel manager. verified (Blizzard source), `Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua:849-861`.
- **Whether the client makes mipmaps for AddOn TGAs is unknown.** No API or source mentions them. verified (local); the behaviour itself is unverified.

## 1. The minimap on Forever

| Fact | Source |
| --- | --- |
| `Blizzard_Minimap` loads the Mainline (family) `Minimap.lua` and `Minimap.xml` for every game type, then Camelot overrides for camelot: `Minimap.lua`, the compartment, the tracking button, the day and night frame | verified (Blizzard source), `Blizzard_Minimap/Blizzard_Minimap.toc` |
| `MinimapCluster` is a 256 by 256 frame at `LOW` strata, top right of `UIParent`, and an Edit Mode system | verified (Blizzard source), `Mainline/Minimap.xml:3-16`; `Blizzard_EditMode/Shared/EditModeSystemTemplates.xml:107-115` |
| `Minimap` is a `Minimap` widget named "Minimap", 198 by 198, centred in `MinimapContainer` | verified (Blizzard source), `Mainline/Minimap.xml:56-63` |
| Camelot masks the map with the `ui-hud-minimap-frame-generic-mask` atlas in both fixed and rotating modes | verified (Blizzard source), `Camelot/Minimap.lua:7-19, 31-60` |
| That mask is round | unverified: the atlas art is not in the source cache |
| Edit Mode's Size (50 to 200%) scales `MinimapContainer`; `Minimap`'s own width does not change | verified (Blizzard source), `Mainline/Minimap.lua:418-425`; `Blizzard_EditMode/Shared/EditModeSettingDisplayInfo.lua:143-154` |
| The zoom buttons sit at about (+88, -68) and (+72, -84) from the centre, about 310 to 320 degrees, shown only while the pointer is over the map | verified (Blizzard source), `Mainline/Minimap.xml:65-100`; `Mainline/Minimap.lua:253-268` |
| The day and night frame sits at (+55, +86) of the container, about 57 degrees, frame level 5 | verified (Blizzard source), `Camelot/Diel.lua:1-8, 49-56` |
| The news (external event) button sits near the left edge, about 185 degrees | verified (Blizzard source), `Camelot/Minimap.lua:62-66`; the angle is worked out, unverified on screen |
| Forever's Edit Mode preset anchors the group finder eye at (-68, -68) from `Minimap`'s centre: 225 degrees | verified (Blizzard source), `Blizzard_EditMode/Camelot/EditModePresetLayoutConstants.lua:69-73` |
| The tracking button, zone text, clock and mail indicator sit in the header above the map, not on its rim | verified (Blizzard source), `Mainline/Minimap.xml:25-45`; `Camelot/MinimapZoneTextButton.xml:9-12` |
| On camelot `AddonCompartmentFrame` is a dropdown under the clock, shown only when at least one AddOn registered and the `UserAddonsDisabled` game rule is off | verified (Blizzard source), `Camelot/AddonCompartment.xml:3-35`; `Mainline/AddonCompartment.lua:166-173` |
| The hybrid minimap is a child of `Minimap` at `BACKGROUND` strata, level 100, with its own circle mask; it does not change the map's size or parent | verified (Blizzard source), `Blizzard_HybridMinimap/Blizzard_HybridMinimap.xml:5-21` |
| None of `MinimapCluster`, `Minimap`, the compartment or the tracking button inherits a secure template | verified (Blizzard source), the XML files above |
| Whether `Minimap:IsProtected()` is true at run time, and what `roleset="minimap"` means | unverified; `IsProtected` can itself return a secret |
| `ToggleMinimap()` (a key binding) hides and shows `Minimap`; the tutorial and kiosk code hide the cluster; no camelot code reparents `Minimap` | verified (Blizzard source), `Mainline/Minimap.lua:154-167`; `Blizzard_FrameXML/Bindings_Camelot.xml:1235` |

### Secret values and combat

- `ScriptRegion:GetCenter` and `GetWidth` can return secrets when anchoring is secret, and `GetCenter` may return nothing. `Frame:GetEffectiveScale` can return a secret under the Scale aspect. `GetCursorPosition` has no secret flags. verified (local), `bun run api`.
- `SetParent`, `StartMoving` and `SetClampedToScreen` are flagged as protected in combat, but the flag only bites on protected frames. Our own button is not one, so `Show`, `Hide` and `SetPoint` on it work in combat. verified (local), `bun run api`; the in-combat behaviour is unverified.
- Moving `MinimapCluster` with `SetPoint` is ruled out: it is an Edit Mode system.

## 2. How a rim button is built

### Blizzard

- `MiniMapButtonTemplate` still loads for camelot. It nudges its icon on mouse down and expects a named frame with an `Icon` child. It has no drag along the rim. verified (Blizzard source), `Blizzard_Minimap/Shared/MinimapButtonTemplate.xml:3-17`, `MinimapButtonTemplate.lua:2-20`.
- Blizzard's own rim pieces use fixed offsets. verified (Blizzard source).

### LibDBIcon (prior art, learn only)

- A named Button per AddOn, parented to `Minimap`, `MEDIUM` strata and level 8, both fixed, 31 by 31, with a 50 by 50 border and an 18 by 18 icon. prior art.
- Position: an angle (default 225), placed at the map's half-width plus a few units. Square shapes clamp to the square's edge by quadrant. prior art.
- Drag: drag start sets an `OnUpdate` that reads the map's centre and the cursor divided by the map's effective scale, takes the angle, saves and repositions; drag stop clears it. Locking means not setting the drag scripts. prior art.
- It waits for `PLAYER_LOGIN` before the first placement, so AddOns that define `GetMinimapShape` have loaded. prior art.

### `GetMinimapShape`

- Blizzard defines no such function: no match in the pinned source, and `bun run api GetMinimapShape` finds nothing. verified (Blizzard source); verified (local).
- No AddOn installed on this machine defines it; several read it. verified (local).
- By convention it returns `"ROUND"`, `"SQUARE"`, or corner, side and tricorner names. prior art.
- Defining it ourselves would add a global, and the last AddOn to define it wins. verified (local), `.claude/rules/forever-lua.md` ("no new globals").

### Our rules

- No named frames, and no `OnUpdate` per widget. verified (local), `.claude/rules/forever-lua.md:59`.

## 3. The game windows on Forever

Forever is game type `camelot` in the `mainline` family. verified (local), [research 01](01-wow-forever-platform.md).

### The micro menu

Forever replaces the micro menu's button list. In order: Character, Professions, Spellbook, Talents, Legacy, Quest log, Housing, Guild, Group finder, Collections, Encounter Journal, Help, Shop, game menu. Each but Spellbook, Talents, Legacy and the game menu can be hidden by a game rule or a callback. verified (Blizzard source), `Blizzard_MicroMenu/Camelot/MicroMenuContainerOverrides.lua:2-21`. Which rules are active on live Forever is unverified.

### Per window

| Key | Window | How it opens | On Forever |
| --- | --- | --- | --- |
| `character` | Character | Micro button; `ToggleCharacter("PaperDollFrame")` | Yes. verified (Blizzard source), `Blizzard_UIPanels_Game/Camelot/CharacterFrame.lua:3-29` |
| `reputation` | Reputation (Character tab) | Binding; `ToggleCharacter("ReputationFrame")` | Yes. verified (Blizzard source), `Bindings_Camelot.xml:1197` |
| `currency` | Currency (Character tab) | Binding; `CharacterFrame:ToggleTokenFrame()`, which does nothing with no currencies | Yes. verified (Blizzard source), `Camelot/CharacterFrame.lua:98-104` |
| `pvp` | PvP rank (Character tab) | Binding `TOGGLECHARACTER4` | Yes, Forever only. verified (Blizzard source), `Bindings_Camelot.xml:1203` |
| `spellbook` | Spellbook | Micro button; `PlayerSpellsUtil.ToggleSpellBookFrame()` (load on demand) | Yes. verified (Blizzard source), `Blizzard_FrameXMLUtil/Mainline/PlayerSpellsUtil.lua:82-104` |
| `talents` | Talents | Micro button; `PlayerSpellsUtil.ToggleClassTalentOrSpecFrame()` | Yes. verified (Blizzard source), `PlayerSpellsUtil.lua:165-169` |
| `professions` | Professions | Micro button; `ToggleProfessionsBook()`, which opens `ProfessionsFrame` on Forever | Yes. verified (Blizzard source), `Blizzard_ProfessionsBook/Blizzard_ProfessionsBook_Bootstrap.lua:7-21` |
| `legacy` | Legacy (tree, reward track, challenges) | Micro button; `ToggleLegacySystemUI()`, which returns while Legacy renown is 0 | Forever only. verified (Blizzard source), `Blizzard_LegacySystem/Blizzard_LegacySystem_Bootstrap.lua:7-21` |
| `quest-log` | Quest log (inside the world map) | Micro button; `ToggleQuestLog()`, defined twice (which wins is unverified) | Yes. verified (Blizzard source) |
| `world-map` | World map | Binding; `ToggleWorldMap()` | Yes. verified (Blizzard source), `Blizzard_WorldMap.lua:1446-1452` |
| `guild` | Guild and communities | Micro button; `ToggleGuildFrame()` | Yes. verified (Blizzard source), `Blizzard_Game/Mainline/Game.lua:1-26` |
| `friends` | Social | Bindings; `ToggleFriendsFrame()` | Yes. verified (Blizzard source), `Blizzard_FriendsFrame/Camelot/FriendsFrame.lua:1264-1309` |
| `group-finder` | Group finder (vanilla style) | Micro button; `ToggleGroupFinderFrame()`, silent until its load-on-demand AddOn loads | Yes. verified (Blizzard source), `Blizzard_Game/Shared/Game.lua:74-89` |
| `collections` | Collections | Micro button; `ToggleCollectionsJournal()` | Yes. verified (Blizzard source), `Blizzard_Collections/Blizzard_Collections_Bootstrap.lua:14-33` |
| `bags` | Bags | Backpack button and bindings; `ToggleAllBags()` | Yes. verified (Blizzard source), `Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:2173` |
| `calendar` | Calendar | Minimap clock; `ToggleCalendar()` | Yes. verified (Blizzard source), `Blizzard_Calendar/Blizzard_Calendar_Bootstrap.lua:7-11` |
| `settings` | Options | Game menu; `SettingsPanel:Open()` | Yes. verified (Blizzard source), `Blizzard_Settings_Shared/Blizzard_SettingsPanel.lua:305-311` |
| `game-menu` | Game menu | Micro button; `ToggleGameMenu()` | Yes. verified (Blizzard source) |
| `shop` | Shop | Micro button and game menu; `ToggleStoreUI()` | The code loads; whether the shop is on for live Forever is unverified |
| `help` | Customer support | Micro button (hidden by default) and game menu; `ToggleHelpFrame()` | Yes. verified (Blizzard source), `Blizzard_HelpFrame/HelpFrame.lua:104-114` |

- **Not on Forever:** the Encounter Journal (its TOC allows only standard and classic), the Housing dashboard (standard only), the retail PvP window and the retail group finder (both exclude camelot), and Mythic+. verified (Blizzard source), each AddOn's `.toc`.
- **Achievements** open the Legacy window's challenges on camelot, so an achievements icon would repeat `legacy`. verified (Blizzard source), `Blizzard_AchievementUI/Camelot/Blizzard_AchievementUI.lua:1-23`.
- **Blizzard's own short list:** Forever's gamepad radial menu lists bags, calendar, character, collections, guild, legacy, group finder, the map, the game menu, professions, social, spellbook, shop and talents, among a few non-window actions. This is the best evidence of what Blizzard treats as basic on Forever. verified (Blizzard source), `Blizzard_Gamepad/UI/Radials/GamepadRadial.lua:612-790`.
- English display names were not checked: `GlobalStrings` is not in the cache. unverified.
- Optional extras if the set grows: macros, AddOns, Edit Mode, raid, chat channels, clock, skills, key bindings. unverified need.

## 4. Opening a game window from AddOn code

- **In combat every UI panel refuses.** `ShowUIPanel` and `HideUIPanel` first check that the game is out of combat or the caller is secure; otherwise they show the "interface action blocked" message and return. Blizzard's own comment says AddOns may no longer show or hide panels in combat. verified (Blizzard source), `Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua:849-861`.
- Whether `ADDON_ACTION_BLOCKED` also fires then is unverified.
- **Out of combat the call works**, but writes the panel manager's state from an AddOn path. verified (Blizzard source).
- **Bags are not panels.** Their open check reads only a game rule and whether panels may open, so an AddOn can open them in combat. verified (Blizzard source), `ContainerFrame.lua:163-170`. Taint from bag frames shown by AddOn code is unverified.
- **The game menu is worse.** `ToggleGameMenu()` runs the whole Escape chain, which stops casting and clears the target; from AddOn code that can be blocked while casting or targeting. `GameMenuFrame_Show()` skips the chain but is a panel call. Delegating a click to the game menu's micro button fails, because its click handler checks the pointer is over it. verified (Blizzard source), `Blizzard_GameMenuEsc/Blizzard_GameMenuEsc.lua:101-113`; `Blizzard_Game/Shared/Game.lua:6-12`. That `SpellStopCasting` and `ClearTarget` are protected on Forever is community knowledge: the Forever docs do not flag them. unverified.
- **Load-on-demand windows** (spells, professions, collections, Legacy, calendar, group finder) load their AddOn from our path the first time. On retail this is a known taint source. unverified on Forever.
- **A safer route to test:** a secure action button with `type = "click"` pointed at Blizzard's micro button, set up out of combat, clicks it from secure code. verified (Blizzard source), `Blizzard_FrameXML/SecureTemplates.lua:557-564`. Whether micro buttons accept it, and what to do for windows without a micro button (map, social, reputation, currency, PvP, calendar, options), is unverified.

## 5. Icon files: format and budgets

| Fact | Source |
| --- | --- |
| Every texture is white, strength in alpha; a 3D look is highlight and shade layers | verified (local) |
| `scripts/textures.test.ts` fails any texture kind but `shade` and `bar` that is not white | verified (local), `scripts/textures.test.ts` |
| The AddOn-list icons are baked color only because the AddOn list cannot tint | verified (local), `scripts/icons.ts`; ADR-0053 |
| `scripts/textures.ts` has distance-function helpers (circle, ring, rounded box, hexagon, segment, star), 4 by 4 supersampling, a TGA writer that refuses a size that is not a power of two, a PNG writer and a plan step that fails over budget before drawing | verified (local), `scripts/textures.ts` |
| `scripts/icons.ts` draws in a 64-unit space with a 2.5-unit margin and 8 by 8 supersampling | verified (local), `scripts/icons.ts` |
| Provenance hashing covers every `.tga` and `.png` under `addons/`, and the build packages a new folder with no change | verified (local), `scripts/check-provenance.ts`; `scripts/build.ts` |
| An uncompressed 32-bit TGA is 18 + 4 x width x height bytes: 4,114 at 32 pixels, 16,402 at 64 | verified (local), `scripts/textures.ts` |
| Mono, 20 icons at 32 and 64: 410,320 bytes. Two extra white layers for color: 820,640. Together 1,230,960, under 1.25 MiB (1,310,720) | verified (local), from the formula |
| As PNG, one sample glyph was 271 bytes (base) and 495 (highlight) at 32 pixels, 447 and 1,186 at 64 | verified (local), measured with the repository's PNG writer; other glyphs unverified |
| AddOn PNGs through `SetTexture` wait on an in-game check, which has no recorded pass; PNG works for `## IconTexture` | verified (local), ADR-0048 |
| `SetTexture(asset, wrapH, wrapV, filterMode)` takes `LINEAR`, `TRILINEAR` or `NEAREST`; Blizzard passes `TRILINEAR` only for map tiles and highlights | verified (local), `bun run api`; verified (Blizzard source), `Blizzard_MapCanvasDetailLayer.lua:68` |
| Nothing in the API docs or source mentions mipmaps | verified (local), `bun run api:grep Mipmap` |
| Whether the client builds mipmaps for an AddOn TGA under `TRILINEAR` | unverified |
| Whether 8-bit grayscale or run-length-encoded TGAs load and draw as alpha | unverified |
| A filtered texture shown at less than half its size skips texels and aliases, so one 64-pixel file is soft or noisy at 16 | verified (local), ADR-0053; the look at each size is unverified |
| 20 cells do not fill a power-of-two atlas without waste: 64-pixel cells need 512 by 256 | verified (local), from the formula |

## 6. A 3D look from white layers

- **The recipe:** a base layer tinted with a vertical gradient between two colors; a highlight (a lit rim weighted towards a top-left light, plus a top gloss) drawn `ADD`; a shade (the rim lit from the bottom right) tinted black; a drop shadow made from the base layer, tinted black at low alpha and offset, at no file cost. unverified look.
- Baked RGBA is cheaper and allows several hues, but cannot follow a color (a tint only darkens).
- A layered icon costs 2 to 4 texture regions. verified (local).

## Probes

All unverified until run in the game.

| Id | What | Pass when |
| --- | --- | --- |
| MB1 | A Button parented to `Minimap` at `MEDIUM` takes clicks above the hybrid minimap and the day and night frame | Clicks and drags reach it everywhere on the rim |
| MB2 | `Minimap:GetWidth()` and `GetCenter()` at every Edit Mode size, fixed and rotating | Never secret or nil; the button stays on the rim |
| MB3 | The Forever mask's shape | Round |
| MB4 | `Minimap:IsProtected()` out of and in combat | False, or our button's `SetPoint` still works in combat |
| IC1 | A 64-pixel TGA icon at 16 and 24 units, `LINEAR` against `TRILINEAR` | `TRILINEAR` clearly cleaner means the client makes mipmaps |
| IC2 | An 8-bit grayscale TGA and a run-length-encoded TGA | Both load and draw as alpha |
| IC3 | A three-layer icon at 16, 24, 32 and 64 units, in light and dark mode | The rim, gloss and shade read as 3D at 24 and up |
| IC4 | The same layers as PNG | Same look as TGA (rides on T1) |
| GW1 | A secure `type = "click"` button pointed at a micro button, in combat | The window opens with no blocked message |

## Verification

The studies' claims were spot-checked on 2026-12-21 against the pin:

- Confirmed: the day and night frame offsets (55, 86) in `Camelot/Diel.lua`; the group finder eye at (-68, -68) of `Minimap` in Forever's Edit Mode preset; `Minimap`'s 198 by 198 size and centre anchor; Forever's 14-button micro menu list; the panel manager's in-combat refusal and its comment; no `GetMinimapShape` anywhere in the pinned source.
- Confirmed: the byte totals (20 x 20,516 = 410,320; 20 x 2 x 20,516 = 820,640).
- Corrected: the icons study's estimates counted 18 icons where 20 were planned, and the totals here use 20.
- Still unverified: everything in the Probes table, English display names, which game rules are active on live Forever, the shop on Forever, and the taint effects in section 4.

## Addendum, 2026-12-21: LibDBIcon embedded

Later the same day the owner chose LibDBIcon-1.0 for minimap buttons ([ADR-0091](../decisions/ADR-0091-embed-libdbicon-for-the-minimap-button.md)). The note above still describes the own-code design it was written for.

- **What changed.** LibDBIcon v12.1.2 (LibStub minor 57) is embedded unmodified in `addons/!LightningBug/Libs/LibDBIcon-1.0/`, downloaded from CurseForge's file host (project 15552, file 9278071, released 2026-10-21). Only `LibDBIcon-1.0.lua` and `lib.xml` were taken; the zip's LibStub, CallbackHandler and LibDataBroker copies were not. verified (local), SHA-256 in its `NOTICE.md`.
- **It is the same library section 2 read as prior art:** minor 57, a named Button `LibDBIcon10_<name>` on `Minimap`, a named GameTooltip `LibDBIconTooltip`, `HookScript` on `Minimap`'s `OnEnter` and `OnLeave`, an `OnUpdate` only while dragging, `GetMinimapShape` read without `pcall`, default 225 degrees. verified (local), the embedded file.
- **License: the statements disagree.**
  - The project pages state "Ace3 Style BSD". official, <https://www.curseforge.com/wow/addons/libdbicon-1-0>, <https://www.wowace.com/projects/libdbicon-1-0>.
  - The release's own `LibDBIcon-1.0.toc` says `## X-License: All Rights Reserved`, and the zip has no license file. verified (local), the downloaded zip.
  - There is no official source repository: `github.com/funkydude/LibDBIcon-1.0` returns 404, and the mirrors found are unofficial and out of date. verified (local), checked 2026-12-21.
  - The owner chose to go by the project pages and record both (ADR-0091); it is a release check.
- **Probes MB1 to MB4 still apply** to the LibDBIcon button. MB3 matters less: LibDBIcon handles square shapes itself.

## Open questions

- Does any popular Forever minimap AddOn define `GetMinimapShape` with a square shape?
- Should the minimap button fade until the pointer is over the map, as many suites do?
- Is the secure click route (GW1) enough for windows that have a micro button, and what do the others use?
- When PNG lands, how small do the sets get across all 20 glyphs?

## Sources

- Related research: [01](01-wow-forever-platform.md) (Forever), [08](08-wow-rendering-capabilities.md) (filtering), [16](16-textures-gradients-animation.md) (white textures).
- ADRs: 0016, 0021, 0028, 0048, 0053, 0091.
- Blizzard UI source at the 1.60.1 pin:
  - `Blizzard_Minimap/Blizzard_Minimap.toc`, `Mainline/Minimap.xml`, `Mainline/Minimap.lua`, `Mainline/AddonCompartment.lua`, `Camelot/Minimap.lua`, `Camelot/Diel.lua`, `Camelot/AddonCompartment.xml`, `Shared/MinimapButtonTemplate.xml`;
  - `Blizzard_HybridMinimap/Blizzard_HybridMinimap.xml`;
  - `Blizzard_EditMode/Camelot/EditModePresetLayoutConstants.lua`, `Blizzard_EditMode/Shared/EditModeSettingDisplayInfo.lua`;
  - `Blizzard_MicroMenu/Camelot/MicroMenuContainerOverrides.lua`, `Blizzard_FrameXML/Bindings_Camelot.xml`, `Blizzard_FrameXML/SecureTemplates.lua`;
  - `Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua`, `Blizzard_GameMenuEsc/Blizzard_GameMenuEsc.lua`, `Blizzard_Game/Shared/Game.lua`;
  - each window's bootstrap or toggle file named in section 3, and `Blizzard_Gamepad/UI/Radials/GamepadRadial.lua`.
- LibDBIcon-1.0 MINOR 57 (prior art, read to learn only).
