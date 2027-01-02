# V2 WoW AddOns

<!-- Keep this file under about 150 lines. Detail belongs in .claude/rules, skills and docs/. -->

Four World of Warcraft: Forever AddOns and two optional packs in one public repository, each checked, versioned and released on its own (ADR-0011, ADR-0133). An **AddOn** is a folder the game loads through its `.toc` file. Claude Code is the only agent tool here (ADR-0010): do not add `AGENTS.md`, `.agents/`, `.cursor/`, Copilot files or `.mcp.json`.

| AddOn | Folder | What it is | Scope |
| --- | --- | --- | --- |
| Lustre | `addons/Lustre/` | A plugin for DaylightUI: bar textures, animations, V2 Color Palette swatches beside the color picker, a Color page that puts V2 gradients on the accent, borders and bars, gradient palettes, a Textures page with 3D looks for the bars, a Borders page, a Portraits page with rings, images and animated circles, an Arrows page, the Info Bar with a page of its own, Day and Night, a sun on an arc, Flights with pictures and a postcard on landing (ADR-0199), a Cursor page, Banners and Scenes, a Cast Bar page, a Shapes page, Presets, and weather and holiday decorations on the frames (ADR-0103, ADR-0104, ADR-0106, ADR-0107, ADR-0109, ADR-0110, ADR-0113, ADR-0116, ADR-0118, ADR-0119, ADR-0120, ADR-0126, ADR-0127, ADR-0132, ADR-0137, ADR-0141, ADR-0143; plan: [docs/plan/lustre.md](docs/plan/lustre.md), ADR-0147, ADR-0148, ADR-0149, ADR-0150, ADR-0155, ADR-0157, ADR-0158, ADR-0159, ADR-0160, ADR-0161, ADR-0162, ADR-0163 to ADR-0171, ADR-0203, ADR-0204, ADR-0208 to ADR-0211, ADR-0214 to ADR-0221) | `lustre` |
| Lustre Circles | `addons/LustreCircles/` | An optional pack for Lustre, data only: 17 more circles, so that each talent tree has one. Loads on demand (ADR-0152, ADR-0161, ADR-0171) | `lcircles` |
| Lustre Postcards | `addons/LustrePostcards/` | An optional pack for Lustre, data only: painted pictures of 58 flight points for Flights. Loads on demand (ADR-0152, ADR-0199, ADR-0212, ADR-0223; plan: [docs/plan/flights.md](docs/plan/flights.md)) | `lcards` |
| Guide Tandem | `addons/GuideTandem/` | A plugin for DaylightUI: the player's guide AddOn (Polestar, RestedXP, Guidelime, Zygor Guides or Azeroth Pilot Reloaded, one at a time) in DaylightUI's look, and the quest list as a second tab on its window. Only files in `Guides/` may name a guide AddOn (ADR-0121, ADR-0122, ADR-0123, ADR-0124, ADR-0151, ADR-0173, ADR-0205, ADR-0221) | `tandem` |
| Sundry | `addons/Sundry/` | A plugin for DaylightUI: small helpers that neither it nor its plugins have, each off at the start. One file for each, and a page made from what they register (ADR-0145, ADR-0183, ADR-0194, ADR-0206, ADR-0207, ADR-0221; plan: [docs/plan/helpers-addon.md](docs/plan/helpers-addon.md)) | `sundry` |
| Lightning Bug | `addons/!LightningBug/` | Error catcher with a glowing bug button; replaces BugGrabber. Works alone, and takes DaylightUI's look when it is there (ADR-0003, ADR-0022, ADR-0105, ADR-0146, ADR-0156, ADR-0172, ADR-0191, ADR-0200, ADR-0201, ADR-0202, ADR-0205, ADR-0221) | `lbug` |

Each AddOn folder has its own `CLAUDE.md`, which loads when you work on files there. Goals: [docs/plan/BRIEF.md](docs/plan/BRIEF.md). What comes next: [docs/plan/PLAN.md](docs/plan/PLAN.md).

## Repository map

