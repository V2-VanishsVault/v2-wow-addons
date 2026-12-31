# Info Bar: the owner's brief and the tooltips

A part of Lustre with one switch ([ADR-0112](../decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md)). The brief is the owner's, of 2026-12-29, in our words. "Ours" marks an addition of our own, open to the owner's veto. Nothing here is built yet.

## Bars

- Up to four. Each is horizontal or vertical, and stands at the top, bottom, left or right, or free (owner, 2026-12-30, [ADR-0149](../decisions/ADR-0149-place-direction-and-name-of-a-bar-and-who-gives-prices.md)). At the left and right a bar is vertical until the player turns it. A free one is moved in DaylightUI's unlock mode, and a bar dragged off its edge becomes free.
- Each has a name: "Bar 1" until the player types another.
- Width: as wide as its contents, a fixed width, or the whole screen.
- Five sections: Left, Left Center, Center, Right Center, Right. On a vertical bar: Top, Upper Center, Center, Lower Center, Bottom (ours). Each section can be turned off, for each bar.
- A new bar takes DaylightUI's styling. Looks to pick from: rock, metal, wood, glass, and one for each class.
- **Text on the bar:** plain, shadow, outline, or both, picked for each bar (`textEffect`: `none`, `shadow`, `outline`, `both`), so that it can be read on any look (owner, 2026-12-29). `both` at the start on every look but DaylightUI's, which follows DaylightUI.
- **The looks are realistic scenes that fit the class** (owner, 2026-12-29, after the first drawings), not drawn patterns. The owner's examples: warlock, green and purple smoke over scaly skin; mage, moon script; druid, wood with moss; hunter, stone with furry animal hides on it. **No separators:** no plank ends, plate edges, rivet rows or other marks that return at an even distance. Without seams is not enough: a repeat must not catch the eye across a whole screen.
- **As few repeats as possible, best none** (owner, 2026-12-29). Each look is a loop of 4096 x 64 pixels in two files. It returns only after 2048 units, and each bar begins elsewhere in it ([ADR-0141](../decisions/ADR-0141-realistic-looks-for-the-info-bar.md)).
- **The pictures are in the AddOn** (2026-12-29), as BLP files. Sources, texts and the script: `tools/info-bar-art/`. Not yet seen in the game.

## Items

- **Adding one** asks for the bar and the section, each only when there is more than one to choose from.
- **Order on the page:** the bars in use, their sections, their items in order, with handles to drag.
- **Order on the bar:** right-click and drag always moves an item to any place on any bar. Left-click and drag does too, unless positions are locked.
- **Each item** shows a label ("Durability:") or an icon. Icons are one color (white by default) or full color. Full color icons are the game's own, shown from the game's files and never copied into Lustre. **Game art comes first and is the default** (owner, 2026-12-29): we paint a color icon only where the game has none, and then in the manner of the game's icons. The one-color icon of strength is a dumbbell (owner). The first build looked for named atlases only; the game's square icons for items and spells (`C_Item.GetItemIconByID`, `C_Spell.GetSpellTexture`, `Interface\\Icons`) are to be searched too, before a painted icon stays: weapon skills, stats, armor, boots, repair.

| Item | On the bar |
| --- | --- |
| Currency | Gold, silver and copper: text (2g 1s 45c), or a coin before each number |
| Durability | Percent |
| Professions | Only those the player has and wants to see; progress bar |
| Skills | Staves, Daggers, Swords and so on; progress bar |
| Performance | FPS, ping, memory: each on or off, each with an icon |
| Friends, Guild | Online |
| Party loot | The loot rule |
| Location | Zone and subzone, levels, PvP status |
| Bags | Free and total |
| Speed | Percent |
| Hearthstone | The inn, and when it is ready |
| Mail | New mail |
| Lightning Bug | The number of errors; offered when Lightning Bug is on |
| Clock | 12 or 24 hours, local or realm; sun or moon. The line through the day became [Day and Night](day-arc.md), a part of its own |
| Spec and character | The class icon and the talent tree with the most points ([ADR-0157](../decisions/ADR-0157-the-spec-item-and-one-bar-at-a-time.md)). Stats and XP was an item of its own until 2026-12-30 ([ADR-0166](../decisions/ADR-0166-spec-and-character-in-one-item.md)) |
| Party XP | An XP icon and "Party XP" ([ADR-0158](../decisions/ADR-0158-what-players-share-party-xp-and-activity.md)) |
| Activity | A bell and how many entries are new (ADR-0158) |

## Tooltips

The owner's rule: do not repeat the bar, tell what helps next. The models are the tooltips of Azeroth ForeverBar (All Rights Reserved: we learned from its public pictures what they tell; wording, layout and code are ours).

All share one form: name and main value at the top, then sections with a heading, rows with an icon at the left and the value at the right, progress bars where they help, and what the clicks do at the bottom. A long list ends with how many more there are. Each section can be turned off (ours).

