# Info Bar SDK: items from other AddOns

The owner's wish: "We could provide an Info Bar SDK as well." It is in the first release ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)). Build steps 1 to 5 are built and covered by specs, and none of it has been seen in the game. LibDataBroker (step 7) waits for the owner. `addons/Lustre/API.md` is a proposal until the first release, and it gives no license yet. It replaces the section "Later: items from other authors" of [info-bar.md](info-bar.md).

**In short:** Lustre gets one global, `LustreAPI`. Another AddOn asks it for the Info Bar with a version, gets a handle, and adds items: plain data, no frames. Everything it gives is checked before our bar draws it. An error stops that one item and names that AddOn. No library goes into the other AddOn.

"Proven" below means read in source: our files, DaylightUI 3.5.3 as installed, or Blizzard's UI source at build 1.60.1.71427. What only the game can show is under Probes and Test steps.

## What the player sees

- **Add an item** lists our items first, then those of other AddOns by name: "Quests done, from Angler". An item never puts itself on a bar.
- On the bar it looks like ours: same font, colors, icon or name in front, looks, red badge for a warning, dragging.
- Its tooltip has our form. The first line is the item's name, the last one before the clicks says "From Angler."
- Under Settings for, it has our rows (In front, Icon colors, Icon color) and then its own.
- In the list, the note beside it says "from Angler" when there is nothing more urgent to say.
- When it breaks: it leaves the bar, one line in chat says "Quests done stopped: an error in Angler.", the page says the same, and the error catcher has the report. The other items go on.
- When its AddOn is off, the item is gone from bar and page. Its place and settings stay saved and come back with it. Proven for the place: `clean()` in `InfoBar/Settings.lua` keeps ids nobody registered, and `plan()` in `Page.lua` leaves them out.

## Settings

| Key | Default | Words on the page |
| --- | --- | --- |
| `infoBar.others` | `true` | **Items of other AddOns.** "AddOns can offer items for your bars. Nothing shows until you add it. Off: theirs leave your bars, and come back when you turn this on." |
| `infoBar.broker` | `true` | **Also from LibDataBroker.** "A common way for AddOns to offer a number or a word. Mere buttons are left out." Hidden while `others` is off. Comes with step 7 |
| `infoBar.items.<saved id>.*` | the item's own | `show`, `iconStyle`, `iconColor` as for our items, then the author's keys |

Both switches stand in the card "AddOns that add more", under a text row that names who offers what: "Angler: 2 items". With nobody there it says "No other AddOn offers an item now." The defaults go in `infoBarDefaults()` in `Core/Plugin.lua`.

**The saved id.** An author's item is `x__<AddOn>__<key>`. Every byte of the folder name outside `A-Z a-z 0-9` becomes `_` and two hex digits, so `My_Mod` is `My_5fMod`. That is never ambiguous, has no dot (a dot would split DaylightUI's setting path), and fits `^[%w_]+$`, which `IB.Register`, `IB.Move` and the `SettingChanged` handler in `Bars.lua` ask for. None of our ids holds `__`. A LibDataBroker object is `ldb__<name>`, written the same way.

## The entry point

One new global, `LustreAPI`. It needs an ADR and an entry in `.luacheckrc`. It is meant for everything Lustre may ever offer, so a second one is not needed.

```lua
EventUtil.ContinueOnAddOnLoaded("Lustre", function()
    local bar = LustreAPI and LustreAPI.InfoBar("Angler", 1, 0)
    if not bar then
        return
    end
    bar.Add("quests", {
        name = "Quests done",
        icon = "Interface\\Icons\\INV_Misc_Book_09",
        events = { "QUEST_TURNED_IN" },
        cells = function()
            return AnglerDB.quests
        end,
    })
end)
```

- `LustreAPI.InfoBar(addon, major, minor)` gives the handle, or `nil` and a word: `"addon"` (no such folder), `"old"` (this Lustre is older than asked), `"gone"` (that major has ended), `"version"` (major or minor is not a number), `"off"` (DaylightUI refuses plugins). The same AddOn and major get the same handle.
- `LustreAPI` is `nil` when Lustre is not there, or when DaylightUI is missing or too old: `Core/Plugin.lua` then sets no `ns.me`, and the file returns as every other one does.
- It sets no permission. An AddOn can give another's name; nothing in Lua can prevent that, and nothing is gained by it.

