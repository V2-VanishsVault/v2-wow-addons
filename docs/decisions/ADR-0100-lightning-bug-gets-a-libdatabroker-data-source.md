# ADR-0100: Lightning Bug gets a LibDataBroker data source, with the libraries embedded after Capture.lua

- **Status:** Accepted
- **Date:** 2026-12-21
- **Decided by:** Owner (Lightning Bug shows in broker displays); agent (a "data source" with the error count, embedding LibStub, CallbackHandler-1.0 and LibDataBroker-1.1 in Lightning Bug, the load order, creating the object at load, the failure limit; reversible)
- **Related:** [ADR-0014](ADR-0014-lightning-bug-architecture.md), [ADR-0020](ADR-0020-lightning-bug-loads-before-the-library.md), [ADR-0022](ADR-0022-lightning-bug-replaces-buggrabber.md), [ADR-0028](ADR-0028-embed-libsharedmedia-callbackhandler-and-libdatabroker.md), [ADR-0091](ADR-0091-embed-libdbicon-for-the-minimap-button.md), [ADR-0092](ADR-0092-use-common-community-libraries.md), [ADR-0097](ADR-0097-lightning-bugs-button-gets-a-right-click-menu-with-lock-and-move.md), [THIRD-PARTY.md](../THIRD-PARTY.md)

## Context

The owner, 2026-12-21: "I already have XIV_Databar Continued. It shows data broker addons. I see [the button of another AddOn of ours] on there, but there is no Lightning Bug data broker button."

A **broker display** (XIV_Databar Continued, Titan Panel, ChocolateBar and others) is an AddOn that draws a bar of small entries. Each entry is a **data object** another AddOn registers with LibDataBroker-1.1 (LDB), a tiny shared table of fields: `type`, `label`, `icon`, `text`, `OnClick`, `OnTooltipShow`. A "launcher" is only a button; a "data source" also has a `text` the display shows and updates. Lightning Bug registered nothing.

LDB needs LibStub and CallbackHandler-1.0. Lightning Bug must work when the AddOns that bring those are broken or off (ADR-0014, ADR-0020, ADR-0022), and it loads before every other AddOn (the `!` in its folder name, no `OptionalDeps`). So it cannot borrow their copies at load time.

## Decision

### 1. A data source showing the error count

- We will register one LDB object named "Lightning Bug", `type = "data source"`, `label = "Lightning Bug"`, `icon` the AddOn-list icon `Media\icon.png` (made for small sizes, ADR-0053).
- Its `text` is this session's errors since the last Clear all, `Store.ErrorsSinceClear()`, the count the button's `errors` mode uses: `0`, `1 error`, `3 errors`.
- The text follows that count without polling: `Button.Update`, which runs after every drain and every Clear all (window, `/lbug clear`, the menu), ends by calling `Broker.Update`.
- `OnClick`: the left button toggles the error window; the right button opens the bug button's context menu (ADR-0097, `Button.OpenMenu(owner)`, which now takes the region to open at) at the display's frame. Without `MenuUtil` it locks and unlocks, as the button does.
- `OnTooltipShow`: "Lightning Bug", the count ("2 errors since login or the last Clear all", or "No errors ..."), the unread count when there is one, the blocked explanation while blocked, then "Left-click: open errors. Right-click: options."
- No setting to hide it: every display already lets players hide an entry. No minimap button: Lightning Bug has its own movable bug button. (ADR-0102 added one the same day.)

### 2. Embed the libraries in Lightning Bug, after Capture.lua

- We will embed LibStub, CallbackHandler-1.0 (minor 8) and LibDataBroker-1.1 (minor 4) in `addons/!LightningBug/Libs/`, with the library `.lua` and `.xml` files byte for byte as upstream has them, each with its license or notice file (LibStub's `NOTICE.txt`, CallbackHandler's `LICENSE.txt`, LDB's `NOTICE.md`). They are the files ADR-0028 approved. LibStub keeps one shared copy of each library, whichever AddOns bring it.
- `!LightningBug.toc` lists them right after `Version.lua` and `Capture.lua`, so our error handler is installed before any library code runs, and an error in a library is caught like any other. The `## X-License` line names each library's license.
- `Broker.lua`, after `Window.lua`, creates the object when it loads (not at `PLAYER_LOGIN`): some displays look for objects once, when they load. Everything in it runs inside `pcall`. A failure sets `Broker.error`, counts in `Capture.internalErrors` and leaves no object; capture, the button, the window and the login lines carry on.
- `Capture.lua`, `Store.lua`, `Text.lua`, `Report.lua` and `Button.lua` still use only the WoW API. `Button.lua` only calls `ns.Broker.Update` when the broker exists.

### 3. A display that raises errors cannot start a loop

Setting `text` runs the displays' LDB callbacks. An error in one goes to our handler, the next drain counts it, the count changes, the text is set again, and the display raises again: one error per frame for ever. So an update during which a new error reached our queue (or that raised itself) counts as failed, and after three failed updates in a row (`Broker.MAX_FAILURES`) the text stops following the count for the rest of the session (`Broker.stopped`). A successful update starts the count again, so separate one-off display errors in a long session never add up. Clicks and the tooltip still work; once stopped, the tooltip says the text stopped updating, and `/lbug status` says so too (`Broker.Problem`, which also reports a missing broker object and `Broker.error`).

## Consequences

- Broker displays show Lightning Bug with a live error count.
- Lightning Bug ships three small third-party files (about 16 KB) and its packaged `LICENSE` lists their notices (the build finds them under `Libs/`). Linters, StyLua and the Lua parse already skip `Libs/`.
- Lightning Bug now creates the global `LibStub` when it is the first AddOn to load it, as every AddOn embedding it does (the Lua rules already allow it). The LDB copy that runs is the newest any AddOn ships, so another author's update can change it (ADR-0092).
- LDB's missing upstream license is a release check, as ADR-0028 asked.
- `window_look_spec.lua`'s clipboard scan reads the `.toc`'s backslash paths as slashes.
- **What only the game can show:** the entry in XIV_Databar Continued (and whether that display shows data sources' text or needs the entry turned on in its own options), the icon at its size, the menu's place when opened from a bar, and that a display's error does not repeat for ever.

## Alternatives considered

- **Use LDB only when another AddOn provides it** (`LibStub("LibDataBroker-1.1", true)` at `PLAYER_LOGIN`, no embed). No new files, but no broker entry without such an AddOn, and Lightning Bug would depend on that AddOn being healthy, which is what ADR-0014 rules out for anything players rely on to find errors. Lost.
- **A "launcher".** Simpler, but displays then show only the name; the error count is what makes the entry worth having. Lost.
- **List the libraries before `Capture.lua`.** Load order is the whole point of ADR-0020: an error in a library would happen before our handler exists. Lost.
- **Create the object at `PLAYER_LOGIN`.** Fine for displays that listen for new objects, but a display that only scans when it loads would miss it. Creating it at load is just as guarded. Lost.
- **A setting to hide it.** Displays already do this. Not added.
