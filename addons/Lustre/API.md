# Lustre for AddOn authors

Your AddOn can offer items for the Info Bar of Lustre. An item is plain data and a few functions. Lustre draws it, so it looks like every other item and follows the player's colors. You need no library and no frames.

**This is a proposal until the first release of Lustre.** Until then a name or a rule here can still change. From the first release on, "Versions" below holds.

**Two things are not decided yet:**

- **The shortest time of support.** How long an old major goes on after its end was announced. 180 days is proposed, not promised.
- **The license of the examples.** The code in this file, `examples/LustreInfoBarExample` and `types/lustre-api.lua` are All Rights Reserved for now, and this file gives you no license to copy them. You may write and share AddOns that work with Lustre as long as they contain none of its code ([LICENSE](LICENSE)).

## A complete item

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

`"Angler"` is the folder of your AddOn, written exactly as the folder is.

The player finds "Quests done, from Angler" on the Info Bar page, under **Add an item**. An item never puts itself on a bar. The player can also switch off all items of other AddOns.

## When to ask

| Case | What to do |
| --- | --- |
| Always right | `EventUtil.ContinueOnAddOnLoaded("Lustre", ...)`, as above. It does not matter which AddOn loads first. Without Lustre the function never runs |
| You want it while your files load | `## OptionalDeps: Lustre` in your `.toc`, then `if LustreAPI then` |
| Your AddOn loads on demand, or adds items later | Both work at any time, also in a fight |

`LustreAPI` is `nil` without Lustre, and when DaylightUI is missing or too old for it.

## The global

| Name | What it is |
| --- | --- |
| `LustreAPI.InfoBar(addon, major, minor)` | Gives the handle, or `nil` and a word. The same AddOn and major get the same handle |
| `LustreAPI.Check(addon)` | Writes in chat what Lustre knows of your AddOn. For you, not for players |
| `LustreAPI.versions` | `LustreAPI.versions.InfoBar` is `{ 1, 0 }`: the newest major and its minor. Only to read |

Why there is no handle:

| Word | What it means |
| --- | --- |
| `"addon"` | There is no AddOn with that folder |
| `"version"` | The major or the minor is not a number |
| `"old"` | This Lustre is older than what you ask for |
| `"gone"` | The support of that major has ended |
| `"off"` | DaylightUI does not let Lustre run |

## The handle

Write its calls with a dot: `bar.Add(...)`.

| Call | What it does |
| --- | --- |
| `bar.Add(key, item)` | Offers an item. Gives `true`, or `false` and what was wrong |
| `bar.Update(key)` | Something changed: read the item again. Many calls in a tenth of a second are one. It also asks `available` again |
| `bar.Get(key, setting)` | One of the item's settings, or its default. A color comes as a copy |
| `bar.Set(key, setting, value)` | Saves one. Gives `true`, or `false` before login, for a setting that is not in `defaults`, and for a value that does not fit |
| `bar.IsShown(key)` | Whether the item stands on a bar that is shown |
| `bar.IsUpright(key)` | Whether that bar is upright. Texts have little room there |

- `key` has letters, digits and `_`, at most 40. The player's place and settings are saved under it, together with your folder's name. **Keep both once you shipped them.**
- No call raises an error into your file. What is wrong goes to the error catcher, and your AddOn goes on.
- Do not call `bar.Set` or `bar.Update` inside `cells` or `tooltip`: each makes the item be read again.

## An item

Only `name` and `cells` are needed.

| Field | What it is |
| --- | --- |
| `name` | On the page, in the menu and in the tooltip. Up to 40 letters |
| `cells` | `function(get)`: what the bar shows. A text or a number, a list of cells, or `nil` for nothing now |
| `label` | The word before the value, when the player picks words over icons. Left out: the name. `false`: none |
| `icon` | One of the names below, a file, its number, `{ atlas = "..." }`, or `function(get)` that gives one of these |
| `events` | `{ "QUEST_TURNED_IN", { "UNIT_AURA", "player" } }`: names, or names with units |
| `event` | `function(event, ...)`: sees each event first. Give `false` when nothing has to be read again |
| `every` | Seconds between two reads, 1 or more. Only where the game has no event |
| `start` | `function()`: the item comes onto a bar that is shown |
| `stop` | `function()`: it leaves it. It also runs after an error |
| `available` | `function()`: give `false` while the item cannot be used. Then it is neither offered nor shown |
| `defaults` | Its settings and what they are at first: switches, numbers, texts, colors `{ r, g, b }` |
| `options` | A list of rows for the Info Bar page, below |
| `tooltip` | `function(tip, get)`, below. Left out: the name and "From Angler." |
| `click` | `function(button, frame)`: `"LeftButton"` or `"RightButton"`. `frame` is only for opening a menu at it, with `MenuUtil.CreateContextMenu` |

