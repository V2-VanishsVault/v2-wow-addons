# Other error viewers: BugTabs and 0xgle Bugs

Research note 37. Status: read on 2026-12-29 for Lightning Bug. Sources: the two CurseForge pages and their screenshots, and Blizzard's API docs, build 1.60.1.71427. Neither AddOn was installed or its code read. Both are All Rights Reserved: sources of ideas, never of code, art or words (ADR-0019).

Tags: **community** (a listing page or its screenshots), **verified (Blizzard source)**, **verified (local)** (this repository), **unverified** (to test).

## What they do that Lightning Bug does not

| Feature | [BugTabs](https://www.curseforge.com/wow/addons/bugtabs-all-in-one-lua-error-capture-viewer) 2.0.0 | [0xgle Bugs](https://www.curseforge.com/wow/addons/xgle-bugs-lua-error-catcher) 0.3.0 |
| --- | --- | --- |
| Details in parts | One pane: diagnosis, context, last events before the error | Tabs: Trace, Locals, Context, History, Report |
| Kinds | Three counters with a color each: errors, warnings, blocked actions | A mark on the problem, such as "Conflict" |
| List by AddOn | A column of AddOns with counts | In the list's rows |
| Search, sort, filters | Yes, saved filters too | Search; Current, Previous, All, Pinned |
| Pin, ignore | Yes, and a note, "resolved", mute | Yes; ignore one error or a whole AddOn |
| New since an update | "New in this version"; a resolved error that comes back is marked | Marks errors that appear after an update |
| Session timeline | Errors, fights, reloads | Errors, zones, fights, bosses, own marks; click for the 30 seconds before |
| Report formats | Raw text, GitHub, Discord | A text report, and Discord within 2,000 characters |
| Context | AddOn version, client, zone, in a fight or not, last events | A Context tab; its content is not shown |
| Tools for authors | Console, globals, listeners, trace, performance, tests, bisect | A health page, and calls for other AddOns |

All rows: community. Neither page nor screenshot shows a list of CVars. The Globals view is BugTabs's; locals, trace and context as tabs are 0xgle's.

## What Lightning Bug has already

Kinds and counts, the blamed AddOn, the meaning in plain words, a report to copy in Markdown with the names taken out, a filled-in GitHub issue for our own AddOns, this session or all, stored problems, blocked actions, warnings, and locals when switched on. verified (local)

## What the game allows

- **Locals:** `debuglocals` in the error handler. Lightning Bug reads them already, off by default, because they can hold names and chat text. verified (local)
- **Blocked actions:** the events `ADDON_ACTION_BLOCKED`, `ADDON_ACTION_FORBIDDEN`, `MACRO_ACTION_BLOCKED` and `MACRO_ACTION_FORBIDDEN`. They name the AddOn and the call. They carry no stack. verified (Blizzard source)
- **Globals:** the names in `_G` can be listed. Who made one: compare the list before and after each `ADDON_LOADED`; Lightning Bug loads first, so it can. A global made later is only seen at the next comparison. The old call `issecurevariable` would name the AddOn, but it appears nowhere in Blizzard's docs or interface code at the pin. unverified
- **CVars** (console variables, the game's saved settings): `ConsoleGetAllCommands` lists them, `C_CVar.GetCVarInfo` gives value, default and whether it is locked or read-only, and `CVAR_UPDATE` tells of a change. It does not say who changed it. verified (Blizzard source). A post-hook on `C_CVar.SetCVar` with `debugstack` could name the AddOn. unverified
- **Last events before an error:** possible with a frame that hears every event, but it runs for each of them, all the time, and their values can be secret. Names only, a small ring, and off by default. unverified cost
- **Time per AddOn:** `C_AddOnProfiler`. verified (Blizzard source)

## Not for us

- A console that runs typed code: it needs `loadstring`, which ADR-0008 forbids.
- Reports whispered to another player: errors can hold private text, and it is a channel that has to be guarded.
