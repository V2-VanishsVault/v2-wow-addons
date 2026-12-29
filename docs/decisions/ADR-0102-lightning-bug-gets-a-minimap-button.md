# ADR-0102: Lightning Bug gets a minimap button through LibDBIcon

- **Status:** Accepted
- **Date:** 2026-12-21
- **Decided by:** Owner (Lightning Bug has a minimap button); agent (embedding LibDBIcon-1.0 in Lightning Bug, the default angle of 270 degrees, the controls and the failure handling; reversible)
- **Related:** [ADR-0014](ADR-0014-lightning-bug-architecture.md), [ADR-0020](ADR-0020-lightning-bug-loads-before-the-library.md), [ADR-0091](ADR-0091-embed-libdbicon-for-the-minimap-button.md), [ADR-0092](ADR-0092-use-common-community-libraries.md), [ADR-0097](ADR-0097-lightning-bugs-button-gets-a-right-click-menu-with-lock-and-move.md), [ADR-0100](ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md) (amended), [research 26](../research/26-minimap-game-windows-and-icon-sets.md), [THIRD-PARTY.md](../THIRD-PARTY.md)

## Context

ADR-0100 gave Lightning Bug a LibDataBroker "data source" and said: "No minimap button: Lightning Bug has its own movable bug button."

The owner, 2026-12-21: "We should provide a minimap button for Lightning Bug too."

A **minimap button** is a small round button on the rim of the minimap. Most AddOns draw it with LibDBIcon-1.0, which takes a LibDataBroker object (its icon, `OnClick` and `OnTooltipShow`) and a small saved table, and handles the drawing, the drag around the rim, the lock and the hide. Lightning Bug already has the data object LibDBIcon needs (ADR-0100).

The bug button shows only once an error is caught (its `errors` mode), so before any error there is nothing on screen that says Lightning Bug is there. A minimap button is always there, where players look for AddOn buttons.

Lightning Bug must keep working when other AddOns are off or broken (ADR-0014, ADR-0020), and it loads before every other AddOn. So it cannot borrow another AddOn's LibDBIcon, as ADR-0100 found for LibDataBroker.

## Decision

### 1. Embed LibDBIcon-1.0 in Lightning Bug

- `LibDBIcon-1.0.lua` and `lib.xml` (v12.1.2, minor 57) go byte for byte into `addons/!LightningBug/Libs/LibDBIcon-1.0/`, with a `NOTICE.md`. The license conflict and the owner's decision of ADR-0091 apply.
- `!LightningBug.toc` lists `Libs\LibDBIcon-1.0\lib.xml` right after `Libs\LibDataBroker-1.1\LibDataBroker-1.1.lua`, so after `Capture.lua`: an error raised while LibDBIcon loads is caught like any other. Its `## X-License` line names it with both license statements.
- LibStub keeps one copy per library, the newest. Lightning Bug loads first, so its copy draws the buttons of other AddOns too until a newer one loads.

### 2. Register the broker object at login

- `MinimapButton.lua`, after `Broker.lua`, registers `Broker.object` with `LibDBIcon:Register("Lightning Bug", object, db)` at `PLAYER_LOGIN`, from its own event frame. The button is `LibDBIcon10_Lightning Bug`, which collectors find. No AddOn compartment entry.
- The icon is the broker object's, the AddOn-list bug (`Media\icon.png`). Clicks and the tooltip come from the broker object: left-click toggles the window, right-click opens the bug button's menu (ADR-0097) at the minimap button, and the tooltip shows the count.
- Saved in `LightningBugDB.minimap`, LibDBIcon's own format: `minimapPos`, `hide`, `lock`. Shown by default. The table is made at login when missing, with `minimapPos` when absent, and kept (LibDBIcon writes `minimapPos` into it while the player drags). `Store.Load` drops a `minimap` value that is not a table.

### 3. The default angle is 270 degrees

- Research 26 found the rim crowded at about 57 (day and night), 185 (the news button), 225 (the group finder eye) and 310 to 320 degrees (the zoom buttons).
- 195 degrees was suggested; it lies 10 degrees from the news button, so the two would overlap. 270, the bottom of the map, is at least 40 degrees from each crowded spot. Whether anything below the map gets in the way is an in-game check.

### 4. Controls

- `/lbug minimap show`, `hide`, `lock`, `unlock` and `reset` (back to 270 degrees, keeping hide and lock); `/lbug minimap` alone says the state and the usage. `/lbug help` lists it. `/lbug lock`, `unlock` and `reset` stay the bug button's.
- The bug button's menu (ADR-0097) gains a "Show minimap button" checkbox after "Lock position", only while the minimap button exists.
- When the player has hidden both the bug button and the minimap button, the chat line for the second hide, `/lbug help` and `/lbug status` say how to bring either back (`/lbug button errors` or `/lbug minimap show`), and that `/lbug` opens the errors. Without LibDBIcon the line names only the bug button.

### 5. A failure never reaches capture, login or the bug button

- Every call into LibDBIcon runs inside `pcall`. A failure sets `MinimapButton.error`, counts in `Capture.internalErrors` and leaves no button; the settings still save. `/lbug minimap` and `/lbug status` say "minimap button: not available" with the reason.
- The menu's checkbox only calls `MinimapButton` functions that never raise, so a broken LibDBIcon cannot turn the bug button's menu off (`Button.menuError`).
- `Capture.lua`, `Store.lua`, `Text.lua`, `Report.lua` and `Button.lua` still use only the WoW API; `Button.lua` calls `ns.MinimapButton` only when it exists.

### 6. This amends ADR-0100

ADR-0100's "No minimap button" no longer holds. Everything else in ADR-0100 stays.

## Consequences

- Lightning Bug is visible on the minimap from login, before any error.
- Lightning Bug now ships LibDBIcon (about 21 KB) and its `NOTICE.md`; the package build lists the notice in the packaged `LICENSE`. LibDBIcon's disputed license is a release check, as ADR-0091 asked.
- LibDBIcon creates two global names when Lightning Bug loads it first: the button `LibDBIcon10_Lightning Bug` and the shared tooltip `LibDBIconTooltip`. It also post-hooks `Minimap`'s `OnEnter` and `OnLeave`. These come from the library (ADR-0091).
- The button uses Blizzard-style art, not the glowing bug button's ring.
- The specs load the real library: `tests/LightningBug/minimap_spec.lua`.
- **What only the game can show:** the button's place at 270 degrees at every Edit Mode minimap size and whether anything below the map covers it, the menu's place when opened from the minimap, a collector AddOn finding it, and no taint from the `Minimap` hooks.

## Alternatives considered

- **Keep no minimap button (ADR-0100).** The owner decided otherwise.
- **Use another AddOn's LibDBIcon when it is there.** No button without that AddOn, and Lightning Bug would depend on it being healthy (ADR-0014). Lost.
- **Draw our own button.** Collectors would not find it, and ADR-0091 already chose LibDBIcon for this. Lost.
- **195 degrees.** Overlaps the news button at about 185. Lost.
- **Hidden by default.** Players would not know it is there; the owner asked for it to be provided. Lost.
- **Show the checkbox even without LibDBIcon.** It would change a setting with nothing on screen to show for it. Lost: `/lbug minimap` still saves the settings.
