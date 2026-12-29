# ADR-0020: Lightning Bug loads before every other AddOn and adds no BugGrabber display hooks yet

- **Status:** Superseded by ADR-0022
- **Date:** 2026-12-17
- **Decided by:** Agent (reversible, low risk)
- **Related:** ADR-0003, ADR-0014 (superseded by this ADR), ADR-0016, [research 10](../research/10-error-catcher-technical.md)

## Context

ADR-0014 set Lightning Bug's architecture. Writing the AddOn showed that one line of it works against its own goal, and left two details open.

- ADR-0014 first allowed `## OptionalDeps:` for a UI library too. An optional dependency still changes the load order: when it is installed, the game loads it **before** Lightning Bug. Errors raised while its files load would then never reach Lightning Bug. A broken library is exactly the case ADR-0014 says Lightning Bug must handle (research 10, section 5: "the capture file is the first file in the TOC").
- The window is built the first time the player opens it, long after login. It can check then what else is loaded.
- Research 10 (section 4) describes two optional BugGrabber extras for display mode: the `## X-BugGrabber-Display:` field, and firing the `"BugGrabber.DisplayRegistered"` event. The field needs a global object with a `FormatError` method, and BugGrabber honours only the first AddOn that declares it. `!LightningBug` sorts before BugSack, so declaring it would take `/buggrabber <n>` formatting away from BugSack without asking.

## Decision

Everything in ADR-0014 stands, with these changes and additions:

- We will **not** list any UI library or suite in Lightning Bug's `.toc`. The `!` in the folder name makes Lightning Bug load before them. `Window.lua` checks what is loaded when it builds the window, and uses plain frames when a check fails.
- We will keep `## OptionalDeps: !BugGrabber`, so BugGrabber, when installed, loads first and keeps the handler slot.
- We will load `Version.lua`, then `Capture.lua`, first. `Capture.lua` installs the handler at file scope, before any other file of Lightning Bug can fail.
- We will not declare `## X-BugGrabber-Display:` and will not fire `"BugGrabber.DisplayRegistered"` for now. Lightning Bug's only globals stay `LightningBugDB` and its slash-command entries. A later setting may add them, with an ADR.
- Suppressing Blizzard's error window is the opt-in setting `chain` (`/lbug chain off`): Lightning Bug then stops passing errors on to the handler it replaced. That also stops Blizzard's client log for Lua errors, so it stays off by default.

## Consequences

- Lightning Bug catches errors raised while other AddOns and their libraries load.
- A failure elsewhere never keeps the window from opening: it falls back to plain frames.
- Players who use BugSack keep `/buggrabber <n>` formatting and BugSack's role. Lightning Bug shows BugGrabber's errors next to it.
- BugGrabber still prints its own chat links while BugSack is absent, because nothing tells it a display exists. That is noisy but harmless.

## Alternatives considered

- **Keep an optional dependency on a UI library:** the window would always find it ready, but Lightning Bug would miss the library's own load errors.
- **Declare `## X-BugGrabber-Display:` now:** it quiets BugGrabber's chat links, but it silently takes over `/buggrabber <n>` from BugSack and adds a global.
