# ADR-0096: Lightning Bug's Copy selects all, and Escape closes the window

- **Status:** Accepted
- **Date:** 2026-12-21
- **Decided by:** Owner (a styled window; Copy selecting all of the error and copying it if possible); agent (no `CopyToClipboard` until a test proves it, and how Escape closes the window; reversible, low risk)
- **Related:** [ADR-0014](ADR-0014-lightning-bug-architecture.md), [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md), [ADR-0022](ADR-0022-lightning-bug-replaces-buggrabber.md), [ADR-0055](ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md), [ADR-0105](ADR-0105-lightning-bugs-window-takes-daylightuis-look.md) (the look), [research 27](../research/27-copying-to-the-clipboard-from-addon-code.md)

## Context

The owner asked for three changes to Lightning Bug's error window:

1. A styled window instead of a plain dark frame with a gold edge.
2. "Clicking the Copy button should select all of the text for the error displayed and copy it to the user's clipboard if possible."
3. "The text after clicking copy says to press ESC afterwards, which appears to do nothing." Escape in the report box only cleared its focus.

The first look this record gave the window was replaced by ADR-0105, and is left out here. Copy and Escape stand.

`CopyToClipboard` is flagged `HasRestrictions` and `SecretArguments = "AllowedWhenUntainted"` in the pinned docs, and a community wiki calls it secure-only. Whether AddOn code may call it on Forever is not known ([research 27](../research/27-copying-to-the-clipboard-from-addon-code.md)).

Adding a frame to `UISpecialFrames` makes Escape close it, but writes into a Blizzard table, which taints (ADR-0016).

## Decision

**Copy.** Copy will put the selected problem's report back in the box (when the Report link was showing), select all of it (`HighlightText()`), focus the box (`SetFocus`) and show "Press Ctrl+C to copy." ("Press Command+C to copy." on a Mac client). The hint no longer mentions Escape. Report's hint is the same.

**No `CopyToClipboard`.** No shipped AddOn will call `CopyToClipboard` until an in-game test shows that AddOn code may call it out of combat without a blocked or forbidden action, and that the text pastes. A spec fails if any Lightning Bug file calls it. If such a test passes, a new ADR may add a one-click copy out of combat, keeping the selected box as the fallback.

**Escape.** Escape will close the window, without `UISpecialFrames`:

- In the report box, `OnEscapePressed` clears its focus and closes the window. The box has the keys while it has focus, so this needs no restricted call and works in combat.
- Elsewhere the window frame takes keyboard input (`EnableKeyboard(true)`) with `SetPropagateKeyboardInput(true)`, so every key but Escape reaches the game. On Escape it turns propagation off for that one press, closes the window and turns propagation back on a frame later. If propagation does not read back false, the keyboard goes off and the game gets the key.
- `SetPropagateKeyboardInput` has `HasRestrictions` and `EnableKeyboard` is `IsProtectedFunction`, so the keyboard is on only while the window shows, outside combat and outside every AddOn restriction but Chat. It goes off at `PLAYER_REGEN_DISABLED` (before lockdown) and when a restriction starts, and comes back a frame after combat or the restriction ends (never inside `ADDON_RESTRICTION_STATE_CHANGED`). In combat, Escape in the report box, the close button and `/lbug` still close it.
- Escape the game needs goes to the game: a cast or channel, a spell waiting for a target, a popup that closes on Escape, the game menu or the settings window.

## Consequences

- Copying still takes one key press. The hint tells the player which.
- Escape now does what the player expects, and the old "then Escape" hint is gone. In combat, Escape outside the report box goes to the game: the window stays until it is closed another way.
- The in-game checklist has rows for Copy and Escape.

## Alternatives considered

- **Call `CopyToClipboard` in `pcall` and fall back.** Lost: a blocked call is not a Lua error, `pcall` cannot see it, and the game would blame Lightning Bug with "Interface action failed" on every Copy (research 27).
- **`UISpecialFrames`.** Lost: writing into Blizzard's table taints it.
- **Only the report box's `OnEscapePressed`.** Lost on its own: Escape would do nothing unless the box had focus. Kept as part of the decision because it also works in combat.