### Load order, both ways

| Case | What happens |
| --- | --- |
| The other AddOn loads before Lustre | `ContinueOnAddOnLoaded` waits for Lustre's `ADDON_LOADED`, which comes after all its files. Proven in `Blizzard_SharedXML/EventUtil.lua` |
| It loads after Lustre, or on demand | The same call runs the function at once |
| Lustre is not installed | The function never runs. Probe 1 asks whether the call itself stays quiet |
| It wants the handle while its files load | `## OptionalDeps: Lustre` in its `.toc`, then a plain `if LustreAPI then`. Documented as the second way |
| An item comes after login | It joins the menu at once, and fills its saved place. Its settings get a card of their own after "Settings" |

`IB.Register` may run at any time: it ends in `IB.Apply()`, which does nothing before login. The page makes its rows once, at login (`addCards` in `Page.lua`), so a later item needs the extra card. `me.AddOptionsGroup` takes cards after login too: proven, `DaylightUI/API.lua` 3954 to 3962 and `placeGroup` from 1939.

## Versions and the promise

- `LustreAPI.InfoBar` has a **major** and a **minor**, apart from Lustre's own version. It starts at 1.0. `LustreAPI.versions.InfoBar` is `{ 1, 0 }`, to read.
- **Minor** goes up when something is added. Nothing that worked may change. An author asks for the lowest minor that has what they use.
- **Major** goes up when something promised changes or goes. The old major keeps working beside the new one until its end date, because each major has a builder of its own: `MAJORS[1]` makes the handle, and a later `MAJORS[2]` leaves it alone.
- **End of support:** a date in the changelog, in `API.md`, in the types (`---@deprecated`) and in `LustreAPI.Check`. At least 180 days after the release that announces it is the proposal; `API.md` says that it is not decided. Nothing is taken away before the date, and only by an update: no code compares dates, or an item would stop by itself on some morning.
- **Promised:** the handle's calls, the fields of an item, of a cell and of a row, the tooltip's calls, the color words, the icon names listed in `API.md`, the words of refusal, and the saved id.
- **Not promised:** sizes, looks, order in the menus, how often we ask, and everything not in `API.md`.

`LustreAPI.Check("Angler")` is for authors. It prints in chat: the version asked for, each item and whether it is shown, what was refused and why, and the end date of the major asked for, once it has one. Single fields have no end date: taking one away needs a new major. Players get no such lines.

## The handle

| Call | What it does |
| --- | --- |
| `bar.Add(key, item)` | Offers an item. `true`, or `false` and what was wrong. `key`: letters, digits and `_`; saved, so keep it once shipped |
| `bar.Update(key)` | Something changed: read it again. At most ten draws a second for one item; more calls are joined. Also asks `available` again |
| `bar.Get(key, setting)` | One of the item's settings, or its default. A color comes as a copy |
| `bar.Set(key, setting, value)` | Saves one. `false` before login, for a setting not in `defaults`, or for a value of another type |
| `bar.IsShown(key)` | Whether it stands on a bar that is shown |
| `bar.IsUpright(key)` | Whether that bar is upright, where texts are narrow |

No call raises an error into the author's file: a refused item must not stop the rest of their AddOn from loading. It answers `false`, and the error handler gets the reason.

## An item

| Field | Needed | What it is |
| --- | --- | --- |
| `name` | yes | On the page, in the menu, in the tooltip. Up to 40 letters |
| `cells(get)` | yes | What the bar shows: a text or number, one list of cells, or `nil` for nothing now |
| `label` | | The word before the value, when the player picks words. Left out: `name`. `false`: none |
| `icon` | | One of our names, a file, its number, `{ atlas = "..." }`, or `function(get)` that gives one |
| `events` | | Names, or `{ "UNIT_AURA", "player" }` with units. Heard only while the item is on a shown bar |
| `event(event, ...)` | | Sees each event first. `false`: nothing to read again |
| `every` | | Seconds between two reads, 1 or more. Only where the game has no event |
| `start()`, `stop()` | | It goes on a shown bar, or leaves it. For the author's own timers |
| `available()` | | `false`: cannot be used now, so it is not offered and not shown |
| `defaults` | | Its settings: switches, numbers, words, colors `{ r, g, b }`. Keys of letters, digits and `_`, except `show`, `iconStyle` and `iconColor` |
| `options` | | A list of rows, below |
| `tooltip(tip, get)` | | Left out: the name and "From Angler." |
| `click(button, frame)` | | `"LeftButton"` or `"RightButton"`. `frame` only to open a menu at, with `MenuUtil.CreateContextMenu` |
| `broker` | | With step 7, as minor 1.1: the name of the author's own LibDataBroker object, so that it is not offered twice. Not in 1.0 |