| Path | What lives there |
| --- | --- |
| `addons/<AddOn>/` | The AddOns. Lua is not compiled: the game runs the files the `.toc` lists, in order |
| `tests/<AddOn>/`, `tests/stubs/`, `tests/lib/`, `tests/run.lua` | Headless Lua tests run by LuaJIT against small WoW stubs (ADR-0017) |
| `tests/vendor/` | LibStub, CallbackHandler-1.0 and LibSharedMedia-3.0, unmodified. Only the fake DaylightUI of the specs loads them; they never ship |
| `scripts/` | Bun TypeScript: build, affected, dev-link, Git hooks, Lua parse, forbidden-API scan, wfg-sync, and the generators of textures, icons, data and Overview pages. `scripts/addons.ts` is the one list of AddOns |
| `tools/forever-api/` | Our Forever API lookup over Blizzard's pinned API docs (ADR-0018) |
| `tools/fonts/` | The font pins (`fonts.json`): URL, version, SHA-256 and license of every font file Lustre ships (ADR-0135) |
| `tools/v2-palette/` | Copies of the V2 Color Palette's files, under V2's own license (ADR-0023, ADR-0024) |
| `tools/v2-gradients/` | The gradient sampler that ships, not the full packs (ADR-0033, ADR-0037): `picks.json` (the ids), `sampler.json` (generated: their CSS values) and each pack's commercial license. The full packs are read only from the owner's catalog; `bun run check:gradients` refuses any other file here |
| `tools/lustre-art/` | Lustre's realistic portrait images and icon: the AI-made originals, their prompts, and the scripts that fit them to our drawings |
| `tools/info-bar-art/` | The Info Bar's realistic looks: the AI-made originals, their texts, and the script that cuts them into strips (ADR-0141) |
| `tools/bar-texture-art/` | The script that cuts Lustre's realistic bar textures from the Info Bar's pictures (ADR-0162) |
| `tools/day-arc-art/` | The scenes of Day and Night: the AI-made originals, their texts, and the script that cuts them (ADR-0143) |
| `tools/scene-art/` | The photoreal scenes of Banners and Scenes: the AI-made originals, their texts, and the script that cuts them (ADR-0167) |
| `tools/banner-art/` | Three photoreal banner styles: the AI-made originals, their texts, and the script that cuts them (ADR-0219) |
| `tools/cast-bar-art/` | The cast bar's decorations by school: the AI-made originals, their texts, and the script that cuts them (ADR-0195) |
| `tools/flight-art/` | The pictures of Flights and of Lustre Postcards: the AI-made originals, their texts, and the script that makes what ships (ADR-0199) |
| `tools/tooltip-art/` | The class pictures for tooltips, drafts that do not ship yet: the AI-made originals, their texts, and the script that draws the soft edge and the gold ! of quests (ADR-0188, ADR-0218) |
| `tools/lustre-arrows/` | Lustre's arrows: the owner's art, and the script that makes the gray layers (ADR-0113) |
| `tools/guide-tandem-art/`, `tools/lightning-bug-art/` | The pictures of Guide Tandem's and Lightning Bug's icons, and Lightning Bug's sound (ADR-0129, ADR-0131) |
| `tools/sundry-art/` | The picture of Sundry's icon, and the script that draws it |
| `tools/overview/` | The Overview pages (ADR-0128): the words for the game and the stores, the mascot art, the shared Lua |
| `types/` | LuaLS annotations (`---@meta`) for Forever gaps, and for `LustreAPI` |
| `examples/` | AddOns for authors who use what ours offer. Never packaged; `bun run dev:link --examples` links them |
| `docs/decisions/` | ADRs. `README.md` is the index; read it before proposing an architecture change |
| `docs/research/` | Research notes with source tags; `README.md` is the index |
| `docs/agents/` | Review checklist, the in-game smoke-test guide and the test run |
| `docs/store/` | The texts and icons for CurseForge and Wago, written by `bun run overview:build` |
| `docs/glossary.md` | Web terms mapped to Lua and WoW terms |
| `docs/WORKLOG.md` | Where the work stands, newest first |
| `learn/` | Planned (ADR-0036): public player docs, published to vanishsvault.com/learn. Not the internal `docs/` |
| `.cache/` | Gitignored downloads: Blizzard's UI source, wowforeverguides pages. Read them; never edit or commit them |
| `.claude/` | Rules, skills, subagents, settings and Claude Code hooks |

