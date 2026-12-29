# ADR-0097: Lightning Bug's button gets a right-click menu with lock and move

- **Status:** Accepted
- **Date:** 2026-12-21
- **Decided by:** Owner (a right-click menu with lock and unlock, moving while unlocked); agent (the entries, the default, the fallback; reversible, low risk)
- **Related:** [ADR-0014](ADR-0014-lightning-bug-architecture.md), [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md), [ADR-0022](ADR-0022-lightning-bug-replaces-buggrabber.md), `.claude/rules/forever-lua.md`

## Context

Lightning Bug's bug button opened the window on a left click, moved by dragging with the left button while unlocked, and a right-click locked or unlocked it with only a chat line to say so. The owner found that too obscure: nothing on screen showed that a right-click changed anything, or that the button could be dragged. The owner asked for a context menu on right-click with a lock and unlock option, and for the button to move only while unlocked.

The game has a menu system for this. Blizzard_Menu's `MenuUtil.CreateContextMenu(owner, generator)` opens a menu next to a frame and calls the generator with a root description, on which `CreateTitle`, `CreateCheckbox`, `CreateDivider` and `CreateButton` add entries (verified (Blizzard source), `Blizzard_Menu/MenuUtil.lua` and `MenuTemplates.lua` at the pin for client 1.60.1). Blizzard_Menu loads for every game type, `camelot` included (its `.toc` has `AllowLoad: Both` and only swaps variant files per game type), and the Forever UI calls it in many places (the AddOn list, chat, calendar). It is not in the API docs because it is FrameXML, not a C API. A checkbox keeps the menu open and refreshes it after a click (`MenuResponse.Refresh`). Nothing in Blizzard_Menu checks `InCombatLockdown`: its frames are not protected, and Blizzard opens the same menus in combat. `.claude/rules/forever-lua.md` names the Menu API for context menus, called only, never written onto.

Lightning Bug must keep working when other AddOns are broken (ADR-0014), and its button uses only the WoW API. A missing or failing Blizzard_Menu must not take the button's controls away.

## Decision

We will open a context menu on the bug button's right-click, built with `MenuUtil.CreateContextMenu`, with these entries in this order:

1. The title "Lightning Bug".
2. A "Lock position" checkbox, ticked while locked. Clicking it calls `Button.SetLocked`, which saves `LightningBugDB.settings.locked` and prints the same "button locked." or "button unlocked: drag it to move it." chat line as `/lbug lock` and `/lbug unlock`. The menu stays open.
3. A divider.
4. "Open errors": opens the window (`Window.Show`).
5. "Clear all": the same as the window's Clear all (`Store.Clear`, then the window refreshes and the button updates, so in `errors` mode it hides until the next error).
6. "Hide button": sets the `button` setting to `never` and says in chat that `/lbug button errors` brings it back. `/lbug button errors` (or `always`) is the show command.

Moving: the button drags with the left mouse button (`RegisterForDrag("LeftButton")`, `StartMoving`, `StopMovingOrSizing`) only while unlocked, and saves its place in `LightningBugDB.button`. A plain left click still opens or closes the window. The mouse-up that ends a drag is not taken as a click: a flag set at `OnDragStop` and cleared on the next frame swallows it, so moving the button never opens the window. A right-click no longer locks or unlocks by itself.

Default: unlocked (`locked = false`), as it was. The button was movable by default before this change, and a player who never opens the menu keeps the behaviour they had.

Tooltip: "Left-click: open errors. Right-click: options." and, only while unlocked, "Drag to move".

Fallback: `Button.HasMenu()` checks that `MenuUtil` is a table with a `CreateContextMenu` function. The call runs in `pcall`. When the menu is missing or raises an error (kept in `Button.menuError`), a right-click locks or unlocks the button as before, and the first time in a session one chat line says "the game's menu is not available, so a right-click locks and unlocks the button." The tooltip then says "Right-click: lock." or "Right-click: unlock." `/lbug lock` and `/lbug unlock` work either way.

Combat: the bug button is Lightning Bug's own plain `Button` frame, not built from a secure template and not anchored to a protected frame, so moving it, saving its place and opening the menu are allowed in combat. The menu's callbacks only touch Lightning Bug's own frames and data.

## Consequences

- The lock and the move are visible: the menu shows the lock state, and the tooltip says when the button can be dragged.
- Clear all and hiding the button are one right-click away without opening the window.
- Lightning Bug now reads one Blizzard FrameXML global, `MenuUtil`, added to `.luacheckrc`'s `read_globals`. It is type-checked and `pcall`'d, so a missing or changed Blizzard_Menu falls back to the old right-click.
- The tests stub `MenuUtil.CreateContextMenu` (`tests/stubs/wow.lua`, recording entries in `world.menus`); `tests/LightningBug/button_spec.lua` covers the menu, the lock, the drag, the click and the fallback. How the menu looks, its placement, the sound, the swallowed click after a drag and use in combat are checked in game.

## Alternatives considered

- **Keep the right-click toggle and only improve the tooltip.** Cheaper, but the owner asked for a menu, and a toggle with no visible state stays easy to trip over.
- **Our own drawn menu, or a UI library's.** Lightning Bug may not depend on a library (ADR-0014), and drawing our own menu is more code to keep working when things are broken. Blizzard's menu is already loaded and themed like the rest of the game.
- **`UIDropDownMenu`.** Old and known to spread taint (`.claude/rules/forever-lua.md`).
- **Locked by default.** Safer against moving the button by accident, but it changes what existing players have and hides the move until they find the menu. The checkbox makes locking one click.
- **Shift-drag only, or drag with the right button.** Less discoverable than a drag that the tooltip names, and the right button now opens the menu.
- **Leave "Hide button" out.** It is useful while testing other AddOns, and `/lbug button errors` already exists to bring it back, which the chat line names.