**A cell:** `{ text, color, dim, icon, label, bar = { value, max, color } }`. At most 6 cells. `text` and `label` are plain strings or numbers of up to 60 letters; color, picture and link codes are taken out. On an upright bar a text wraps to at most three lines. `custom`, `solidColor` and the separate `secret` field of our own items do not exist here.

**A color:** `"TEXT"`, `"VALUE"`, `"LABEL"`, `"TITLE"`, `"GOOD"`, `"WARN"`, `"BAD"`, `"OFF"`, or `{ r, g, b }`. The words follow the player's DaylightUI. `"BAD"` is white on a red badge ([ADR-0174](../decisions/ADR-0174-a-number-that-warns-stands-on-a-red-badge.md)). All eight words exist in DaylightUI's `API.Colors()` (`API.lua` 1790).

An unknown field is refused by name in `Check` and through the error handler, and the item still works. So a typo is found, and an item written for a later minor does not die.

### Options rows

A list, not a function, so that it can be checked when the item is added. All have `key` (one of `defaults`), `label`, and optionally `desc`, `hidden(get)`, `disabled(get)`.

| `type` | More fields | What we make of it |
| --- | --- | --- |
| `"switch"` | | DaylightUI's `toggle` |
| `"slider"` | `min`, `max`, `step` | `slider` |
| `"color"` | | `color` |
| `"choice"` | `choices = { { id, label } }` | `Kit.MenuRow` from `PageKit.lua`, which gets its `current` and `choose` from us |
| `"text"` | no `key` | A line of words |

Names of our own instead of DaylightUI's rows: then a change there is ours to absorb, and not every author's. At most 20 rows, a label of at most 48 letters (200 for `text`), 40 choices. Our list of choices cannot be grayed out, so a choice that is `disabled` offers only the one in use. `ownRow` in `Page.lua` already makes the short key long and hides the row while another item is in focus.

### The tooltip

`tip` is a guarded stand-in for the builder in `Tip.lua`, with these calls only: `tip:Title(name, value)`, `tip:Head(text)`, `tip:Row({ icon, left, right, color, rightColor, dim })`, `tip:Bar(value, max, text, color)`, `tip:Text(text, color)`, `tip:List(rows, max)`, `tip:More(n)`, `tip:Rule()`, `tip:Click(words)`.

- When the first call is not `Title`, we put the item's name there.
- At most 40 lines. Then "and more" stands at the end.
- What the author writes is kept first, and drawn when their function came to its end. So an error in the middle leaves no half a tooltip.
- It works only while the tooltip is being filled. An author who keeps `tip` and calls it later would write on a tooltip that belongs to someone else by then, so later calls do nothing and are reported.
- `Buttons` is not offered: it puts secure buttons under the pointer. `Source` is ours: "From Angler."

## How it works

One file, `InfoBar/Public.lua`, after `InfoBar\Bars.lua` and before the first item in the `.toc`. It turns an author's item into one for `IB.Register`, with every function wrapped. `Items.lua`, `View.lua` and `Tip.lua` keep their shape.