| Item | The tooltip tells |
| --- | --- |
| Bags | Free of total and a fill bar; each bag with its icon and free slots, full ones in a warning color; gray items: slots and what a vendor pays; what takes the most slots: item, count, slots; special bags apart |
| Professions | Skill, cap and progress; **recipes that can still give a point**, by color (orange, yellow, green), with the points and how many can be made from the bags; for gathering: what still gives a point at this skill, where it turns green and gray; when to see a trainer |
| Skills | Each weapon skill with its bar against the cap of the level; what the equipped weapon uses, first; Defense |
| Currency | Every currency there can be, each with its icon, name and amount, also those the player has none of, and the marks and tokens that are items (the owner's wish, 2026-12-29); then gold: this session, today, this week: earned, spent, net; by source; the other characters and the total |
| Durability | Each worn piece with icon, quality color and percent, worst first; the repair cost where the game tells it |
| Friends, Guild | Who is online: level, class color, zone; the guild's message; click to whisper or invite |
| Location | Zone, subzone, coordinates, levels, PvP status in its color. No dungeons nearby: the game does not list them |
| Performance | FPS now, lowest and average; both pings; the AddOns that use the most memory |
| Hearthstone | The inn, the time left |
| Mail | Who the newest is from |
| Party loot | Rule, threshold, master looter |
| Speed | Now, running, mounted, swimming. The game does not tell the walking speed |
| Lightning Bug | What Lightning Bug tells displays: errors, unread, whether it is blocked; click opens its window, right-click its menu |
| Clock | Local and realm time, daily and weekly reset |
| Spec and character | The points in each tree, what is left to spend, the second set. A line, then Character Stats: the level and ten stats with what gear and effects add. Experience: current, needed, rested, finished quests, and earned, per hour and time left this session. Two buttons: Talents and Character. While Shift is held: what each stat does, which worn pieces give it, and its change this session |
| Party XP | A row for each member: name, level, percent done or left, a bar, and where the number comes from |
| Activity | The last entries with their age; a click opens the window with the history |

### What the game can tell (looked up, build 1.60.1.71427)

- A recipe's difficulty, points and whether it is learned: `C_TradeSkillUI.GetRecipeInfo` (`relativeDifficulty`, `numSkillUps`, `canSkillUp`). It may answer only after the profession window was opened once: test in game. If so, we keep the list we saw, and say so until there is one.
- **What can be gathered, and at which skill, the game does not tell.** Glowey's Recipes does, and gives more on recipes too. Without it the tooltip is shorter and names it ([ADR-0138](../decisions/ADR-0138-gloweys-recipes-gives-the-profession-details.md)).
- Weapon skills and professions: `C_SkillInfo`, which Blizzard's own skills window uses (`Camelot/SkillsFrame.lua`).
- What a vendor pays: `sellPrice` of `C_Item.GetItemInfo`.
- The game gives the total of gold and tells that it changed, not why. The source is worked out from what the player is doing; the rest is "Other". It counts from the day Lustre runs.

### Not in the first version

Quest log and arrow, selling and repairing, farming goals, and warnings with sound: that bar has them, the owner did not ask for them. Farming goals and a warning for low durability or full bags would fit later.

## How it is built

Files in `addons/Lustre/InfoBar/`, loaded in this order. Every file starts with `if not ns.me then return end`. All state hangs on `ns.InfoBar` (`IB`).

| File | Holds |
| --- | --- |
| `Settings.lua` | Bars, sections, places of items: read, change, repair, first layout. No frames |
| `Layout.lua` | Arithmetic only: where sections and items go, overflow, which place a pointer is over |
| `Icons.lua` | Icon name to our one-color texture, our color texture or the game's |
| `Looks.lua` | The background and border of a bar |
| `Tip.lua` | The tooltip builder. A tooltip with buttons stays open while the pointer is on it |
| `Items.lua` | The list of items; events, timers and redraws, only for items on a bar that is shown |
| `Bars.lua` | The frames, movers, fades, room at the bottom, DaylightUI's bar held off |
| `Drag.lua` | Dragging on the bars |
| `Helpers.lua` | Written already. The ordered lists of helper AddOns (ADR-0140): `IB.AddHelper`, `IB.Helper`, `IB.Ask`, `IB.Helpers`. Its `.toc` line stands before all other files of the Info Bar; whoever finds it missing adds it |
| `Recipes.lua` | The only file that names Glowey's Recipes |
| `Ledger.lua` | Gold by source and day, in the saved variable `LustreLedgerDB` |
| `Items/*.lua` | One file for each item or pair of items. `Stats.lua` is no item: it supplies the character part of Spec's tooltip |
| `Share.lua` | The one channel for messages between players with Lustre. Nothing else sends |
| `PolestarXP.lua` | Listens to the XP Polestar shares. The only file that knows its message |
| `Activity/*.lua` | The history (`Record`), what the game tells (`Sources`), what players share (`Sharing`), the window and the card |
| `Page.lua` | The page in the options, with the list to drag |

### Helper AddOns (owner, 2026-12-29)

What the game does not tell may come from other AddOns, those that work with DaylightUI first, and the player is told ([ADR-0140](../decisions/ADR-0140-helper-addons-fill-what-the-game-does-not-tell.md)). Who builds what:

- **Professions item:** `Recipes.lua` adds Glowey's Recipes to `professions`.
- **Bags and Currency items:** the author of these adds `Prices.lua` (kind `prices`) and `Characters.lua` (kind `characters`), with specs and their `.toc` lines after `Helpers.lua`.
  - `prices`, in this order: `DaylightUI.AuctionPrices.Item(id)` (its `API.md`, "Auction House prices"; the table is absent while its module is off), `DaylightRecipes.API.Price(id)`, `Auctionator.API.v1.GetAuctionPriceByItemID("Lustre", id)`. `ask(itemID)` returns copper. The Bags tooltip shows the Auction House value of what is not soulbound, less the 5 percent cut, with the source's name.
  - `characters`: `Syndicator.API.GetAllCharacters()` and `GetByCharacterFullName(name)`. Our own ledger wins for a character both know. Copy what is needed, never keep or change its tables.
- **The page:** a card "AddOns that add more" from `IB.Helpers()`: what each kind adds, each helper, on or not, which one is used and why. Where a kind has more than one, a menu picks who is asked: "Prices from" ([ADR-0149](../decisions/ADR-0149-place-direction-and-name-of-a-bar-and-who-gives-prices.md)). A switch turns the hint line in the tooltips off (`infoBar.hints`, default true).
- **Tooltips:** `tip:Source(name)` for "Prices from ..." and `tip:Hint(name, adds)` for "... shows more here". Where the builder has no such calls, use `tip:Text`.

### An item

```lua
IB.Register({
    id = "durability", name = "Durability", label = "Durability",
    icon = "anvil",                      -- a name in Icons.lua
    events = { "UPDATE_INVENTORY_DURABILITY" },
    every = nil,                         -- seconds; only where the game has no event
    defaults = { worst = true },         -- its own settings, beside show, iconStyle
    options = function(get, set) end,    -- rows for the page
    available = function() end,          -- nil or true: can be added
    cells = function(get) end,           -- what the bar shows, see below
    tip = function(tip, get) end,
    click = function(button, frame) end, -- "LeftButton", "RightButton"
    secure = function() end,             -- attributes of a secure button, for the hearthstone
})
```

`cells` returns a list. Each cell is `{ icon, label, text, secret, color, bar = { value, max, color }, custom }`. `text` is a plain string. `secret` is a value that may be secret: it goes to the FontString unread, at a fixed width. `custom(parent, height)` draws a cell itself (the clock's line).

### The tooltip

`tip:Title(name, value)`, `tip:Head(text)`, `tip:Row({ icon, left, right, color, rightColor, dim })`, `tip:Bar(value, max, text, color)`, `tip:Text(text)`, `tip:More(n)`, `tip:Click(words)`, `tip:Rule()` for a line across, `tip:Buttons({ one, two })` for real buttons at the bottom. Rows of a list go through `tip:List(rows, max)`, which adds the "and 12 more" line.

### Settings

`infoBar.on`, `infoBar.seeded`, `infoBar.locked`, `infoBar.bars.b1` to `b4` (`on`, `name`, `place`, `way`, `width`, `freeWidth`, `length`, `height`, `look`, `textEffect`, `fade`, `sections.s1` to `s5`; our own notes: `freeX`, `freeY`, `settled`, `newSpot`), `infoBar.places.b1.s1` (a whole list of item ids, saved in one piece, default empty), `infoBar.items.<id>`, `infoBar.helpers.<kind>` ("auto" or a helper's id). `edge` is of before 2026-12-30: `IB.Migrate` moves it to `place`.

## Later: items from other authors

The owner's idea of 2026-12-29. **Not part of the first version; builders of the first version leave it out.** It gets an ADR of its own before work starts.

- **What an author can give:** the data, how it looks on the bar, and what the tooltip shows, within the choices we offer: text, icon, label, progress bar, several cells, colors by meaning (good, warning, bad), tooltip title, headings, rows, bars and lists, its own options, and what a click does. No frames of their own on our bar.
- **How:** a public, versioned function in Lustre, not a library to put into their AddOn. The author calls it when Lustre is there. Our own items use the same shape ("An item", above), so the public form is a checked copy of what we use ourselves.
- **The player decides:** a new item is offered under "Add an item", marked with its author's AddOn. It never puts itself on a bar. Icon or label, icon color, place and tooltip sections stay the player's.
- **Protection:** an error stops that item only, and is reported with the author's AddOn named, not Lustre. Updates are joined and limited in number. Tooltip length is limited. Secret values go through the same rules as ours. No secure buttons at first.
- **Promise to authors:** a major and a minor version; a call that goes away is announced with an end date first. A page of documentation with an example that works when pasted.
- **When:** after the first version was played with. The shape of an item will still change until then, and a public one cannot change freely.
- **To settle:** the name of the public table; DaylightUI's own data texts (`me.AddDataText`) already reach DaylightUI's bar, so say in the documentation when to use which.