- `get(setting)` gives one of the item's settings, as `bar.Get` does.
- Events are heard, and `every` counts, only while the item stands on a bar that is shown. `cells` can run without `start`, for the example on the page.
- The name of a setting begins with a letter and has letters, digits and `_`. `show`, `iconStyle` and `iconColor` are taken: every item has them, and they are the player's.
- The combat log is closed to AddOns, so its events are refused.
- A field Lustre does not know is named in the error catcher, and the item still works.

### A cell

A list of at most 6: `{ { text = 3, color = "GOOD" }, { bar = { value = 3, max = 10 } } }`.

| Field | What it is |
| --- | --- |
| `text` | A text or a number, up to 60 letters. Codes for colors, pictures and links are taken out |
| `color` | A color for the text |
| `dim` | `true`: nothing worth a look now, so it is gray |
| `icon` | As the item's. Left out, the first cell has the item's. `false`: none |
| `label` | As the item's. Left out, the first cell has the item's. `false`: none |
| `bar` | A progress bar: `{ value = 3, max = 10, color = "GOOD" }`. `color` can be left out |

A cell with a wrong value is left out, and the others stay.

### A color

`{ r, g, b }` with numbers from 0 to 1, or a word. The words follow the player's DaylightUI, so they are the better choice.

| Word | For |
| --- | --- |
| `"TEXT"` | Plain text |
| `"VALUE"` | A number. What a cell has without a color |
| `"LABEL"` | A word beside a number |
| `"TITLE"` | A heading |
| `"GOOD"` | All is well |
| `"WARN"` | Worth a look |
| `"BAD"` | A warning. On the bar it is white on a red badge |
| `"OFF"` | Gray |

### Names of icons

Each has a full-color and a one-color look, and the player picks one.

`activity`, `agility`, `alchemy`, `anvil`, `armor`, `axe`, `bag`, `blacksmithing`, `boot`, `bow`, `chip`, `clock`, `coin`, `cooking`, `copper`, `crossbow`, `dagger`, `defense`, `die`, `enchanting`, `engineering`, `envelope`, `firefly`, `firstaid`, `fishing`, `fist`, `friends`, `gauge`, `gold`, `guild`, `gun`, `hammer`, `heart`, `hearthstone`, `herbalism`, `intellect`, `leatherworking`, `mace`, `mining`, `moon`, `pin`, `polearm`, `signal`, `silver`, `skinning`, `spec`, `spirit`, `staff`, `stamina`, `strength`, `sun`, `sword`, `sword2h`, `tailoring`, `thrown`, `wand`, `xp`.

## Rows of options

`options` is a list of at most 20 rows. They stand on the Info Bar page while your item is picked there.

```lua
defaults = { goal = 10, unit = "quests" },
options = {
    { type = "slider", key = "goal", label = "Your goal", min = 5, max = 50, step = 5 },
    {
        type = "choice",
        key = "unit",
        label = "What it shows",
        choices = { { id = "quests", label = "Quests" }, { id = "experience", label = "Experience" } },
    },
},
```

| Type | Its default | Its fields |
| --- | --- | --- |
| `switch` | `true` or `false` | `type`, `key`, `label`, `desc`, `hidden`, `disabled` |
| `slider` | A number | `type`, `key`, `label`, `desc`, `hidden`, `disabled`, `min`, `max`, `step` |
| `color` | `{ r, g, b }` | `type`, `key`, `label`, `desc`, `hidden`, `disabled` |
| `choice` | The `id` of one choice | `type`, `key`, `label`, `desc`, `hidden`, `disabled`, `choices` |
| `text` | It has none | `type`, `label`, `hidden` |