- **Checked copies.** The item is copied field by field. What `cells` gives is copied into a table kept for that item, so a read makes little garbage. This matters beyond tidiness: `IB.Draw` runs inside `IB.Guard` (`flush` in `Items.lua`), and an error in `View.lua`, for example `SetValue(nil)`, stops **all** bars until a reload. So nothing unchecked may reach the view.
- **Calls.** `xpcall(fn, handler, ...)`, where `handler` calls `ns.Report`. It runs while the author's function is still on the stack, so an error catcher sees their files and lines. After a `pcall`, as in `ns.Try`, the stack would be ours. Blizzard passes arguments through `xpcall` in the same way (`Blizzard_SharedXMLBase/FunctionUtil.lua`, line 4). Probe 2 makes sure.
- **Draws.** The wrapped `event` always answers `false` and asks for an update. Updates wait 0.1 seconds and are joined, then go to `IB.Refresh`.
- **Events.** Each name goes through `C_EventUtils.IsEventValid` when the item is added. `COMBAT_LOG_EVENT` and `COMBAT_LOG_EVENT_UNFILTERED` are refused by name, with every other event that begins with `COMBAT_LOG_`: the combat log is closed to AddOns, and a blocked call would be blamed on Lustre, whose frame it is. So are events for which `C_EventUtils.IsCallbackEvent` says yes, because a frame cannot hear them.
- **Availability.** `bar.Update` compares `IB.Available` with the last answer. When it changed, it calls `IB.Apply` and `API.RefreshOptions`.
- **The owner's name** is the `Title` of their `.toc` by `C_AddOns.GetAddOnMetadata`, in `ns.Try`, without color codes, else the folder.
- **The player's switch.** With `infoBar.others` off, the wrapped `available` answers `false` without asking the author. Nothing of theirs runs then.

### Errors

| Where | What happens | What is reported |
| --- | --- | --- |
| A bad field in `Add` | Without `name` or `cells`: refused. Else that field is left out | Our words |
| `cells`, `start`, `event`, `icon` | The item is off until a reload (`IB.BreakItem`), one line in chat | The error as it was raised |
| A wrong kind of value in a cell | That cell is left out, the item goes on | Our words, once |
| `tooltip` | The tooltip is the plain one until a reload, the item goes on | The error |
| `click`, `stop`, `available`, `hidden`, `disabled` | Only that call fails. After an error in `available` the item is not shown | The error |

An error raised in the author's file begins with its path, so Lightning Bug blames the right AddOn (`Text.Blame`). Our own words begin with `Interface/AddOns/Angler/ Info Bar item "quests":` for the same reason: `Text.FolderOf` finds the folder there. `ns.Report` hands each message on once, so a broken item cannot flood anyone. The page's sentence "An error in Lustre stopped this item" gets the other AddOn's name for such items.

### Secret values and combat

- **Where a secret may go:** the `text` of a cell, `value` and `max` of a bar, and `left`, `right`, `text`, `value` and `max` in a tooltip. We hand it unread to `FontString:SetText`, `StatusBar:SetValue` or the tooltip's line, as for our own items. On the bar it has a fixed width of 46 units, on one line.
- **Where not:** name, label, color, icon, `dim`, a setting, or the answer of `available`. Each is asked with `issecretvalue` before anything else. A secret there counts as a wrong value.
- We ask before we compare, cut, clean or join. Arguments of an event go to `event(...)` untouched: secrets in them are the author's to handle.
- **In a fight** the bar works as always: no frame of it is protected (top of `Bars.lua`). A click runs in the author's own insecure code, so no casting, no item use, no targeting. `bar.Add` works in a fight.
- **No secure buttons.** Ours is one shared button of DaylightUI, laid over the hearthstone. Given to others, one wrong attribute would be a blocked action in Lustre's name.

### What is never public

`ns`, `IB`, frames of ours except the `frame` of a click, `custom`, where items stand and how to move them, other items and their settings, the gold ledger, the friends and guild history, the channel between players, and DaylightUI's internals. An author cannot see what else is on the bar. They can be told later what they need; a call once given cannot be taken back quickly.

## LibDataBroker

LibDataBroker is the common table where AddOns put a launcher (a button) or a data source (a text).

**Recommended: yes, show its data sources as items, without any work of their authors, and never its buttons.** This changes [ADR-0112](../decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md) ("No LibDataBroker") and [ADR-0137](../decisions/ADR-0137-how-the-info-bar-is-laid-out.md), so the owner must say yes. Their reason was that most AddOns use it only for a button that opens their settings. That is right. In the AddOns installed here, by reading their files:

