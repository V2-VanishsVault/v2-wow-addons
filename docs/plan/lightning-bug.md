# Lightning Bug: the next window

What the owner asked for on 2026-12-29: the useful features of two other error viewers, a well-formatted bug report with its stack, and the kinds kept apart: bugs, locals, globals, blocked actions, CVars. Facts: [research 37](../research/37-other-error-viewers.md). The tiles are built ([ADR-0156](../decisions/ADR-0156-lightning-bugs-tiles.md)), and so are the three report shapes (ADR-0146). Build steps 1 to 4 are built (2026-12-31), and steps 5 to 8 and 10 (2027-01-01); none is seen in the game yet. What differs: [steps 1 to 4](#steps-1-to-4-as-built), [steps 5 to 7](#steps-5-to-7-as-built), [steps 8 and 10](#steps-8-and-10-as-built). Steps 9 and 11 wait for probes 1, 4 and 6. It is in the first release (owner, 2026-12-31): [the design](#the-design-for-the-first-release).

## The layout (proposal)

- **Top:** search, "This session / All", settings.
- **A row of tiles across the top** (owner, 2026-12-30: this is what they liked in 0xgle Bugs, because a row of text is hard to take in). Each tile has a small label and a large value: Session, Problems, Times seen, Errors, Blocked, Warnings, Catching (on, or paused by the game). A click on Errors, Blocked or Warnings shows only that kind. The status line under the title goes away. **Built.** Those three have a red, an orange and a gold edge ([ADR-0172](../decisions/ADR-0172-lightning-bug-tiles-in-the-color-of-their-kind.md)).
- **The facts of the picked problem are tiles too:** AddOn, Where, Seen, First, Last, in place of the three lines of text.
- **Left:** the problems, by AddOn, with counts. Pinned ones first.
- **Right:** the problem. Its title, AddOn and version, count, first and last time, the meaning in plain words, then the tabs below. At the bottom Copy, Report, Pin, Ignore.

| Tab of a problem | Shows |
| --- | --- |
| Stack | The way to the error, the AddOn's own lines bright, the game's lines dim |
| Locals | The variables of the failing function, one on a line. When they are off: why, and the switch |
| Context | Versions, client, zone, in a fight or not, how long after login, and which other AddOns stand in the stack |
| Report | The finished report as it will be copied, with the choice of its format |

**Globals and CVars are not kinds of errors.** An error has locals, but globals and CVars belong to the whole session. As tabs of one problem they would show the same list each time. So they get pages beside the problems:

| Page | Shows |
| --- | --- |
| Problems | The window above |
| Globals | Names AddOns put into the shared space, by AddOn. First those that look like a forgotten `local`: short or common names |
| CVars | Settings that differ from the game's default, and those changed this session, with the old and the new value |
| Performance | Planned already ([PLAN.md](PLAN.md), "Later") |

## The report

One report in three shapes. Every shape has the names of characters and realms taken out, and never holds locals unless the player ticks them.

1. **GitHub** (Markdown): a title, "What happened" in plain words, a small table (AddOn and version, client, times seen, first and last, in a fight), the message, then the stack in a code block that folds.
2. **Discord:** the same, within the limit of a message, only the key lines of the stack.
3. **Plain text:** for a comment on CurseForge or an email.

It has a place for "What I was doing", because authors ask for that first.

## In what order

1. The three report shapes, and the Report tab. The smallest part, and useful at once.
2. The new window: counters, search, tabs, Pin and Ignore.
3. "New since the update": keep the AddOn's version with each problem, and mark one that first appears after a change.
4. Globals and CVars, after a test in the game of how each can name the AddOn, and what it costs.
5. The timeline: errors, fights, zones and reloads on one line.
6. Performance and reports to other authors, as planned.

## Rules that stay

- It must work when every other AddOn is broken. New pages load after the catching part and never run inside it.
- Nothing is recorded that the player did not switch on, when it costs time in a fight.
- Values can be secret: they show as hidden.
- No console that runs typed code (ADR-0008).

## Settled

- The names of the last events before an error: off, with a switch. It would cost a little time on every event of the game.
- Locals: off by default. They can hold names and chat text ([ADR-0154](../decisions/ADR-0154-tested-and-decided-up-to-2026-12-30.md)).

## The design for the first release

Written 2026-12-31. The owner decided that all of this is in the first release. Everything above stays decided. Where the order above and the build steps below differ, the steps below count.

How sure each fact is: **source** means read in the game's documentation or interface code (build 1.60.1.71427), in DaylightUI 3.5.3 or in this repository. **Game** means that only the game can show it; each of these has a probe or a test step. Numbers marked "budget" are limits we set, not measurements.

Not in this release: the timeline, and the names of the last events before an error. They are not in the owner's list for it.

### What the player sees

One window that can be resized, with a row of pages under the title:

**Bugs, Blocks, Globals, CVars, Performance, Divide and Conquer, Settings.** About stays the button beside the close button. Divide and Conquer is missing until its probe passes.

| Page | In one sentence |
| --- | --- |
| Bugs | The tiles, the list and the picked problem, as now, with search, groups, tabs, Pin and Ignore |
| Blocks | One table of what the game refused to do: the AddOn, the function, how often, when |
| Globals | The names AddOns put into the shared space, by AddOn, the suspicious ones first |
| CVars | The game's settings that differ from the default, and who changed them if the player asked us to watch |
| Performance | What each AddOn costs, as a table and as a graph |
| Divide and Conquer | Finds the AddOn that causes a problem by turning half of them off |
| Settings | Every switch that today only `/lbug` has |

**Why Blocks is a page although Bugs has a tile for it.** The tiles are decided: Errors, Blocked and Warnings add up to Problems, and a click filters ([ADR-0156](../decisions/ADR-0156-lightning-bugs-tiles.md)). That stays. The page answers another question: which AddOn is refused what, at one glance. A click on a row opens that problem on Bugs.

#### The Bugs page

- **Left:** a search box, then the list. Pinned problems first under "Pinned", then one group for each AddOn with its count, the AddOn with the latest problem first. A click on a group folds it until the window closes. The lines no longer repeat the AddOn's name inside a group.
- **Below the list:** the line that counts what is hidden. It now says why: "4 hidden by the filter, 2 by the search, 3 ignored". Beside it "Show ignored".
- **Right:** the meaning in plain words, the five facts as tiles, the four tabs, the text of the picked tab.
- **Bottom left:** Session / All, Clear all. **Bottom right:** Ignore, Pin, Copy, Report. Copy is the main button.

| Tab | Content | When there is nothing |
| --- | --- | --- |
| Stack | The message, then the stack. The blamed AddOn's own lines bright, other AddOns normal, the game's lines dim. A switch "Only the key lines" takes the place of "Full / short" | "The game gave no stack for this one." |
| Locals | The variables of the failing function, one on a line, in our colors | Off: why, and a button "Keep locals from now on". On, but none: "The game gave none for this one." |
| Context | See below | For a problem from before this version: "Not known: it was caught by an older Lightning Bug." |
| Report | The finished report as it will be copied. Above it the format (GitHub, Discord, Plain text), "With locals", and a box "What I was doing" | Never empty |

**Context** says: the AddOn's version when first and last seen; the game's version and build; the zone; open world, dungeon, raid or PvP; in a fight or not; how long after login, or "while the game was loading"; which other AddOns stand in the stack. When the first version is not the installed one: "First seen with 1.2.0. You have 1.3.0 now." When a problem first appears after an update: "New since 1.3.0", if an older version of the AddOn was seen by us before.

**Pin** keeps a problem at the top. It is never dropped to make room, and Clear all leaves it: the button's tooltip and the chat line say how many pinned ones stay. At most 50.

**Ignore** opens a small menu:

- "This problem"
- "This problem, until the AddOn is updated"
- "Everything from *AddOn*" (not for Lightning Bug itself)

An ignored problem is still caught and counted. It makes no sound, does not light the button, writes no chat line and stays out of the list until "Show ignored" is on. There the button says "Stop ignoring". A problem whose message the game kept secret cannot be ignored alone, because all of those look the same to us.

#### The copy dialog

Copy and Report open the same dialog, over the whole page, for any AddOn.

- **Right:** the text, selected and focused at once, so Copy and then the copy keys still are all it takes. The hint stands below it.
- **Left, step 1, "Which AddOn?"** Only when the blame is not sure: up to four AddOns from the stack, the blamed one picked. The player confirms or picks another. When it is sure, its name and version stand there.
- **Left, step 2, "Where it can go":** one row for each address the AddOn gives, best first, with what happens there.

| Row | What a click puts in the box | The words beside it |
| --- | --- | --- |
| GitHub | A link with title and text filled in | "Paste it into your browser's address bar. Check the text, then submit. You need a GitHub account." |
| GitHub, known already? | A link that searches the AddOn's issues for the error's words | "Look here first. Authors get the same report many times." |
| Discord | The short report; a second button gives the invite's address | "Join the server, look for a channel for bugs, paste it there." |
| CurseForge, Wago, WoWInterface | The plain report; a second button gives the page's address | "Paste it as a comment on the AddOn's page." |
| Website, email | The plain report; a second button gives the address | "The author gave this address." |
| Nowhere | The plain report | "This AddOn names no place for reports. Search its name on the site you got it from." |

- A note from the author, when there is one: "The author asks:" and at most 200 letters.
- After the copy keys: "Copied. Now open the address and paste it." We cannot see whether the copy worked, so the text stays until the player goes on.
- After a report: "You copied a report for this on 12-30." That warns, it does not stop anyone.
- Under it all, small: "Lightning Bug sends nothing. Names of your characters and realms are taken out. Read the text before you send it."
- Escape closes the dialog, a second Escape the window.

For our own AddOns the GitHub row keeps the filled-in form of [ADR-0055](../decisions/ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md).

#### The Blocks page

Columns: AddOn, What it tried, Kind (blocked or forbidden), Times, Last, In a fight. Above it one sentence: "The game refuses some actions to AddOns, most of all in a fight. Once in a while is harmless. Tell the author if a button or frame stops working." "All" or "This session", and search, as on Bugs. "Copy the list" makes a table for one AddOn or for all.

When `blocked` is off, the page says so and offers the switch.

#### The Globals page

Left the AddOns with their counts. Right the names of the picked one: name, kind of value (function, table, frame, text, number), and why it stands out. "Look again" reads them anew. "Copy the list" for the author.

Three groups, in this order:

1. **Looks like a forgotten `local`:** three letters or fewer, or one of a fixed list of common names (`frame`, `name`, `index`, `button`, `text`, `data`, `self`, `count` and so on), and not a frame.
2. **Other names.**
3. **Expected, folded:** `SLASH_`, `BINDING_`, saved variables, names that begin with the AddOn's own folder or title, and frames.

It opens with: "A name here is not an error. Short, common names can overwrite those of another AddOn."

#### The CVars page

Columns: Setting, Now, Default, Changed by. Chips: "Not the default" (picked at first), "Changed this session", "All". Search finds any setting. A picked row shows the whole value, the game's help text, and marks: locked, read-only, only the game may change it. "Copy the reset line" gives `/console name value` with the default. Lightning Bug itself never changes a setting.

"Changed this session" and "Changed by" need the switch "Watch who changes settings". Until it is on, they say so.

#### The Performance page

- **Top:** a graph of time per frame, one AddOn or up to four, over the last 2, 10 or 30 minutes. Each line has its color and its name at the legend. The mouse over the graph shows time and values. One axis, in milliseconds.
- **Below:** the table: AddOn, Now, Recent, Peak, Slow frames, Memory. A click on a column sorts, a click on a row puts the AddOn on the graph. At first it is sorted by Recent, and the first AddOn is on the graph.
- **Line between them:** "Recording for 12 minutes" or "Recording starts when this page opens. Keep recording always?" with the switch.
- Lightning Bug is in the table like any other, so the player sees what the recording costs.
- No frame rate and no ping: those belong to the Info Bar.

| Column | The game's value | Words in the tooltip |
| --- | --- | --- |
| Now | `LastTime` | "The last frame." |
| Recent | `RecentAverageTime` | "Average of the last 60 frames." |
| Peak | `PeakTime` | "The slowest frame since login." |
| Slow frames | `CountTimeOver10Ms` | "Frames in which this AddOn alone took more than 10 ms, since login." |
| Memory | `GetAddOnMemoryUsage` | "With what the game has not cleaned up yet. Measured at 14:05." |

#### Divide and Conquer

1. The player picks "This error" (from a problem's menu) or "Something else is wrong", and may mark AddOns that must stay on. The page says how many reloads it will take about, and shows the list of AddOns that are on now, to copy, in case all goes wrong.
2. It turns half of the AddOns off for this character, saves, and shows "Reload".
3. After the reload it asks: "Is the problem still there?" Yes, No, Not sure yet. For an error it says by itself when the error came back.
4. It goes on with the right half. At the end it names the AddOn, or the two that only fail together.
5. "Put everything back" is there at every step, and is the last step.

### Sizes

| | Smallest | First opened | Large, an example |
| --- | --- | --- | --- |
| Window | 780 x 600 | 980 x 660 | 1600 x 1000 |
| List | 270 wide, about 15 lines | 294 wide, about 18 lines | 400 wide, about 32 lines |
| Details | 474 wide, two rows of facts at most | 650 wide, one row | 1164 wide, one row |
| Text of a tab | about 245 to 300 high | about 360 high | about 700 high |
| Graph | 756 x 160 | 956 x 190 | 1576 x 380 |

- The list takes 30 percent of the width, never under 270 or over 400. The graph takes 40 percent of the page's height.
- The largest size is the screen. The top left corner stays fixed while resizing. Size and place are saved for the account. A right-click on the grip brings back the first size and place.
- On a screen lower than 620 units the whole window is scaled down to fit. At the game's own scale of 1 the screen is 768 units high, so this is rare.
- DaylightUI's text scale makes texts larger. The tiles wrap already (`Tiles.Place`). The pages wrap to a second row in the same way. The smallest height grows by what those rows need, and the tab's text never gets less than 100 (`REPORT_MIN`, as now).
- Tables drop their least needed columns when too narrow: "In a fight" on Blocks, "Now" on Performance. The tooltip of the row still has them.

### Keyboard

| Key | Where | What it does |
| --- | --- | --- |
| Escape | Anywhere | In order: closes the dialog, empties the search box it is typed in, closes the window. Outside a text box only out of a fight ([ADR-0096](../decisions/ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md)) |
| Up, Down | In the search box | The line above or below |
| Enter | In the search box | Opens the copy dialog for the picked problem |
| Tab, Shift+Tab | In the search box | The next or last tab of the problem |
| Ctrl+C, Command+C | In the dialog | Copies, as now |

Arrows and Tab work only while the search box has the focus. The window must not take the keys that move the character, and taking a key from the game needs `SetPropagateKeyboardInput`, which does nothing in a fight (source: `HasRestrictions`). A text box has its keys at all times. The window never takes the focus when it opens: the player may be running.

### Settings

Saved in `LightningBugDB.settings`, only when they differ from the default. Existing ones keep their keys and defaults.

| Key | Default | Words on the page | `/lbug` |
| --- | --- | --- | --- |
| `group` (new) | `true` | **Group by AddOn.** One heading for each AddOn in the list. | `group on` |
| `perf` (new) | `"window"` | **Record performance.** Never / While the page is open / Always. "Always" also records in a fight, every 5 seconds. | `perf off`, `window`, `always` |
| `cvarwatch` (new) | `false` | **Watch who changes settings.** Notes each change of a game setting and the AddOn behind it. Starts at once, and at each login. | `cvarwatch on` |
| `locals` | `false` | **Keep local variables.** Helps authors. Can hold names and chat text, so they go into a copy only when you tick them. | as now |
| `blocked` | `true` | **Blocked actions.** List what the game refused to do for an AddOn. | as now |
| `warnings` | `false` | **Warnings.** List the game's warnings about AddOns that still ran. | as now |
| `chain` | `true` | **Pass errors on.** The game's own error window gets them too. | as now |
| `button` | `"errors"` | **Bug button.** Always / When there are errors / Never | as now |
| `locked` | `false` | **Lock the bug button.** | as now |
| `sound` | `"buzz"` | **Sound.** Buzz / The game's / None, and "Play it" | as now |
| `chat` | `false` | **Say new problems in chat.** | as now |
| `loadmessage` | `true` | **Say the version at login.** | as now |
| `format` | `"github"` | On the Report tab, not here | none |

The minimap button's switch (`minimap.hide`) stands there too. `/lbug bugs`, `blocks`, `globals`, `cvars`, `performance` and `settings` open a page. `/lbug` opens the window on Bugs, always: that is what the bug calls for.

### How it works

#### Three rules before all others

1. **Catching comes first.** `Capture.lua` still loads second and knows none of the pages. Nothing new runs in the error handler.
2. **Each page is made when it is first opened, through `Capture.Try`.** A page that fails shows "This page broke. The others still work. The error is in the list." and the window goes on. If Bugs itself fails in its new form, a plain text box with the newest 20 problems takes its place, made of the client's own widgets and nothing else.
3. **A refresh never calls DaylightUI** (as in `Window.lua` now). DaylightUI hands its own errors to us; each one refreshes the window, and that could go round for ever. Tabs, chips and the search box are told something only when it changes.

#### DaylightUI's look

Only the public API, major 1, minor 18 or later, as today ([ADR-0105](../decisions/ADR-0105-lightning-bugs-window-takes-daylightuis-look.md)). Read in DaylightUI 3.5.3 (source):

| Need | Call | Line in `API.lua` | Behind it |
| --- | --- | --- | --- |
| Window, again after resizing | `API.Skin(frame, { window = true })` | 1669 | `Style.Shell` |
| Pages and tabs | `API.Tab(parent, text)`, `.Pick(on)`, `.FitWidth(pad, min)` | 1743 | `Options/Widgets.lua` 2820 |
| Search, "What I was doing" | `API.Input(parent, { search, hint, onChange })` | 1693 | `Options/Widgets.lua` 2395 |
| Chips, switches | `API.Chip`, `API.Switch` | 1746, 1692 | `Options/Widgets.lua` 6467 |
| Scroll pills, hover, lines | `API.Scroll`, `API.Light`, `API.Rule` | 1740 to 1742 | `Options/Widgets.lua` 3396 |
| Colors, font | `API.Colors`, `API.CardColors`, `API.Font`, `API.PaintAccent` | 1760 to 1800 | `Style` |
| Theme changes | `API.On("StyleChanged", fn, "Lightning Bug")` | 128 | |

- **We do not use `API.Grip`** (line 1750). It leans on DaylightUI's own windows (`Windows/Frame.lua` 646 reads `Win.Held`, `Win.TopOf` and `Win.Room`), and the plain look needs a grip anyway. Ours serves both looks.
- `API.Input` sets its own `OnTextChanged`; we use `onChange`. Keys are added with `HookScript`, never `SetScript`, so DaylightUI's stay. The plain look has an `EditBox` of our own with the same face.
- Any call that fails while the window is built gives the plain window, as now. A page built later that fails in DaylightUI's look is built once more in the plain one, inside the same window.

#### Resizing

`SetResizable(true)`, `SetResizeBounds(minW, minH, maxW, maxH)`, `StartSizing("BOTTOMRIGHT")` from the grip, `StopMovingOrSizing()` (source: all four exist). `StartSizing` and `StopMovingOrSizing` are `IsProtectedFunction`: refused in a fight on a protected frame only. Our window is not protected and must never become so; see the reload button below. While dragging, `OnSizeChanged` sets a mark and one `OnUpdate` lays the open page out at most once a frame. `API.Skin` runs once, when the grip is let go.

#### The list, search, pin and ignore

`List.lua`, pure functions without a frame: `List.Build(problems, view)` takes the problems and `{ kind, words, group, folded, showIgnored }` and returns the lines (a heading or a problem) and what was hidden by which rule.

- **Search:** every word must be found, upper or lower case alike, in the folder, the AddOn's title, a carried library, the message or the place. Plain search, so `[` and `%` are only signs. Not in the stack: 250 stacks of 6 KB at each letter would be felt. Waits 0.15 seconds after the last letter.
- `string.lower` knows only English letters. Other letters must be typed as they are written.
- **Nothing is marked as read while a search, a filter or a fold hides something.** All three are off again at the next opening, so nothing old hides what is new (ADR-0156 for the filter).
- Rows are made as the window grows and used again. At 1600 x 1000 that is about 40.

`Store.lua` gains `Store.Pin(problem, on)`, `Store.Ignore(problem, how)`, `Store.StopIgnoring`, `Store.IsIgnored(problem)`. Ignored ones live beside the problems, because Clear all removes those: by signature, or by folder. "Until the AddOn is updated" keeps the version and ends when `C_AddOns.GetAddOnMetadata(folder, "Version")` differs; that is read once, at login. `Store.Add` tells `ns.Notify` about ignored ones separately, so the sound, the button and the broker text count only the rest.

#### Context

`Context.Now()` is called by `Capture.Drain` once for each drain, through `Capture.Try`, and its table goes onto each record of that drain. So it costs the same for one error or for 200. It runs one frame after the error, never in the handler. In rare cases a fight begins or ends in that one frame.

| Kept as | From | Secret? |
| --- | --- | --- |
| `fight` | `InCombatLockdown()` | No |
| `zone` | `GetRealZoneText()` | Not marked as secret; still goes through `Capture.Readable` |
| `place` | second value of `IsInInstance()` | No |
| `up` | `GetTime()` minus its value at `PLAYER_LOGIN`; nil before | No |
| `build` | `ns.Client` | No |

A problem keeps the latest context only. `Store.Add` also keeps `firstVersion` and `lastVersion` of the blamed AddOn, read once for each AddOn and session. The AddOns in the stack are read when the tab opens, with `Text.FolderOf`.

#### Blocks

From the problems with kind `blocked` or `forbidden`; they are grouped by AddOn and function since [ADR-0146](../decisions/ADR-0146-lightning-bug-sounds-again-and-copies-finished-reports.md). The function's name is now kept as a field of its own, `call`. For saved ones it is read from the message we wrote ourselves.

The events are marked `SynchronousEvent` (source), so the code that was refused may still be on the stack when we hear of it, and `Capture.lua` already reads `debugstack(3)` there. Research 37 says these events carry no stack: that is true of what they hand over. Whether ours names the line is for the game (probe 7).

#### Globals

`Globals.lua`:

1. Only on a click, and not in a fight. One pass through `pairs(_G)` collects the names, without touching the values. It has to be one pass: a name added between two halves would break the walk.
2. In slices of 4 ms a frame (budget): `issecurevariable(name)`, which returns false and the AddOn's folder for a name an AddOn wrote. It is missing from the game's documentation and unused in its interface code. DaylightUI 3.5.3 calls it in this way (`Taint.lua` 29, `BugReport.lua` 73), always through `pcall`; so do we (probe 2).
3. For names of an AddOn only: `type(rawget(_G, name))`. For a table also `type(rawget(value, 0)) == "userdata"`, the mark of a frame. Nothing of the value is called, compared or shown. No foreign code runs, and a secret cannot get out.

Kept only while the page lives. Nothing is saved.

**If probe 2 fails:** the page gets a switch "Watch new names", off at first. Then Lightning Bug lists the names when it loads and compares after each `ADDON_LOADED`. That costs one pass for each AddOn that loads, so it can slow a login, and the switch says so.

#### CVars

`CVars.lua`:

- `ConsoleGetAllCommands()` gives name, help, category and kind; we take `commandType == Enum.ConsoleCommandType.Cvar`. Then `C_CVar.GetCVarInfo(name)` in slices of 4 ms (budget): value, default, stored for account or character, locked, secure, read-only (source). Only when the page opens or on "Look again".
- **Some settings are private.** A value can hold an account, a realm or a character. Names that contain `account`, `realm`, `character`, `guid`, `email`, `login`, `password`, `token`, `portal` or `bnet`, in any case, are left out before their value is read. The page says how many. What is shown goes through `Text.Scrub` too.
- Values over 200 bytes are cut. The game packs whole tables into some of them (`GetCVarTable` in `CvarUtil.lua`).
- Two numbers that differ only in writing, such as `1` and `1.0`, count as the same.

**The watch,** only with `cvarwatch`:

- Five seconds after login, out of a fight, it reads all values once, in slices. That is the "before" of a first change.
- `CVAR_UPDATE(name, value)` tells of a change (source). Which settings send it is for the game (probe 4).
- `hooksecurefunc(C_CVar, "SetCVar", fn)` runs after each call and reads `debugstack(3)`. The first AddOn folder in it that is not ours is "Changed by". `SetCVar` in `CvarUtil.lua` calls `C_CVar.SetCVar` each time anew, so the hook sees both (source). None: "The game or you". `SetCVarBitfield` gets the same.
- The hook needs the `hook-reason:` comment and a passed check in the game ([ADR-0016](../decisions/ADR-0016-combat-taint-and-secret-value-rules.md)). It cannot be taken away again: after the switch goes off it returns at once, and a `/reload` ends it.
- The last 200 changes of the session, in memory. Nothing is saved.

#### Performance

`Profile.lua` records, `Graph.lua` draws, `PagePerformance.lua` is the page.

- `C_AddOnProfiler.IsEnabled()` first. False: "The game's profiler is off." No old profiler and no `scriptProfile`: that slows the whole interface.
- **A sample:** for each loaded AddOn, at most 150 (the most expensive first, by `GetTopKAddOnsForMetric`), one `GetAddOnMetric(name, RecentAverageTime)`, and once `GetOverallMetric` and `GetApplicationMetric`. Every AddOn is recorded, not only the picked ones, so a graph can look back.
- **How often:** each second while the page is open, every 5 seconds with "Always" and the page closed. A `C_Timer.NewTicker`, no `OnUpdate`.
- **Where it goes:** rings, one Lua table for each AddOn, made once and written in place, and one ring for the times. 360 places: 30 minutes at 5 seconds. Points from the quick second are joined in fives, the largest counts, so that the rings always mean 5 seconds; the last 2 minutes have a second, small ring of 120 places for the AddOns on the graph only. At most about 1 MB for 150 AddOns (16 bytes for each number, reckoned, not measured).
- **What it can miss:** the game's recent average covers 60 frames, about a second. With a sample every 5 seconds a short hitch falls between two of them. Peak and Slow frames miss nothing, because the game counts those itself. The page says so in the graph's tooltip.
- **The table** refreshes each 2 seconds while it shows, five calls for each AddOn, in slices. Sorting stays still while the mouse is over it.
- **Share of the frame,** in the row's tooltip, by the game's own rule: AddOn / (application - all AddOns + AddOn) (`AddonList.lua` 704), so that it says the same as the game's AddOn list.
- **Memory:** `UpdateAddOnMemoryUsage()` is slow; the game's own list calls it at most every 15 seconds, with the comment "Expensive call" (`AddonList.lua` 775). On the owner's computer it took 174 ms. So it runs only for a click on "Measure memory", never by itself and never in a fight, and the page says how long it took.
- **The graph:** pooled lines from `CreateLine` (the plain close button uses it already), at most 120 points for each AddOn, so 476 lines for four. Each point is the largest value in its piece of time. The axis ends at 0.1, 0.2, 0.5, 1, 2, 5, 10 and so on. A gap in the recording is a gap in the line. Drawn when a sample arrives, when the size changes, and never while hidden.
- **Colors:** blue, brown orange, green and pink, for dark cards `#2c72dc`, `#a85b06`, `#2fbb58`, `#e660b9`, for light ones `#4d83d8`, `#884c09`, `#2d924f`, `#b5308b`. Every pair was checked to stay apart for color-blind players. The name stands beside each. Not the accent, which the player picks and which could be one of them.

Saved at `PLAYER_LOGOUT`, only when something was recorded: for the last 5 sessions the 10 most expensive AddOns with average, peak and slow frames. The page shows the last session as a small comparison in the tooltip.

#### Reports to other authors

`Authors.lua`, pure functions on the fields `C_AddOns.GetAddOnMetadata(folder, field)` returns, each read through `pcall` and `Capture.Readable`. It works for an AddOn that broke while it loaded, because the client reads the `.toc` itself.

| Order | Field | Gives |
| --- | --- | --- |
| 1 | `X-LightningBug-Report` | Where the author wants reports: any `https` address |
| 2 | `X-LightningBug-Discord` | The invite to use for bugs |
| 3 | `X-LightningBug-Note` | What the author wants to know |
| 4 | `X-Github`, else `X-Website` when it is a GitHub repository | `github.com/owner/repository` |
| 5 | `X-Discord` | An invite |
| 6 | `X-Curse-Project-ID` (also `X-CurseForge-ID`) | `https://www.curseforge.com/projects/<number>` |
| 7 | `X-Wago-ID` | `https://addons.wago.io/addons/<id>` |
| 8 | `X-WoWI-ID` | `https://www.wowinterface.com/downloads/info<number>` |
| 9 | `X-Website`, `X-eMail` | As given |

The addresses in rows 6 to 8 are from memory. Open one of each in a browser when building step 5. All of these field names stand in `.toc` files on the owner's computer (read 2026-12-31). A website is often that of a library the AddOn carries, such as `wowace.com/addons/libstub`: known library pages are left out.

- **A module without fields** takes those of the AddOn named in its `Group` field, else of its first required dependency that is no library (`C_AddOns.GetAddOnDependencies`), one step only. The dialog then names that AddOn.
- **These fields are words of a stranger.** Only `http` and `https` addresses of at most 200 bytes, always given out as `https`, without spaces or control signs, and ids of letters and digits. They are shown in full, so the player sees where a link leads. Everything goes through `Text.Display`, so no color or link code works. A GitHub owner and repository must match `[%w%-%._]+`.
- **The GitHub link:** `https://github.com/<owner>/<repository>/issues/new?title=...&body=...`. Title and text only: another author's form has fields we do not know, and GitHub may then drop the text. So the row says: "If the page opens empty, go back and copy the report instead." Under 8,000 characters, by the rule in `Report.Url`: stack lines go first, from the bottom, then the message is cut.
- **Not every repository takes issues.** The game cannot tell. The other rows stand ready.
- **Discord** has at most 2,000 characters in a message. `Formats.Discord` stays under 1,800 bytes already.
- "What I was doing" is a box of 300 letters. It goes into all three formats, scrubbed and with Markdown's signs made harmless. It is kept until another problem is picked, and never saved.
- `problem.reported = { t, v, where }` once the copy keys were pressed.

Our README gets a short part for authors: the three fields, one example, and the promise that they keep working. Lustre and Guide Tandem get them in their `.toc`, as an example.

This amends ADR-0055 (Report only for our own AddOns) and needs an ADR.

#### Divide and Conquer

`Bisect.lua` has the search as pure functions, `PageBisect.lua` the page.

**The reload.** AddOn code may not reload the interface here, as far as others found: DaylightUI says so in three places and uses a secure button with the macro `/reload` instead (`InstallerUI.lua` 696, `Options/Widgets.lua` 7096 and 7220, `Profiles.lua` 1737). That it ships such a button is strong evidence, not proof on our side: probe 1. ADR-0008 allows this kind of action (attributes on a secure button, no code text run by us).

- `CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")`, `type = "macro"`, `macrotext = "/reload"`, `RegisterForClicks("LeftButtonUp")`, `useOnKeyDown = false`; without the last one the game's setting for key presses decides (`SecureTemplates.lua` 796).
- **It is a child of `UIParent` and anchored to `UIParent`,** at the place our page leaves free, never to our window. A secure button makes what it hangs from protected as well, and then the window could not be closed or moved in a fight.
- Made out of a fight only. At `PLAYER_REGEN_DISABLED`, which comes before the lockdown, it is hidden and its anchors are cleared. It is hidden while the window is dragged or resized, and placed again afterwards.
- It has no script of ours on the click. All states are set and saved before it shows.

**What is turned on and off.**

- Units are AddOns without a required dependency, each with everything that needs it. Plugins follow by themselves, because the game does not load an AddOn whose dependency is off. When a unit is found guilty and has plugins, a second round looks inside it, with its core left on.
- Never touched: Lightning Bug, AddOns that were off at the start, load-on-demand ones, and those the player marked.
- `C_AddOns.DisableAddOn(name, guid)` and `EnableAddOn(name, guid)` with this character's GUID, so other characters keep theirs; then always `C_AddOns.SaveAddOns()`. The GUID is read at `PLAYER_LOGIN`. If it is secret (`SecretWhenUnitIdentityRestricted`), the page says to try again in the open world.
- **Halving,** and when both halves are fine alone, quarters with the rest left on, for two AddOns that only fail together. One guilty AddOn among 60 takes about 6 reloads. After 30 reloads it stops and says what it knows.
- Before naming one, a last check: only that AddOn off. The problem must be gone.

**Getting back.** The state before the start is saved first and never changed until the end: for each AddOn its state for this character and for all (`GetAddOnEnableState`). "Put everything back" sets exactly that, leaves out what was removed meanwhile, saves, and asks for a reload. After that reload it compares and names every difference. Then the saved state and the GUID are deleted.

**When something goes wrong.** After each reload the real state is compared with the expected one. Another character: a note only, and nothing is changed. Older than a day: it asks first. Lightning Bug turned off in the middle: the copied list from the start helps, and the start page says so. Not in a fight, not in a dungeon, raid or PvP match.

After a reload in a running search the window opens by itself on this page, out of a fight. That is the only time it does so.

### Secrets

- Every value of the game goes through `Capture.Readable` before it is compared, joined or used as a key. A number is used in sums only when `Capture.IsSecret` says no and its type is number.
- The profiler, CVar and AddOn functions are not marked as giving secrets (source). They are checked all the same. A value we may not read shows as "hidden" and leaves a gap in the graph.
- The frame's place and size are our own. Our texts never hold a secret, so their measures do not turn secret either.

### Privacy

- Names of characters and realms become `<me>` in every copy, on every page, by the same `Report.Names()` as now.
- Locals never go along unless ticked for that one copy. Never to Discord, never into a link.
- Never saved: what the player typed, search words, globals, values of CVars.
- The GUID is saved only while Divide and Conquer runs. It is not in any copy.
- The zone is in the copy. It is where the error happened, and says nothing about who.
- What we cannot know: names of other players in an error's words. The dialog asks the player to read the text. It does not promise more.

### What recording costs

Budgets. Probe 5 measured them on the owner's computer ([research 43](../research/43-answers-of-the-probe-addon.md)): times cost next to nothing, but counting the memory takes 174 ms. **So memory is counted only when the player presses a button,** never by itself and never in a fight. This goes before whatever this plan says elsewhere. Probes 2 and 3 passed too.

| Work | When | Budget |
| --- | --- | --- |
| The error handler | Each error | Nothing added |
| `Context.Now` | Once a drain | 0.1 ms |
| A sample of 150 AddOns | Every 5 s, or 1 s with the page open | 0.5 ms; over 2 ms the ticker goes to 10 s by itself and says so |
| The table and graph | Each 2 s while shown | 4 ms a frame |
| Memory | At most each 60 s, page open, no fight | Whatever it takes; over 50 ms only on a click |
| Globals, CVars | On a click | 4 ms a frame after the first pass |
| CVar watch | Each change of a setting | One `debugstack` |
| With everything at its default and the window closed | | Nothing |

### Limits of the saved file

The file is read at each login, so it must stay small. `schema` stays 1: all fields are new and optional, and an older Lightning Bug ignores them.

| What | Limit |
| --- | --- |
| Problems | 250 as now, 150 new in a session. The oldest unpinned one goes first |
| Pinned | 50 |
| Ignored problems, ignored AddOns | 200 and 100, the oldest goes first |
| `context`, versions, `reported` | About 200 bytes for a problem, so 50 KB at most |
| Performance | 5 sessions of 10 AddOns, about 4 KB |
| `window` | Size and place. Not the page: `/lbug` always opens on Bugs |
| Divide and Conquer | One state for each AddOn, deleted at the end |

Every saved table is checked for its type when it loads, as `button` and `minimap` are now: a broken one is dropped, never an error.

### Not doable, and why

| Wish | Why not |
| --- | --- |
| Send a report, or open the page | The game gives AddOns no network, browser or clipboard. No companion program (owner) |
| Copy with one click | Not known to be allowed; a refused call is not an error we could catch. One key press stays (ADR-0096) |
| Know that the copy worked | The game does not tell |
| Fill in another author's GitHub form | We do not know its fields |
| Locals or the exact code for a blocked action | It is an event, not an error. The code lines themselves can never be read |
| Who changed a CVar before the watch was on, or in the game's own menu | The game keeps no record |
| That an AddOn overwrote a global of the game | The game names who wrote last, not what stood there before |
| A history of cost from before we recorded | The game keeps none |
| Costs of the game's own interface code | `C_AddOnProfiler` gives AddOns only |
| Cost of clicks and hovers | By a community page the profiler leaves those out (research 10) |
| Turn an AddOn off without a reload | A loaded AddOn cannot be unloaded |

### Risks

| Risk | What we do |
| --- | --- |
| The new window breaks, and errors cannot be seen | Pages fail alone; the plain list is the last way out; `/lbug status` says what broke |
| **Taint:** the secure button makes our window protected | Anchored to `UIParent` only; a spec checks its anchors; a test step closes the window in a fight |
| **Taint:** the hook on `C_CVar.SetCVar` | `hooksecurefunc` only, only with the switch on, checked in a fight with easy hostile mobs |
| **Combat:** opening, resizing or closing | No secure child in the window, so all of it works. Memory, globals and Divide and Conquer wait for the end of the fight |
| **Secrets** in a place we do not expect | One reader for all values; "hidden" instead of an error |
| **Cost** higher than thought | The recorder measures itself and slows down; off by default outside the page |
| `Window.lua` is at the edge of what Lua 5.1 allows (200 locals in a file, 60 from outside in a function) | It is split in step 1, before anything is added |
| DaylightUI changes | Public API only, checked while building; else the plain look |
| Divide and Conquer leaves AddOns off | Saved state first, "Put everything back" always, a list to copy |
| Blame is wrong and an author gets a stranger's bug | "Which AddOn?" when not sure, and the search for known issues first |

### Files

All in `addons/!LightningBug/` unless a path is given. New files load after `Window.lua`'s needs and after the whole catching part.

| File | New | Holds |
| --- | --- | --- |
| `Look.lua` | Yes | Both looks: DaylightUI's calls, colors, buttons, chips, tabs, text boxes, scroll pills, grip. Moved out of `Window.lua`. From then on the only file that may call DaylightUI |
| `Window.lua` | | The frame, the pages, size and place, Escape |
| `PageBugs.lua` | Yes | The list, the details, the tabs. Moved out of `Window.lua` |
| `List.lua` | Yes | Search, groups, pinned, ignored. Pure |
| `Context.lua` | Yes | What is known about the moment of an error |
| `Authors.lua` | Yes | Addresses from the `.toc` fields. Pure |
| `CopyDialog.lua` | Yes | The dialog |
| `Table.lua` | Yes | One table for Blocks, Globals, CVars, Performance: columns, sorting, rows used again |
| `PageBlocks.lua`, `PageSettings.lua` | Yes | Their pages |
| `Globals.lua`, `PageGlobals.lua` | Yes | The walk, the page |
| `CVars.lua`, `PageCVars.lua` | Yes | Reading, the watch, the page |
| `Profile.lua`, `Graph.lua`, `PagePerformance.lua` | Yes | Recording, lines, the page |
| `Bisect.lua`, `PageBisect.lua` | Yes, last | The search, the page, the secure button |
| `Capture.lua` | | One call to `Context.Now` in the drain; the name of a blocked function as `call` |
| `Store.lua` | | New settings, pin, ignore, versions, `window`, limits |
| `Formats.lua`, `Report.lua` | | Context and "What I was doing" in a report; a link for any repository |
| `Init.lua`, `Button.lua`, `Broker.lua`, `Slash.lua` | | Ignored ones left out; new commands |
| `!LightningBug.toc`, `README.md`, `CLAUDE.md` | | Load order, the fields for authors, the map |

**Shared files,** one line or block each, so agree with whoever works there: `.luacheckrc` (`C_AddOnProfiler`, `C_CVar`, `ConsoleGetAllCommands`, `issecurevariable`), `tests/stubs/wow.lua`, `addons/Lustre/Lustre.toc` and `addons/GuideTandem/GuideTandem.toc` (the three fields), `tools/overview/` and the generated `Overview.lua`, `docs/agents/in-game-smoke.md`, `docs/agents/in-game-test-run.md`, `docs/plan/PLAN.md`, `docs/WORKLOG.md`, `docs/decisions/README.md`.

**ADRs,** with the next free numbers: the window with its pages, tabs, Pin and Ignore (amends ADR-0096, 0146 and 0156: the copy dialog, Escape, what Clear all leaves); reports to any author and the `.toc` fields (amends 0055); performance recording; Globals, CVars and the hook; Divide and Conquer and its secure button.

### Build steps

Each step leaves Lightning Bug working and can be released alone.

| Step | What | Needs first |
| --- | --- | --- |
| 1 | `Look.lua` and `PageBugs.lua` out of `Window.lua`. Nothing looks or works differently; every spec of today passes unchanged but for where it finds a part | Nothing |
| 2 | Pages, resizing, saved size, the fall-back list, `Table.lua`, the Settings page, the Blocks page | 1 |
| 3 | `List.lua`: search, groups, Pin, Ignore, and what the button, sound and broker count | 2 |
| 4 | The four tabs, `Context.lua`, versions, "What I was doing" | 2 |
| 5 | `Authors.lua`, the dialog, the link for any repository, the README for authors | 4 |
| 6 | Performance: recording and the table | 2; probe 5 may change the numbers |
| 7 | The graph, the last sessions | 6 |
| 8 | CVars: the list | 2; probe 3 may change the slices |
| 9 | CVars: the watch | 8, probe 4 |
| 10 | Globals | 2, probe 2 |
| 11 | Divide and Conquer | 2, probes 1 and 6. If probe 1 says no, it is left out and the page's place stays empty |
| 12 | About, store page, `CLAUDE.md`, the checklists, a full run in the game | All |

Steps 3, 4, 6, 8 and 10 touch different files and can go side by side after step 2, apart from `Store.lua` and the `.toc`.

### Steps 1 to 4, as built

- **No page or button for what is not there:** the tabs are Bugs, Blocks and Settings. About stays the button at the top.
- **Copy has no dialog yet** (step 5). It opens the Report tab, selects all and asks for the copy keys. Enter in the search box does the same.
- **A pinned problem shows whatever session it is from,** first in the list.
- **The tiles leave ignored problems out,** like the button and the broker text, until "Show ignored" is on.
- **"Session / all" stays a button** under the list, as before.
- **Without the game's menu,** Ignore takes the smallest way: this problem.
- **The Settings page also has the minimap button's switch.** The format of a copy stays on the Report tab.
- **The steps were built in one go,** not one after the other, so only the end of step 4 was tested as a whole.

### Steps 5 to 7, as built

- **The dialog takes the place of the Bugs page** and is no layer above it, so nothing behind it can be clicked. Escape or "Back" brings the page back.
- **"Just the text" is a row of its own,** always there, with the three formats and "With locals". Copy opens on it, so Copy and the copy keys work as before. Report opens on the best place.
- **"What were you doing?" stays on the Report tab** and is carried into the dialog.
- **"Copy as" on the Report tab still copies right there.** That is also what Copy does if the dialog ever fails.
- **For one of our AddOns the first row is always our own form,** whatever its `.toc` says.
- **No `@` in an address,** because what stands before it can look like another site.
- **The table is read in one go,** not in slices: research 43 measured 0.02 ms for 91 AddOns, and the table asks five times that.
- **Two slow samples in a row,** not one, bring the slow pace (one sample in 10 seconds), so that a single hitch does not.
- **Every `/reload` ends a session,** as the game's own counters do.

### Steps 8 and 10, as built

- **No watch, no Divide and Conquer.** Research 43 answers probes 2, 3 and 5 only. So the CVars page has no chip "Changed this session", no column "Changed by" and no setting `cvarwatch`, and there is no page for Divide and Conquer.
- **Both pages read by themselves when they open,** because research 43 measured little. Globals does it once and then only for "Look again"; CVars each time. Closing the page stops the work.
- **`Slices.lua` is new:** 4 ms a frame for both. The list of all names, or of all settings, comes in one go before that: about 15 ms and 5 ms.
- **The expected globals are behind a chip** and not in a folded group. A name that begins with the AddOn's own is expected only when its folder or title has three letters or more.
- **Names without a folder** stand under "No AddOn is named": typed in chat, or marked by the game itself.
- **The help text and the marks of a setting** stand in a box below the table. A value shows up to 200 bytes there too.
- **No reset line** for a setting only the game may change, nor for a default that is empty or not one plain word.

### Probes

Typed in chat, on a character out of a fight unless it says otherwise. The game may ask once whether to allow such lines. Turn Lightning Bug on, so that refused actions are listed. Probes leave small things behind until a `/reload`.

#### Probe 1: who may reload?

```text
/run C_UI.Reload()
```

```text
/run local b=CreateFrame("Button",nil,UIParent,"UIPanelButtonTemplate")b:SetSize(90,30)b:SetPoint("CENTER")b:SetText("A")b:SetScript("OnClick",function()C_UI.Reload()end)
```

Then click A. After it, both lines of B, and click B:

```text
/run LBP=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate,UIPanelButtonTemplate")LBP:SetSize(90,30)LBP:SetPoint("CENTER",0,50)LBP:SetText("B")
```

```text
/run LBP:RegisterForClicks("LeftButtonUp")LBP:SetAttribute("useOnKeyDown",false)LBP:SetAttribute("type","macro")LBP:SetAttribute("macrotext","/reload")
```

- **B reloads:** build Divide and Conquer as designed, whatever A does.
- **Only A reloads:** a plain button is enough, and all of the secure button goes away.
- **Neither:** Divide and Conquer is not in the release, as the owner set it.
- **Also for `Replace.lua`,** which calls `C_UI.Reload` after it turned BugGrabber off: when A does not reload, its words "type /reload" stay as the way out.

#### Probe 2: does the game name who made a global?

```text
/run LBProbe=1 print(issecurevariable("LBProbe")) print(issecurevariable("UIParent")) print(issecurevariable("LightningBugDB")) print(issecurevariable("DaylightUI"))
```

```text
/run local t,n=debugprofilestop(),0 for k in pairs(_G)do n=n+1 end print(n,debugprofilestop()-t)
```

- **`false` and the folder for the last two, `true` for `UIParent`:** as designed.
- **`false` without a folder:** the page lists names in one group, "AddOns", without blame.
- **An error, or always `true`:** the switch "Watch new names" instead.
- **The second line over 50 ms:** the page does not read by itself when it opens, only on a click on "Look".

#### Probe 3: can we read all CVars, and how fast?

```text
/run local d=debugprofilestop local t=d()local c=ConsoleGetAllCommands()print(#c,d()-t)t=d()for _,v in ipairs(c)do if v.commandType==0 then C_CVar.GetCVarInfo(v.command)end end print(d()-t)
```

- **Two times and no error:** as designed. Under 20 ms for the second: no slices needed.
- **An error at `GetCVarInfo`:** each name through `pcall`; those that fail are left out and counted.
- **0 commands, or the first call refused:** the page has only the settings changed while the watch is on, and a search by exact name.

#### Probe 4: who changes a CVar?

```text
/run hooksecurefunc(C_CVar,"SetCVar",function(n)print("HOOK",n,debugstack(3))end)
```

```text
/run local f=CreateFrame("Frame")f:RegisterEvent("CVAR_UPDATE")f:SetScript("OnEvent",function(_,_,n,v)print("EVENT",n,v)end)
```

Then change one setting in the game's options, one in an AddOn that changes such settings, and type `/console scriptErrors 0`. Then fight an easy hostile mob for a minute with the hook on, and look at Blocks. `/reload` at the end.

- **HOOK with the AddOn's folder:** as designed.
- **HOOK without a folder:** "Changed by" goes; "Changed this session" stays.
- **EVENT but no HOOK** for a change: that row says "The game or you".
- **Any blocked action that does not come without the hook:** no hook at all.

#### Probe 5: what does the profiler cost, and is it readable in a fight?

```text
/run local d,A,t,n=debugprofilestop,C_AddOns,0,0 t=d()for i=1,A.GetNumAddOns()do if A.IsAddOnLoaded(i)then n=n+1 C_AddOnProfiler.GetAddOnMetric((A.GetAddOnInfo(i)),1)end end print(n,d()-t)
```

```text
/run local v=C_AddOnProfiler.GetAddOnMetric("DaylightUI",1)print(C_AddOnProfiler.IsEnabled(),issecretvalue(v),v)
```

```text
/run local d=debugprofilestop local t=d()UpdateAddOnMemoryUsage()print(d()-t)
```

The second line also while fighting an easy hostile mob.

- **First under 0.5 ms:** as designed. Up to 2 ms: 10 seconds between samples. Over 2 ms: only the 20 most expensive, by `GetTopKAddOnsForMetric`.
- **Secret in a fight:** recording pauses there, and the graph shows a gap.
- **Not enabled:** the page has memory only.
- **Memory over 50 ms:** only the button measures, from the first day.

#### Probe 6: does turning an AddOn off and on again leave it as it was?

Pick an AddOn that is on for all characters; here Lustre.

```text
/run local a,g,A="Lustre",UnitGUID("player"),C_AddOns local function p()print(A.GetAddOnEnableState(a,g),A.GetAddOnEnableState(a))end p()A.DisableAddOn(a,g)p()A.EnableAddOn(a,g)p()A.ResetAddOns()
```

- **First and last line alike:** put back for this character only.
- **The second number is 1 at the end and was 2:** putting back also calls `EnableAddOn(name)` for all characters, for those AddOns that were on for all.
- **An error with the GUID:** try the character's name instead of it, typed by the tester and not written down.

#### Probe 7: does a blocked action have a stack?

Attack an easy hostile mob, then:

```text
/run ActionButton1:Hide()
```

Open Lightning Bug and look at the new blocked action.

- **The stack has lines:** the Stack tab shows them, and Blocks gets a column "Where".
- **Nothing useful:** the tab says "The game does not say where this came from."

### Specs

In `tests/LightningBug/`, run with `luajit tests/run.lua LightningBug`.

| Spec | Covers |
| --- | --- |
| `pages_spec.lua` | Each page in both looks; a page that fails, alone, and the error in the list; Bugs failing and the plain list; nothing of DaylightUI called on a refresh; `/lbug` opening on Bugs |
| `size_spec.lua` | 780 x 600, 980 x 660 and 1600 x 1000: nothing overlaps or leaves the window, at text scales 1 and 1.5; a broken saved size; a screen smaller than the window; reset |
| `list_spec.lua` | Search with many words and with `%`, `[` and letters outside English; groups, order, folds; what is hidden and why; nothing read while something is hidden |
| `keep_spec.lua` | Pin against the limit and Clear all; Ignore in its three ways, its end with a new version, its limits; no sound, button or chat for ignored ones; an older saved file |
| `tabs_spec.lua` | The four tabs, empty ones too; locals off and on; context once for a drain, before login, with a secret zone; versions; a new error does not take away what is being read |
| `authors_spec.lua` | Each field and its order; `Group` and dependency; addresses with spaces, color codes, 5,000 letters or `javascript:`; library pages; a GitHub address with `.git` or a path behind it |
| `dialog_spec.lua` | Both looks; focus and selection; unsure blame; each place; links under 8,000; names out of all of them; no locals in a link; Escape twice |
| `blocks_spec.lua` | Rows, old saved actions, sorting, the switch when off |
| `cvars_spec.lua` | Private names never read (the stub raises if they are); equal numbers; cut values; slices; the watch off means no hook and no event; blame from a stack |
| `globals_spec.lua` | The three groups; no foreign `__index` runs; a name added while it reads; without `issecurevariable` |
| `profile_spec.lua` | Rings going round; gaps; secret or missing values; off, window, always; slower when costly; memory not in a fight; the saved sum; nothing at all with the window closed |
| `graph_spec.lua` | Points, largest in a piece, axis steps, lines used again, one AddOn and four |
| `bisect_spec.lua` | One guilty, two together, one inside a suite, none; the number of steps; a marked AddOn; a wrong state after a reload; another character; putting back exactly; the button anchored to `UIParent` only and gone when a fight starts |
| `settings_spec.lua` | Each switch against its `/lbug` command, both ways |

The stubs gain the profiler, the console list, `C_CVar.GetCVarInfo`, `issecurevariable`, AddOn states for each character and resizing. `window_spec.lua`, `window_look_spec.lua`, `formats_spec.lua` and `report_spec.lua` follow the moved parts.

### Test steps for the game

Write them into the checklists when building. In one go, with DaylightUI on; then steps 1 to 6 again with DaylightUI off.

| # | Do | Expect |
| --- | --- | --- |
| 1 | `/lbug test`, then `/lbug` | The window opens on Bugs. The test error stands in a group "Lightning Bug" |
| 2 | Pull the grip as small as it goes, then as large as the screen. `/reload`, open it | Nothing overlaps. Size and place are kept. Right-click on the grip brings the first size back |
| 3 | Type a part of the error in the search box; Up, Down, Tab, Escape, Escape | The list follows; the keys pick lines and tabs; the first Escape empties the box, the second closes the window. The character does not move |
| 4 | Pin one problem, ignore another, then Clear all with two clicks | The pinned one stays. The ignored one comes back only with "Show ignored". Cause it again: no sound, no button |
| 5 | Open all four tabs. Turn locals on, `/lbug test` again | Locals appear, one on a line. Context names the zone and "not in a fight" |
| 6 | Copy, the copy keys, paste into a text file. Then each place in the dialog | The text arrives whole. No name of a character or realm in it |
| 7 | Pick an error of another AddOn with a GitHub address, copy the link, open it in a browser. Do not submit | A new issue with title and text. Record what happens when that author has a form |
| 8 | Fight an easy hostile mob. Meanwhile open, resize, search, change pages, copy and close | All of it works. No blocked action of Lightning Bug on Blocks |
| 9 | Performance, 5 minutes, with a fight against easy hostile mobs in it | The graph goes on in the fight. Memory is not measured there. Lightning Bug's own line stays near zero |
| 10 | Set "Always", close the window, play 10 minutes, open it | The graph has those 10 minutes. `/reload`: the last session is in the tooltip |
| 11 | CVars: compare three values with the game's options. Turn the watch on, change one in an AddOn | They match. "Changed by" names the AddOn. No account or realm in the list |
| 12 | Globals, pick an AddOn you know | Its names, and no hitch you can feel. Record the time it says |
| 13 | Blocks, after `/run ActionButton1:Hide()` in a fight with an easy hostile mob | One row, with times and "in a fight" |
| 14 | Divide and Conquer with a small test AddOn that raises an error at login | It names that AddOn. Record the number of reloads. "Put everything back": the AddOn list is as before, on another character too |
| 15 | Start it again. At the Reload button, walk into an easy hostile mob; close the window in the fight | The button goes before the fight. The window closes. After the fight it is back |
| 16 | Change DaylightUI's theme and text scale with each page open | Every page follows and stays readable |

### For the owner to decide

1. **The names of the `.toc` fields.** Other authors will write them into their files, so they cannot change later. Recommendation: `X-LightningBug-Report`, `X-LightningBug-Discord` and `X-LightningBug-Note`, as first proposed.
2. **The timeline** (errors, fights, zones and reloads on one line) stands in the order above but not in the list for the first release. Recommendation: after the release. It needs a record of its own, and nothing here depends on it.