## Commands

Run from the repository root. `bun install` once installs Biome, StyLua, rumdl and the Git hooks.

| Command | Does |
| --- | --- |
| `bun run check` | Everything CI runs: lint, unit tests, Lua tests, AddOn checks, the V2 palette, gradient, texture, provenance, icon, Lustre data and Overview checks, repository checks |
| `bun run lint` | Biome, rumdl, luacheck, StyLua, the Lua 5.1 parse and the forbidden-API scan |
| `bun run lint:fix`, `bun run format` | Fix what the linters can fix |
| `bun run test` | Bun unit tests for `scripts/` and `tools/` (`bun test ./.claude/hooks` for the Claude Code hooks) |
| `bun run test:lua`, `luajit tests/run.lua <AddOn>` | Headless Lua tests: all, or one AddOn |
| `bun run check:addons`, `bun run build <AddOn>` | `.toc` and packaging checks; package one AddOn into `dist/` |
| `bun run affected <AddOn> <base-sha> <head-sha>` | Which AddOns a change touches |
| `bun run api <name>`, `bun run api:grep <pattern>` | Look up a Forever API; search Blizzard's UI source |
| `bun run api:fetch` | Download the pinned Blizzard source into `.cache/` (needs GitHub access) |
| `bun run dev:link`, `bun run dev:unlink` | Link the AddOns into the game. The owner runs these: they write outside the repository |
| `bun run wfg:sync` | Refresh the local wowforeverguides.com cache |
| `bun run textures:build`, `bun run check:textures` | Redraw Lustre's textures and their `Manifest.lua` from `scripts/textures.ts` and the files it imports; check the files on disk match |
| `bun scripts/icons.ts build`, `bun run check:icons` | Redraw the AddOn-list icons; check them |
| `bun scripts/circles/build.ts check`, `bun tools/lustre-art/fit.ts check`, `bun tools/lustre-arrows/build.ts check`, `bun tools/info-bar-art/build.ts check`, `bun tools/day-arc-art/build.ts check`, `bun tools/scene-art/build.ts check`, `bun tools/banner-art/build.ts check`, `bun tools/cast-bar-art/build.ts check`, `bun tools/flight-art/build.ts check`, `bun tools/tooltip-art/build.ts check` | Draw Lustre's class circles again, fit its realistic images again, draw its arrows again, or cut the Info Bar's looks, the scenes of Day and Night, the photoreal scenes, or the art of the cast bar, Flights and the tooltips again, and compare every pixel with the shipped files. Not part of `check`: run the one you changed |
| `bun scripts/circles/sheet.ts [--r <radius>] [design...]` | Draw the class circles, full and narrow, as the game shows them, into `dist/sheets/` |
| `bun scripts/cursor-textures.ts build`, `check`, `sheet` | Draw the Cursor page's textures again, compare them with the shipped files, or draw every look on snow, grass and in a cave into `dist/sheets/` |
| `bun scripts/arrow-layout-textures.ts build`, `check`, `sheet` | The same for the Ring and the Pill of the Arrows page, into `dist/sheets/arrow-layouts.png` |
| `bun scripts/banner-textures.ts build`, `check`, `sheet [style...]` | The same for the art of Banners and Scenes, into `dist/sheets/banners.png` |
| `bun scripts/frame-art-textures.ts build`, `check`, `sheet`; `bun scripts/festive-textures.ts build`, `check`, `sheet`; `bun scripts/shape-textures.ts build`, `check`, `sheet` | The same for the weather, for the festive decorations, and for the shapes of the unit frames |
| `bun scripts/circles/pack.ts build [id...]`, `check`, `draw`; `bun scripts/circles/pack-a-sheet.ts`, `pack-b-sheet.ts` | Draw and pin the circles of Lustre Circles; check the files; draw all again and compare (about two minutes); draw their sheets |
| `bun tools/bar-texture-art/build.ts build`, `check` | Cut the realistic bar textures and pin them; cut them again and compare (needs ImageMagick) |
| `bun scripts/sheet.ts bar`, `bun scripts/sheet.ts portrait` | Draw textures as the game shows them, on bars or portraits, into `dist/sheets/` |
| `bun scripts/info-bar-sheet.ts` | Draw the Info Bar's icons and looks as the game shows them, into `dist/sheets/` |
| `bun scripts/day-arc-sheet.ts` | Draw every border style on the arch, low arc and ring of Day and Night, on dark, snow and grass, and at tile size, into `dist/sheets/` |
| `bun scripts/scene-sheet.ts [scene...]` | Draw each photoreal scene at five moments over snow, grass and night, into `dist/sheets/` |
| `bun scripts/flight-window-sheet.ts [bare\|places\|joins]`, `bun scripts/buff-border-sheet.ts` | Draw the flight window and the postcard (without Lustre Postcards; every picture in the window; neighbors on a flight), or every border style on buff and debuff icons, into `dist/sheets/` (needs ImageMagick) |
| `bun scripts/shape-border-sheet.ts` | Draw Lustre's border styles on every end of the Shapes page, into `dist/sheets/shapes-lustre-borders*.png` |
| `bun scripts/presets-example-sheet.ts` | Draw the example of Lustre's Presets page with several looks, into `dist/sheets/presets-example.png` |
| `bun scripts/tooltip-card-sheet.ts` | Draw the dragon on the corner of a tooltip at each size, the soft portrait and round corners, into `dist/sheets/tooltip-card.png` |
| `bun scripts/thanks-card-sheet.ts` | Draw Sundry's thank-you card at several sizes, into `dist/sheets/` |
| `bun scripts/cast-art-sheet.ts [school...]` | Draw the cast bar's decorations as the game shows them, on dark ground, snow and grass, into `dist/sheets/` |
| `bun run lustre:build`, `bun run check:lustre` | Rewrite Lustre's `Data/` (the V2 palette as hex, gradients, gradient palettes, licenses) from `tools/v2-palette` and `tools/v2-gradients` with `scripts/lustre.ts`; check the files on disk match |
| `bun run overview:build`, `bun run check:overview`, `bun scripts/overview.ts mascot` | Write each Overview page and store text from `tools/overview/`; check them; remake the mascot pictures (needs ImageMagick) |
| `bun run welcome:build`, `bun run check:welcome`, `bun scripts/welcome.ts cut`, `bun scripts/welcome-sheet.ts` | Write the shared window, the tour and their words into each AddOn (ADR-0198, ADR-0221); check them, with `--release <AddOn>` also the pictures and the news; cut the pictures from the owner's screenshots; draw the start window, the card of the tour and the Overview pages into `dist/sheets/` |
| `bun run check:provenance` | The pinned pictures are the approved ones, V2 colors have their notice, and no shipped texture matches a file in the owner's reference folders (ADR-0051; missing folders are skipped) |
| `bun run fonts:fetch`, `bun run fonts:build`, `bun run check:fonts` | Download the pinned fonts and their licenses (needs network); write Lustre's `Fonts/Catalog.lua`; check hashes, licenses, the catalog and the budget |
| `bun run palette:sync --tokens <dir> --product <dir>`, `bun run check:palette` | Refresh `tools/v2-palette/` from the owner's V2 checkout, then run `bun run lustre:build`; check the copies |
| `bun run gradients:pick --max 6 [--preview <file>]`, `bun run gradients:build`, `bun run check:gradients` | Choose the gradient sampler from the owner's catalog (`picks.json`, `sampler.json`); refresh `sampler.json` from the catalog, then run `lustre:build` and `textures:build`; check they agree (no catalog needed). The catalog: `--catalog <dir>`, else `V2_GRADIENTS_CATALOG`, else `~/Developer/vanishs-vault/products/design-products/catalog` (ADR-0037) |