| Kind | Who |
| --- | --- |
| Launcher | BigWigs, Shortest Path, Spoken, Dungeon Journal, Dungeon Journal Enhancer, Lueur, EasyFind, Leveling BiS, Azeroth Pilot Reloaded |
| "Data source" without a text, so a button too | Guidelime, RestedXP |
| "Data source" whose text is only its own name at first, so a button too | Questie |
| Data source with a text | Daylight Fishing, Talents Forever, Gleamstone, Lightning Bug |

So the rule filters by what there is to show, and not by the type alone:

- `type` is `"data source"`, and `text` or `value` is not empty and not merely its own name or label. An object that stands on a bar already stays an item while its text is empty.
- "Lightning Bug" is left out, because it has an item of its own. So is an object named in an author's `broker` field.
- Lustre **ships no copy** of the library. It asks `LibStub("LibDataBroker-1.1", true)` and reads what others brought, as `Items/LightningBug.lua` does. Without the library there is no such item.
- We look at login, when the library tells of a new object (`LibDataBroker_DataObjectCreated`), and when Add an item opens. Changes are heard only for objects on a shown bar, through `LibDataBroker_AttributeChanged_<name>`, in `start` and `stop`.
- The cell is `text`, else `value` and `suffix`, cleaned and cut. Icon and label are the object's. `iconCoords` is followed.
- `OnTooltipShow` gets the game's `GameTooltip`, after our title line, because authors call any of its methods. An object with only `OnEnter` shows its name. `OnClick(frame, button)` is called as usual.
- Errors name the object, and its AddOn when `tocname` is there.

It is a file of its own, `InfoBar/Broker.lua`, on the same checks. If the owner says no, leave out that file, the switch and the `broker` field; nothing else changes.

**Which to use**, for `API.md`: LibDataBroker when the data should show in any bar AddOn. `LustreAPI` for several cells, progress bars, own settings and a tooltip in the player's look. Both together, with `broker` set, is fine. `me.AddDataText` of DaylightUI shows in DaylightUI's own bar, not in ours: there is no public call that lists those texts.

## Documentation, example, types

- **`addons/Lustre/API.md`** is the one source of truth and ships with Lustre, so every author has the version that matches. It holds: a complete item to paste, the load order, every table above, secrets and combat in ten lines, versions and end dates, and "When it does not show" with `LustreAPI.Check`.
- **The learn site** comes after the first release, as ADR-0181 says of player pages. Then `learn/developer/lustre/info-bar.md` is made from `API.md` and published from the release tag ([ADR-0036](../decisions/ADR-0036-player-and-developer-documentation-on-vanishsvault-com-learn.md)). So `API.md` uses only headings, lists, tables, code and plain links.
- **`examples/LustreInfoBarExample/`**: a `.toc` and one Lua file of about 80 lines. The item counts quests turned in this session (`QUEST_TURNED_IN` gives the quest, its experience and its money). It has one option of each kind, a tooltip with a bar and a list, a click that opens a menu, and one line that raises an error on purpose behind a switch "Break this item". It is no AddOn of ours in `scripts/addons.ts` and is never packaged.
- **`types/lustre-api.lua`**: `---@meta`, classes for the global, the handle, item, cell, row and tooltip. Our editor setup already reads `types/`; authors copy the file.
- **License.** Everything here is All Rights Reserved. `addons/Lustre/LICENSE` already allows AddOns that work with Lustre if they hold none of its code. An author who starts from the example does copy code, so the example, the types and the code blocks in `API.md` need a license of their own. See the questions.

## Not doable, or not now

| Wish | Why |
| --- | --- |
| Items that cast, use an item or target | Needs secure buttons; see above |
| Stop an author's slow code | Lua in the game cannot cut a function short. We limit how often we ask |
| Keep an AddOn from harming ours on purpose | All AddOns share one Lua. The checks are against mistakes |
| Hide a secret's length | A secret text cannot be measured, so its width is fixed |
| Frames or animations by authors | Possible, but then looks, sizes, upright bars and dragging are no longer ours to keep right |
| Take an item back with a call | `available` does it. A removed item would lose the player's place |
| A bar of its own for an AddOn | The player decides about bars |

## Risks

