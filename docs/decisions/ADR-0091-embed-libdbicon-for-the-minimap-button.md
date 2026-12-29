# ADR-0091: Embed LibDBIcon-1.0 for the minimap button

- **Status:** Accepted
- **Date:** 2026-12-21
- **Decided by:** Owner (use LibDBIcon; download the official release; embed it unmodified despite the license conflict); agent (the wiring, reversible)
- **Related:** [ADR-0019](ADR-0019-sources-policy-for-agents-and-contributors.md), [ADR-0028](ADR-0028-embed-libsharedmedia-callbackhandler-and-libdatabroker.md), [ADR-0092](ADR-0092-use-common-community-libraries.md), [ADR-0102](ADR-0102-lightning-bug-gets-a-minimap-button.md) (Lightning Bug's button), [research 26](../research/26-minimap-game-windows-and-icon-sets.md), [THIRD-PARTY.md](../THIRD-PARTY.md)

## Context

We had written a minimap button of our own, for an AddOn of an earlier project. On 2026-12-21 the owner asked why it was not built on LibDBIcon-1.0, the library most AddOns use for minimap buttons, and chose to switch to it. Lightning Bug is the AddOn here that uses it (ADR-0102).

What matters about LibDBIcon:

- **Button collectors find it.** Minimap button collector AddOns (the ones that gather every AddOn's minimap button into one bar or menu) look for frames named `LibDBIcon10_<name>`, or ask LibDBIcon for its list. An unnamed button of our own is invisible to them.
- **Players know how it behaves.** Drag around the rim, the same tooltip placement, the same lock and hide settings as every other AddOn's button.
- **It is small.** It is one Lua file of 20,532 bytes. It needs LibStub, CallbackHandler-1.0 and LibDataBroker-1.1, and it draws a LibDataBroker object.

What it costs:

- **Two global names.** It creates a named Button, `LibDBIcon10_<name>`, parented to `Minimap`, and one shared named GameTooltip, `LibDBIconTooltip`. Our rules avoid named frames. These two come from the library, not from our code.
- **Blizzard-style art.** The button uses Blizzard's tracking border and minimap background textures.
- **A hook on `Minimap`.** At load it calls `Minimap:HookScript("OnEnter")` and `("OnLeave")`, for its fade-on-hover option. `HookScript` is a post-hook, which our taint rules allow.
- **An `OnUpdate` while dragging.** It sets one on drag start and clears it on drag stop.
- **A license conflict.** The CurseForge and WowAce project pages (<https://www.curseforge.com/wow/addons/libdbicon-1-0>, <https://www.wowace.com/projects/libdbicon-1-0>) state "Ace3 Style BSD". The release's own `LibDBIcon-1.0.toc` says `## X-License: All Rights Reserved`. The zip has no license file. There is no official source repository (`funkydude/LibDBIcon-1.0` on GitHub does not exist; mirrors are unofficial and out of date).

The owner approved downloading the official release from CurseForge (project 15552, file 9278071, v12.1.2, released 2026-10-21, author Funkeh, maintainer nebula169), and, told of the conflict, chose to embed it anyway and record both statements.

## Decision

### 1. Embed LibDBIcon-1.0 unmodified

- We will embed `LibDBIcon-1.0.lua` and `lib.xml` from the v12.1.2 release, byte for byte, in the `Libs/LibDBIcon-1.0/` folder of the AddOn that uses it, with a `NOTICE.md` that gives the source URLs, the version (LibStub minor 57), the CurseForge file id, the SHA-256 of the zip and of each file, the author and maintainer, "Changes: none", both license statements and this decision.
- The LibStub, CallbackHandler-1.0 and LibDataBroker-1.1 copies bundled in the zip are not taken: the AddOn's own copies load first.
- The `.toc` lists `Libs\LibDBIcon-1.0\lib.xml` right after LibDataBroker. Its `## X-License` line names the library and both statements.
- Like every file in `Libs/`, it is skipped by luacheck, StyLua, the Lua parse and the forbidden-API scan, and the package build lists its `NOTICE.md` in the packaged `LICENSE`.

### 2. Which license we go by

- We treat the project pages' "Ace3 Style BSD" as the license that applies, by the owner's decision. We do not invent a license text: the NOTICE quotes the two statements and nothing more.
- Before the first release, the owner decides whether that risk is acceptable, as ADR-0028 asked for LibDataBroker's missing license. Asking the author to correct the `.toc` is one way to settle it.

### 3. How we use it

- A thin layer of ours registers the LibDataBroker object at `PLAYER_LOGIN` with `LibDBIcon:Register(name, object, db)`. It is guarded: nothing happens when the library, the object or the saved table is missing, and an error goes to the error handler.
- We use only `Register`, `IsRegistered`, `GetMinimapButton`, `Show`, `Hide`, `Lock`, `Unlock` and `Refresh`. We do not draw over the button and do not fork it.
- The settings are saved in LibDBIcon's own format: `minimapPos` (degrees, 0 right, 90 top), `hide` and `lock`.
- **Never LibDBIcon's own default of 225 degrees:** that is where Forever puts the group finder eye (research 26, section 1). Each button gets a place of its own; Lightning Bug's is in ADR-0102.

## Consequences

- Button collector AddOns and players' habits work with our button.
- A third-party file creates two global names and hooks `Minimap`.
- A newer LibDBIcon in another AddOn wins through LibStub and draws our button too.
- The repository carries a second library whose license is unclear. THIRD-PARTY.md and the NOTICE record it, and it is a release check.
- **What only the game can show:** the button's look and place at every Edit Mode minimap size, that it takes clicks above the map, that a button collector AddOn finds it, and that the `Minimap` hooks cause no taint.

## Alternatives considered

- **Our own button.** Lost: collectors cannot find an unnamed button, and players expect LibDBIcon's behavior.
- **Our own button with a `LibDBIcon10_`-style name.** Lost: a fake name would pretend to be the library to collectors that ask the library for its list.
- **LibDBIcon from an unofficial GitHub mirror.** Lost: there is no official repository, and the mirrors are out of date.
- **Wait for the author to settle the license.** The owner chose to embed now and record the conflict.
- **Keep LibDBIcon's default of 225 degrees.** Lost: Forever puts the group finder eye there.