## Forever rules in brief

The full rules are in `.claude/rules/forever-lua.md`, which loads when you touch a `.lua`, `.toc` or `.xml` file.

- WoW: Forever is Classic content on the modern client (about the retail 12.1.5 API). Write modern code; Classic-era code usually fails.
- **Lua 5.1 only:** no `goto`, `//`, bitwise operators or `1LL`. luacheck and LuaJIT accept some of these; the Lua 5.1 parse catches them.
- `## Interface: 16001`. Detect the client with `WOW_PROJECT_ID == WOW_PROJECT_CAMELOT`, never `WOW_PROJECT_MAINLINE`. Keep a client check in one place per AddOn (Lightning Bug's `Client.lua`; ADR-0004).
- **Secret values** (ADR-0016): combat data an AddOn may display but not read. Health is always secret, power nearly always, auras and cooldowns under restrictions. Never compare, do arithmetic on, concatenate, measure or use one as a table key; pass it to a setter that accepts secrets. Check with `issecretvalue` before any other use.
- **Combat lockdown:** in combat, AddOn code cannot move, show, hide, resize or reconfigure protected frames. Queue the change until combat ends.
- **Taint** (ADR-0016): post-hook Blizzard code with `hooksecurefunc` or `HookScript`; never replace Blizzard functions or write fields onto Blizzard frames or tables; check `IsForbidden()` first.
- **Errors are never swallowed** (ADR-0117): Lustre, Guide Tandem and Sundry go through `ns.Try`, `ns.Report` and `ns.Guard`, Lightning Bug through `Capture.Try` and `Capture.Fault`. No bare `pcall` that drops the error.
- No `loadstring`, `RunScript`, `setfenv` or `getfenv` (ADR-0008). Actions are functions or named commands.
- Never trust memory for an API: check it with `bun run api <name>` (the `wow-api-lookup` skill).

## Sources (ADR-0019, ADR-0092, ADR-0093)

We use the community libraries AddOn developers commonly use instead of building our own (ADR-0092, which superseded ADR-0021), and everything else players run is our own work. Visual elements (glows, animations, bar effects, textures, icons) stay our own unless a common library offers more than ours and has an acceptable license (ADR-0093). Every third-party piece is listed in [docs/THIRD-PARTY.md](docs/THIRD-PARTY.md). Only Lightning Bug ships any: LibStub, CallbackHandler-1.0, LibDataBroker-1.1 and LibDBIcon-1.0, all unmodified (ADR-0028, ADR-0091, ADR-0100, ADR-0102; LibDBIcon's license statements disagree, see its `NOTICE.md`).

| Source | Read it? | Reuse code or text? |
| --- | --- | --- |
| The owner's own work (DaylightVault, StandardUI, StandardUI_Lab, `!BugVault`, Display Vault, Dream Arrows) | Yes | Yes |
| The owner's V2 Color Palette (`@v2/tokens` in the `vanishs-vault` repository) | Yes | Yes, through `bun run palette:sync`; its data keeps V2's license (ADR-0023, ADR-0024) |
| Blizzard's UI source and API docs | Yes, from `.cache/` | No. Never commit it; learn patterns only |
| DaylightUI, EllesmereUI | Yes, to learn | No |
| The guide AddOns Guide Tandem works with | Yes, to learn how to work with them. Never open `ZygorGuidesViewerForever/Licence.lua` | No |
| **ElvUI** | **No. Never open it** | No |
| BugGrabber, BugSack | Only to learn the names Lightning Bug detects (`!BugGrabber`, `BugSack`, the `BugGrabber` global) | No; Lightning Bug replaces them (ADR-0022) |
| Common community libraries (LibStub-loaded and widely embedded: LibDBIcon, LibSharedMedia, Ace3 pieces, LibEditMode and the like) | Yes | Yes: embed the whole library, unmodified, from its official source, with a short ADR and a THIRD-PARTY row (ADR-0092). For visual elements, only when it offers more than ours (ADR-0093). Never copy parts of one into our files |
| Library licenses (MIT, BSD, zlib, public domain; LGPL, no stated license or conflicting statements only when the owner approves it in an ADR, as ADR-0028 and ADR-0091 did; never All Rights Reserved alone) | Yes | Only as ADR-0092 says, unmodified, with their license file or a `NOTICE.md` beside them |
| wowforeverguides.com | Yes, from `.cache/` | No verbatim text: our own words plus a link |
| warcraft.wiki.gg and other community docs | Yes | Facts only, with a link |

All of our own work here is All Rights Reserved (ADR-0134): never put an open-source license or header on it. The one exception is the folder of the planned LibForeverSpells, which is MIT (ADR-0185).

## Working agreements

- **Teach the proper term.** The owner knows JavaScript, HTML and CSS and is learning Lua. When the owner uses a web term (props, component, CSS, event, deploy, hooks), name the proper Lua or WoW term once, say why it matters, then use it. [docs/glossary.md](docs/glossary.md) has the mapping; add a row when a new one comes up.
- **Say plainly when something is not doable**, and why. Don't quietly build a weaker version. PLAN.md's "What is and is not doable" table is the starting point.
- **Push back on ideas that are not best practice**, with details: what goes wrong, the better way, the trade-off. Then follow the owner's decision and record it.
- **Document as you go;** work can stop at any time.
  - Update [docs/WORKLOG.md](docs/WORKLOG.md) (newest first, ending with a `- Next:` line) after each milestone and before you stop.
  - Every decision, the owner's or yours, is an ADR (ADR-0001). The next number is the highest in [docs/decisions/README.md](docs/decisions/README.md) plus one; never fill a gap. Use the `record-decision` skill. Never re-argue an accepted ADR: supersede it with a new one.
  - Findings go in `docs/research/` with source tags.
- **Everything we use to make what ships is in the repository,** in `scripts/` or `tools/`: never only in a temp folder, never inside an AddOn folder (`check:addons` refuses it).
- Write plain English in short sentences. Define WoW and Lua jargon on first use. No marketing tone.
- Commands for the owner to run are for the fish shell: `set x (cmd)`, `set -x NAME value`, `; and`, no heredocs.
- The repository is public. No email address, account name, realm or character name goes into a file.

## Git

- Conventional Commits: `type(scope): subject`, subject lower-case, no period. Scopes are in `scripts/commit-scopes.ts`: `lbug`, `lustre`, `tandem`, `sundry`, `lcircles`, `lcards` (one per AddOn in `scripts/addons.ts`), plus `repo`, `ci`, `tools`, `docs`, `deps`, `release`, `agents`, `store`. The commit-msg hook checks it.
- Commit only when the owner asks. Never push to `main`. Never push, merge, tag or release unless asked.
- Releases go through release-please pull requests. Never tag by hand and never edit `## Version` or `Version.lua` (the `release-addon` skill).
- Never bypass Git hooks with `--no-verify`.
- One AddOn per change where you can; tooling changes are their own commits. Pull requests are squash-merged, so the title is the commit subject.
- End commit messages with the attribution line your tool gives you.

## Agent tooling

- **Rules:** `.claude/rules/forever-lua.md` (Lua, `.toc`, XML), `.claude/rules/docs-and-decisions.md` (everything under `docs/`).
- **Skills** (`/name`): `wow-api-lookup`, `secret-values-check`, `in-game-smoke-test`, `record-decision`, `forever-debug`, `forever-review`, `wfg-sync`; human-run only: `bump-blizzard-pin`, `release-addon`.
- **Subagents:** `lua-reviewer`, `taint-auditor`, `api-researcher` (read-only), `verifier` (runs `bun run check`), `docs-sync` (keeps the work log and indexes in step).
- **Claude Code hooks:** after each edit, `.claude/hooks/after-edit.ts` lints the file (luacheck and the Lua 5.1 parse, rumdl, or Biome) and reports problems back to you; fix them. At session start, `.claude/hooks/session-start.ts` prints the Blizzard pin, the cache state, the tools found and the work log's next step.
- "Hook" means three different things here. Say which: a **Git hook** (husky), a **Claude Code hook** (`.claude/settings.json`) or a **WoW hook** (`hooksecurefunc`).