| Risk | What we do |
| --- | --- |
| **Taint** | We only call author code from insecure frames of ours. The tooltip is the game's own, filled by its methods as today. We write no field on it. A tooltip of a LibDataBroker author may: the same happens in every bar AddOn |
| **Combat** | Nothing protected is touched |
| **Secrets** | Asked first, everywhere. The specs use the stubs' secret values for every field |
| **Cost** | While no foreign item is on a bar: a table for each offer, no event, no timer. On a bar: at most ten reads a second, and `every` of 1 or more |
| **A promise made too early** | Few calls, no frames, and a list of names in a spec that fails when one changes |
| **Changes in DaylightUI** | Authors see only our words. Rows and colors are translated in one place |
| **A frozen saved id** | It is made from folder and key. An author who renames the folder loses places; `API.md` says so |

## Files

"Shared" means that other work touches the file too.

| File | Change |
| --- | --- |
| `addons/Lustre/InfoBar/Public.lua` | New: the global, versions, checks, wrappers, `Check` |
| `addons/Lustre/InfoBar/Broker.lua` | New, step 7 |
| `addons/Lustre/InfoBar/Page.lua` | Shared: menu, note, broken text, late card, switches |
| `addons/Lustre/InfoBar/Settings.lua` | Shared: `IB.CleanText(text, most)` taken out of `IB.CleanName` |
| `addons/Lustre/InfoBar/Items.lua` | Shared: `from` in `IB.Items()`, and a call to the page for late items |
| `addons/Lustre/Core/Plugin.lua`, `addons/Lustre/Lustre.toc` | Shared: the default of `others` and one line; `broker` and its line with step 7 |
| `addons/Lustre/API.md` | New |
| `examples/LustreInfoBarExample/` | New: `.toc`, `Example.lua`, `README.md`, which says that no license is given yet. A `LICENSE` after the owner's answer |
| `types/lustre-api.lua` | New |
| `tests/Lustre/infobar_public_spec.lua`, `infobar_public_page_spec.lua`, `infobar_example_spec.lua`, and their helper `infobar_public.lua` | New |
| `tests/Lustre/infobar_broker_spec.lua` | New, step 7 |
| `addons/Lustre/PageKit.lua` | Shared: `Kit.AddCard` takes the card to follow |
| `tests/Lustre/infobar_api_v1.txt` | New: the promised names |
| `.luacheckrc`, `package.json`, `scripts/addons.ts`, `scripts/dev-link.ts` | Shared: the global; `examples` in the Lua checks and in Lustre's `extraPaths`; `--examples` for dev-link |
| `docs/decisions/`, `docs/plan/info-bar.md`, `addons/Lustre/CLAUDE.md`, `addons/Lustre/README.md`, root `CLAUDE.md`, `docs/next-test.md` | Shared: the ADRs, and pointers to this |

Two ADRs, with the next free numbers: the public global with its version promise and license; and LibDataBroker, which amends 0112 and 0137.

## Build steps

1. The first ADR, the entry in `.luacheckrc`, and `infobar_api_v1.txt` from the tables above.
2. `Public.lua` without the page: `InfoBar`, `Add`, the copies, wrappers, `Update`, `Get`, `Set`, `Check`. With its spec.
3. The guarded tooltip and the translation of option rows. With specs.
4. The page: menu, notes, error words, the `others` switch, the card for late items. Look at the page in the headless specs for long names.
5. `API.md`, the types and the example, with the spec that runs them.
6. `bun run check`, then the game: probes and test steps 1 to 10.
7. After the owner's yes: the second ADR, `Broker.lua`, its switch and spec, test steps 11 and 12.

Steps 1 to 5 need no answer from the game.

## Specs