- `key` is one of your `defaults`. Each has one row at most.
- `label` has up to 48 letters, or 200 for a `text` row. `desc` is a sentence below it.
- `step` is 1 when you leave it out.
- `choices` is a list of at most 40, each `{ id = "quests", label = "Quests" }`. Keep the `id` once shipped.
- `hidden` and `disabled` are `function(get)`.

## The tooltip

`tooltip(tip, get)` writes on `tip`. Write its calls with a colon: `tip:Title(...)`.

| Call | What it writes |
| --- | --- |
| `tip:Title(name, value)` | The first line. Left out, it is the item's name |
| `tip:Head(text)` | A heading. It is left out when nothing follows it |
| `tip:Row(row)` | A line with a left and a right side, below |
| `tip:Bar(value, max, text, color)` | A progress bar |
| `tip:Text(text, color)` | A sentence. It wraps |
| `tip:List(rows, max)` | Many rows: 12, or `max`, and then "and 5 more" |
| `tip:More(count)` | "and 5 more" |
| `tip:Rule()` | A thin line across, before what follows |
| `tip:Click(words)` | "Click: open the list". These stand at the bottom, at most 4 |

A row is `{ icon, left, right, color, rightColor, dim }`:

| Field | What it is |
| --- | --- |
| `icon` | A small picture at the left |
| `left` | The text at the left |
| `right` | The text or number at the right |
| `color` | The color of the left side |
| `rightColor` | The color of the right side |
| `dim` | `true`: the whole row is gray |

- A tooltip has at most 40 lines. Then it says "and more".
- Lustre writes "From Angler." itself.
- `tip` works only while your function runs. Do not keep it.

## Secret values and fights

- The game hides some values from AddOns in a fight. They are called secret values, and `issecretvalue(value)` tells.
- You may hand one on, unread, as the `text` of a cell, the `value` and `max` of a bar, and in the tooltip as `left`, `right`, a text, a `value` or a `max`.
- Everywhere else a secret counts as a wrong value.
- On the bar a secret text has a fixed width, because nobody may measure it.
- The values of an event come to `event` as the game gives them. Secret ones among them are yours to handle.
- The bar works in a fight as always.
- `click` cannot cast a spell, use an item or pick a target. There are no secure buttons here.

## Errors

| Where | What happens |
| --- | --- |
| `cells`, `start`, `event`, `icon` | The item stops until a reload. One line in chat names your AddOn |
| `tooltip` | The tooltip is the plain one until a reload |
| `click`, `stop` | Only that call fails |
| `available` | The item is not shown |
| `hidden`, `disabled` | The row is hidden, or grayed out |

Your error goes to the player's error catcher as it was raised, once, with your file and line. Other items go on.

## Versions

- **You ask for a major and a minor.** Ask for the lowest minor that has what you use. This is 1.0.
- **The minor goes up** when something is added. What worked goes on working.
- **The major goes up** when something promised changes or goes. The old major then works beside the new one until its end date.
- **An end date** is announced in the changelog, in this file, in `types/lustre-api.lua` and in `LustreAPI.Check`. How long it is at least is not decided yet (top of this file).
- **Nothing stops by itself on a date.** Only an update of Lustre takes a major away.

| Major | Newest minor | Support |
| --- | --- | --- |
| 1 | 0 | Proposal until the first release |

Promised are the names in this file, and how places and settings are saved. Not promised are sizes, looks, the order in menus, how often an item is read, and everything this file does not name.

## When it does not show

Type this in chat, with your folder's name:

```text
/run LustreAPI.Check("Angler")
```

It says which version you asked for, where each item is, and what was refused and why. The same complaints are in the error catcher, such as Lightning Bug (`/lbug`).

| What you see | What it is |
| --- | --- |
| Nothing under Add an item | The function never ran, `bar` was `nil`, or `Add` gave `false` |
| The item is there, and the bar shows nothing | `cells` gave `nil`, or every cell was refused |
| It never changes | The event is missing in `events`, or call `bar.Update` |
| It is gone | The player took it off, an error stopped it, or `available` gave `false` |

`examples/LustreInfoBarExample` in the [repository](https://github.com/V2-VanishsVault/v2-wow-addons) is a whole AddOn with an option of each type. `types/lustre-api.lua` there is for editors with the Lua language server.
