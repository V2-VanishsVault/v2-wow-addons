# Copying to the clipboard from AddOn code

Research note 27. Status: desk research, 2026-12-21. Nothing in this note was run in the game.

- **Checked against:** client 1.60.1 (Interface 16001), the pinned Blizzard UI source in `.cache/wow-ui-source/` (pin 1.60.1.71427), and `bun run api` (docs build 1.60.1.71427).
- **Why now:** the owner asked that Lightning Bug's Copy button copy the error to the clipboard "if possible" (ADR-0096). Earlier notes and ADRs said `CopyToClipboard` is for secure code only, from a community wiki; this note checks what the pinned docs actually say and what is still unknown.

Paths in `Blizzard_*` folders are relative to `.cache/wow-ui-source/Interface/AddOns`. Other paths are relative to the repository.

Tags:

- **verified (Blizzard source)**: the pinned Blizzard UI source or API docs, with path and line.
- **verified (local)**: this repository or `bun run api`.
- **community**: a third-party site, with URL.
- **unverified**: an inference, kept as a hypothesis for a probe.

## Summary

- **The API exists on Forever's client:** `CopyToClipboard(text, removeMarkup = false) -> length`, in the `Os` system. verified (Blizzard source), `Blizzard_APIDocumentationGenerated/OsDocumentation.lua:10-25`.
- **It is flagged, not forbidden.** `HasRestrictions = true` and `SecretArguments = "AllowedWhenUntainted"`. Neither flag says that AddOn code may never call it. verified (Blizzard source), same lines; verified (local), `bun run api CopyToClipboard`.
- **The docs do not say what "restricted" means for it.** Our API tool reads `HasRestrictions` as "limited while the client's AddOn restrictions are on (combat, encounters, keystones, PvP)", which suggests a call outside those may work. That is an inference from how the flag is used on other APIs. unverified.
- **`AllowedWhenUntainted` is about secret arguments only.** It says tainted code may not pass a secret. Lightning Bug's report text is never secret (it goes through `issecretvalue` first), so this flag alone would not stop a call. verified (Blizzard source) for the flag; unverified that it is the only check.
- **A community wiki says the function is protected** ("only be called from secure code"). The pinned docs carry no `IsProtectedFunction` flag for it, unlike `Frame:EnableKeyboard`, which does. The wiki may describe retail before Midnight, or be right for a reason the docs do not show. community, <https://warcraft.wiki.gg/wiki/API_CopyToClipboard>; verified (Blizzard source) that the flag is absent.
- **Blizzard's own UI calls it in about twenty places** (Edit Mode export, talent loadouts, the event trace, the chat frame's copy, tooltips), all from secure code. That shows the function works, not that AddOn code may use it. verified (Blizzard source), `bun run api:grep CopyToClipboard`.
- **Nothing in the repository proves either answer.** So Lightning Bug ships no call to it (ADR-0096); only a test in the game can answer.

## 1. What a blocked call would look like

A protected call from tainted code is not a Lua error: the game fires `ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN` and may show "Interface action failed because of an AddOn". `pcall` does not catch it. verified (local), `.claude/rules/forever-lua.md` (Combat lockdown); Lightning Bug already records these events (`addons/!LightningBug/Capture.lua`).

A call refused under `HasRestrictions` returns nothing, per the API tool's reading of the precondition ("when not met it returns nothing"). verified (local), `bun run api CopyToClipboard`. Whether it also fires an event is unknown. unverified.

So a probe has to watch four outcomes: a Lua error, a returned length, nothing returned, and a blocked or forbidden event. Then the owner pastes, because a returned length does not prove the text reached the operating system's clipboard. unverified.

## 2. Why Lightning Bug does not try it anyway

- A blocked call blames Lightning Bug in the game's own message and can add a problem to its own list (it records blocked actions). An error catcher that causes "Interface action failed" every time the player clicks Copy would be worse than the two-key copy it replaces.
- If the call works out of combat only, Copy would behave differently in and out of combat, and the hint would have to say so.
- The selected, focused EditBox works everywhere and needs one key press (Ctrl+C or Command+C). verified (local), `addons/!LightningBug/Window.lua` and `tests/LightningBug/window_look_spec.lua`.

## 3. Escape, from the same request

The owner also found that the old "then Escape" hint did nothing visible. Three ways to close a window with Escape were weighed for ADR-0096:

| Way | What it touches | Verdict |
| --- | --- | --- |
| Add the frame's name to `UISpecialFrames` | Blizzard's own table, read by `CloseSpecialWindows` (`Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua:21`, `:1108`) | Writing into a Blizzard table taints it (`.claude/rules/forever-lua.md`, Taint rule 4). Not used |
| The EditBox's `OnEscapePressed` | Our own EditBox; it gets keys only while it has focus | Used: no restricted call, works in combat |
| `EnableKeyboard`, `OnKeyDown` and `SetPropagateKeyboardInput(true)` on our own window frame, propagation off for the one Escape press | Our own frame. `SetPropagateKeyboardInput` has `HasRestrictions`; `EnableKeyboard` is `IsProtectedFunction` | Used out of combat and outside restrictions only |

verified (local), `bun run api SetPropagateKeyboardInput` and `bun run api EnableKeyboard`. Whether `EnableKeyboard(false)` on our own unprotected frame is ever blocked in combat is not known. unverified.

## Probes

| Probe | Asks | Expected | Gates |
| --- | --- | --- | --- |
| Not run yet | Out of combat, does `CopyToClipboard("clipboard probe")` from AddOn code error, return a length, return nothing, or fire `ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN`? Does the text paste? | Unknown | A one-click Copy in Lightning Bug's window |

## Open questions

1. **Can AddOn code put text on the clipboard with `CopyToClipboard` out of combat on Forever?** A test in the game answers it. If it passes with no blocked event, a later ADR may let Lightning Bug's Copy call it out of combat, keeping the selected EditBox as the fallback and in combat.
2. Does a refused call fire a blocked or forbidden event, or only return nothing? The same test shows it.
3. Is `EnableKeyboard(false)` on an unprotected AddOn frame ever blocked during combat? Lightning Bug's checklist step 9 shows it.

## Sources

- `.cache/wow-ui-source/Interface/AddOns/Blizzard_APIDocumentationGenerated/OsDocumentation.lua` (pin 1.60.1.71427).
- `.cache/wow-ui-source/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua` (`SetPropagateKeyboardInput`, `EnableKeyboard`).
- `.cache/wow-ui-source/Interface/AddOns/Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua` (`UISpecialFrames`).
- `bun run api CopyToClipboard`, `bun run api SetPropagateKeyboardInput`, `bun run api EnableKeyboard`, `bun run api:grep CopyToClipboard`.
- warcraft.wiki.gg, `CopyToClipboard`: <https://warcraft.wiki.gg/wiki/API_CopyToClipboard>.
- [ADR-0014](../decisions/ADR-0014-lightning-bug-architecture.md); [ADR-0055](../decisions/ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md).