- **The contract:** the names in `infobar_api_v1.txt` are exactly those of the handle, the tooltip, the item, cell and row fields, the color words and the words of refusal. The types and the tables of `API.md` name the same ones. Taking a line away fails until a new major exists.
- **The documents work:** the first code block of `API.md` and the whole example run in the harness, go on a bar and draw.
- **Versions:** 1.0 gives a handle; 1.99 gives `"old"`, 2.0 gives `"old"`, 0.9 gives `"gone"`; a pretended second major leaves the first alone.
- **Load order:** the other AddOn first, Lustre first, on demand after login, without DaylightUI (`LustreAPI` is `nil`, no error).
- **Ids:** folders with `!`, `_`, `-`, a dot and a space give different ids, and a setting under each is saved and read.
- **Errors:** each function of an item raises one. The others still draw, `ns.infoBarError` stays `nil`, the handler gets the author's message once, unchanged.
- **Bad values:** every field of a cell and of a row gets `nil`, a table, a function, `NaN` and a secret. The bars live.
- **Secrets:** allowed places show one without reading it, all others refuse it.
- **Limits:** 100 updates in a second give at most ten reads; 500 tooltip lines give 40; a kept `tip` does nothing later.
- **Off means off:** with `others` off, or the item on no bar, no function of the author runs but those of the page, and no event is registered.
- **Places stay:** a boot without the AddOn and one with it again give the same place and settings.
- **Broker:** launchers, and data sources that are empty or show only their name, are not offered; a text that comes later is found; a name taken by `broker` is not offered twice; no library, no error.

## Probes

None of them holds up building. **All three were answered on 2026-12-31, as hoped** ([research 43](../research/43-answers-of-the-probe-addon.md)).

1. **Is waiting for an AddOn that is not installed quiet?**

   ```text
   /run print(pcall(C_AddOns.IsAddOnLoaded, "NoSuchAddOn"))
   /run print(pcall(EventUtil.ContinueOnAddOnLoaded, "NoSuchAddOn", print))
   ```

   `true` first in both: the example stays as it is. `false`: `API.md` and the example ask `C_AddOns.DoesAddOnExist("Lustre")` first, as Guide Tandem does.

2. **Does `xpcall` hand arguments on, and does the handler see the stack?**

   ```text
   /run xpcall(function(a) error("probe " .. a) end, geterrorhandler(), "works")
   ```

   Lightning Bug shows "probe works": build as planned. "attempt to concatenate" a nil value: wrap the call in a function that holds the arguments. No stack in the report: add `debugstack()` below the message, which `Text.Blame` already reads.

3. **What do LibDataBroker objects hold when one plays?**

   ```text
   /run local l=LibStub("LibDataBroker-1.1",true) if l then for n,o in l:DataObjectIterator() do print(n,o.type,o.text or o.value) end end
   ```

   Lines with "data source" and a text are what step 7 would offer. If only words that never change are among them, the switch starts off.

## Test steps for the game

Link the example with `bun run dev:link --examples --addons <path>` and restart the game. Lustre, Lightning Bug and the example are on.

| # | Do | You should see |
| --- | --- | --- |
| 1 | Info Bar page, Add an item | "Quests done, from Lustre Info Bar Example" at the end. Nothing on the bar yet |
| 2 | Add it, and point at it | It looks like the other items. The tooltip ends with "From Lustre Info Bar Example." |
| 3 | Turn in a quest | The number goes up at once |
| 4 | Change each of its settings, pick another look and an upright bar | The item follows. Long texts wrap |
| 5 | Left-click and right-click it, then drag it to another bar | The menu opens at the item. Dragging works as for ours |
| 6 | Fight an easy hostile mob. Point at it, click it and drag it | No error, and no message about a blocked action |
| 7 | Turn on "Break this item" | It leaves the bar, one line in chat. `/lbug` blames the example, not Lustre. The other items go on |
| 8 | `/reload`, with the switch off again | It is back in its place |
| 9 | Turn the example off in the AddOn list and restart, then on and restart | Gone without an error, then back in the same place with its settings |
| 10 | Turn off Items of other AddOns, then on | It goes and comes back. Ours stay |
| 11 | With step 7 built: Add an item | Objects with a text are there. BigWigs, Guidelime, Questie and other mere buttons are not |
| 12 | Add Fishing Mode of Daylight Fishing, if you have it, and click it | The text on the bar changes with the mode |

## Questions for the owner

1. **May items come from LibDataBroker?** You said no on 2026-12-28. Recommended: yes, only those with a text, never buttons.
2. **May others copy the example, the types and the code blocks of `API.md`?** Recommended: yes, under "MIT No Attribution", for those files only. Without it, nobody may start from our example.
3. **Is 180 days right as the shortest time between the announcement and the end of a call?** Recommended: yes. It can be made longer later, but not shorter.
