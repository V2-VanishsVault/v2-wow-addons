# The AddOn of small helpers

Design, 2026-12-31. Nothing is built yet. It is in the first release ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)).

The rule comes from the owner ([ADR-0145](../decisions/ADR-0145-the-helpers-addon-repeats-nothing.md)): helpers that DaylightUI and its plugins do not have, and nothing they do have. The search behind it is [research 38](../research/38-quality-of-life-gaps.md). This plan checks each helper again.

The name is **Sundry**: the owner chose it on 2026-12-31 ([ADR-0183](../decisions/ADR-0183-the-helpers-addon-is-sundry.md)).

How sure we are of something is marked like this:

- **Source:** we read it in the game's API documents, in Blizzard's UI code, or in an installed AddOn.
- **Game:** only the game can show it. There is a probe for it below. A probe is a short test we run in the game before we build.

## What the player sees

A new plugin in DaylightUI's options, with an Overview page and four pages of settings. It holds eight helpers. **Each one is off at the start.** Each has one card with one switch. A helper that is off does nothing: no events, no frames, no timers.

| Helper | What it does |
| --- | --- |
| Macros that keep up | A macro for food, drink, healing potion, mana potion and bandage. Each always uses the best one in your bags |
| Riding set | Puts on a set of gear when you mount, and your own gear when you dismount |
| Unwanted buffs | Takes off buffs you never want, such as costumes. You choose which |
| Muted sounds | Turns off single annoying sounds, such as failed spells |
| Battleground timer | Shows how many seconds are left to enter a battleground, and warns you near the end |
| Invite by whisper | Invites a friend who whispers you a word, such as "inv" |
| Trade log | Keeps a list of your trades: who, what and how much gold |
| Picture at each level | Takes a screenshot when you gain a level |

Two of them hang on a probe: unwanted buffs and muted sounds. If the game refuses, that helper is left out, not built halfway.

## Thanks for a buff (owner, 2026-12-31, built, not tested in the game)

As built: [ADR-0206](../decisions/ADR-0206-thanks-for-a-buff-finds-out-what-the-game-allows.md). The questions under "Probe first" are still open. The card finds the answers out by itself. Its size and the window for the messages: [ADR-0207](../decisions/ADR-0207-a-smaller-thank-you-card-and-a-window-for-its-messages.md).

The owner removed the AddOn Manners and misses its thank-you. The wish: the same, but more fancy. It goes into Sundry, as a small helper that is off at the start.

- **What the player sees:** a small card slides in: the portrait of who buffed you, the name in the class color, the icon and name of the buff, and a short sparkle. A click thanks them. It goes by itself after a few seconds.
- **Three ways to answer,** each with a switch of its own, in any mix (owner, 2026-12-31):

| Way | When it goes out | What the player sets |
| --- | --- | --- |
| Emote | On a click on the card | Which emote |
| Whisper | By itself | A list of messages; one is picked at random |
| Buff back | On a press of its own button on the card | On or off |

- **The list of messages** starts with 30 of ours. In a window of its own the player can change, add and remove them, and put ours back. Only the whisper uses them. `{name}` and `{buff}` in a message become the name and the buff. The same message never comes twice in a row. An empty list sends nothing, and the page says so.
- **The card** tells what has gone out, for example "Whispered: Thank you!". With the emote off, a click does nothing and the card shows no hint to click.
- **More settings:** only strangers, or group members too; where the card stands; its size, 50% to 125%, at first 65%.
- **Never a nuisance:** each person is thanked once in ten minutes, and at most three messages go out in a minute, whatever happens. Buffs on the whole group make one card. Nothing in a raid or a battleground.
- **In a fight** the game hides who cast a buff, and may refuse the emote. The card then does not come.
- **Probe first:**
  - Does the game name the caster of a buff when it is a stranger who is not your target and not in your group? If not, the helper works for group members, your target and players with a nameplate.
  - May an AddOn whisper without a click?
  - Does a secure button cast our buff on that person, for a stranger with a nameplate too, and is the player's own target the same afterwards? Does the game pick a lower rank by itself for somebody of a low level?
  - Does `C_ChatInfo.PerformEmote` with a name work from a click?
- **From Manners** ([research 45](../research/45-how-manners-thanks.md)), ideas only: strangers are named only while friendly nameplates are on, so the page says so and shows whether they are. Two possible givers name nobody: no card then. The messages wait one to three seconds.
- Another AddOn has this already, so it is an exception from ADR-0145 that the owner asked for. If Manners runs, ours stands aside.
- **Buff back** (owner, 2026-12-31; `/say` is left out). A button on the card with the icon of your buff. It shows only when your class has a buff for others, you know it, and we can see that the person lacks it. The game casts, in the player's press, through its secure button. Such a button cannot be shown, moved or hidden in a fight, so the card goes away as a fight begins. Mage Table offers the same to mages for everybody nearby; ours is only for who buffed you.

**Scrolls and elixirs are not built.** DaylightUI has the reminder: "Scrolls and elixirs" among its missing buffs, chosen by stat for each class. No stat is ticked at the start, so nothing shows until the player picks one.

## The name

None of these is the name of an installed AddOn (folder list and `.toc` titles, 2026-12-31). A web search found no AddOn with exactly these names. That search is not complete, so the store sites need a look before we reserve one.

| Name | Folder, scope | For it | Against it |
| --- | --- | --- | --- |
| **Sundry** (recommended) | `Sundry`, `sundry` | It means "of various kinds", which is what this is. One short word, like Lustre. It stays true when we add more | Some players will not know the word. The line under the name explains it |
| Pocketknife | `Pocketknife`, `pocket` | Everyone knows it: one small thing, many tools. Easy to draw as an icon | There are already several "Pocket" AddOns, also for Forever |
| Odds and Ends | `OddsAndEnds`, `odds` | Friendly and plain | Long in the sidebar. Sounds like leftovers |
| Small Favors | `SmallFavors`, `favors` | Says what it does: small things done for you | Players may think of the game's Merchant's Favor |
| Haversack | `Haversack`, `haversack` | A traveler's bag of useful things. Fits the game's world | Sounds like a bag AddOn |

Left out: Tinderbox, because AddOns named TinkerBox exist, one of them for Forever.

If the owner picks another name, only the folder, the scope, the module key and the words change. Nothing in the design does.

## The overlap check

Searched again in all installed AddOns, except the ones we never open. A text search is not a proof. A helper can hide behind words we did not search for.

| Helper | What is there | Overlap |
| --- | --- | --- |
| Macros | DaylightFishing writes its own fishing macro. Polestar writes a target macro and buys food at merchants. MagesTable conjures and trades | None writes best food or potion macros |
| Riding set | `DaylightUI/Character/Sets.lua:265` puts a set on by click. Polestar only reminds you of the riding trainer | No set that follows the mount |
| Unwanted buffs | `DaylightUI_Buffs/Bar.lua:795` and `:1294` take a buff off by right-click | Nothing does it by itself |
| Muted sounds | `DaylightUI/Sound.lua` mutes the window sounds it replaces. `DaylightUI_Chat/Whisper.lua:74`, Lueur, Spoken Quests and BigWigs mute a few of their own | No chooser. Our list leaves those files out |
| Battleground timer | `DaylightUI_QoL/Afk.lua:549` reads the queue state only to leave the away screen. `DaylightUI_Skins/Packs/Retail.lua:648` dresses the window. BigWigs has a timer for the dungeon finder only | No battleground timer |
| Invite by whisper | `Lfg/Whispers.lua:147` has a button you click. **BigWigs has the same feature** in `Tools/AutoInvite.lua` | DaylightUI and its plugins: none. BigWigs: yes, see below |
| Trade log | Nothing found | None |
| Picture at each level | DaylightUI plays a level-up animation (`DaylightUI_QoL/LevelUp.lua:261`). Its only screenshots are in a developer test | None |

BigWigs is not part of the DaylightUI family, so invite by whisper stays. When BigWigs is loaded, our card says: "BigWigs can do this too. Use one of them." Two invites at once do no harm.

## Settings

The keys live in the module `Sundry`. "Per character" values live in `SundryCharDB`, because set numbers, macros and trades differ for each character. Those rows use `get` and `set` in place of `key`.

Each card uses DaylightUI's `switch = "<key>"`, which puts the switch on the card's title and folds the card when it is off (`API.md` 873 to 1012).

### Page "Bags and gear"

**Card "Macros that keep up"**, switch `macros`, off. Line: "Macros that always use the best food, drink, potion or bandage you carry. Drag them to your action bar."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| per character | five buttons | none made | "Make the food macro", and so on. When it exists: "Pick up the food macro" |
| `macrosConjured` | switch | on | "Use conjured food and water first" |
| | text | | What each macro uses now: "Food: Roasted Quail (12)". "Nothing in your bags" when empty |
| | text | | "In a fight a macro cannot change. It changes right after." |

**Card "Riding set"**, switch `riding`, off. Line: "Puts on one of your equipment sets when you mount, and your own gear again when you dismount."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| per character `ridingSet` | dropdown | none | "Set to ride in". With no sets: "Make a set in the character window first" |
| `ridingNotInside` | switch | on | "Not in dungeons and battlegrounds" |
| | text | | "If you are attacked while you ride, you fight in your riding gear. Gear cannot change in a fight." |

With `DaylightArmory` loaded and its own `autoSave` on, one more line: "Daylight Armory saves the gear you wear when you change your talents. Dismount first."

### Page "Peace and quiet"

**Card "Unwanted buffs"**, switch `buffs`, off. Line: "Takes off buffs you do not want, as soon as you are out of a fight."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| | button | | "Add a buff you have now": a menu of your buffs |
| `buffList` | list | empty | Icon and name, each with a remove button. Empty: "No buffs yet" |
| | text | | "It cannot take off a buff during a fight." |

**Card "Muted sounds"**, switch `sounds`, off. Line: "Turns off single sounds of the game. Everything else stays as loud as it is."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| `soundFizzle` | switch | on | "Failed spells" |
| `soundStrider` | switch | on | "Mechanostriders" |
| one key for each more group | switch | off | The names of the groups. See "The sound list" |

### Page "Other players"

**Card "Invite by whisper"**, switch `invite`, off. Line: "Invites someone to your group when they whisper you one of these words."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| `inviteWords` | text box | `inv invite` | "Words, with a space between them" |
| `inviteWho` | dropdown | `known` | "Friends and guild" or "Everyone" |
| | text | | "The whisper must be just the word. It does not work in dungeons and battlegrounds, where the game hides whispers." |

**Card "Trade log"**, switch `trades`, off. Line: "Keeps your last 200 trades on this character. The list stays on your computer."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| `tradesChat` | switch | off | "Also write each trade in the chat" |
| per character | list | empty | Newest first, with a scroll bar |
| | button | | "Clear the list". First click: "Click again to clear" |

A row reads: "31 Dec 20:14, Name. Gave: 2 items, 1g 50s. Got: 1 item." Pointing at it shows the items.

### Page "Moments"

**Card "Battleground timer"**, switch `queue`, off. Line: "Shows how long you have left to enter when a battleground is ready."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| `queueWarn` | slider, 0 to 30 s | 15 | "Warn me when this many seconds are left". 0 is "Never" |
| `queueSound` | switch | on | "With a sound, also when the game is in the background" |
| | button | | "Show it for a moment" |

**Card "Picture at each level"**, switch `levelPicture`, off. Line: "Takes a screenshot each time you gain a level. You find it in the game's Screenshots folder." It has no more rows.

## How it works

### The frame around the helpers

It is a DaylightUI plugin like Guide Tandem. `Core/Plugin.lua` follows `addons/GuideTandem/Core/Plugin.lua`: it checks the API version (1.33 or later), calls `DUI:RegisterPlugin`, and holds `ns.Try`, `ns.Report`, `ns.Guard`, `ns.AfterFight`. An error goes to the error handler, never away ([ADR-0117](../decisions/ADR-0117-errors-always-reach-the-error-handler.md)).

Each helper is one file that registers a small table:

```lua
ns.Helper("riding", { Start = function() end, Stop = function() end, Changed = function(key) end })
```

- `OnEnable` starts each helper whose switch is on. `OnSettingChanged` starts and stops them.
- `Start` makes the frame and listens to events. `Stop` lets go of all of them.
- `ns.Guard` wraps each one. If one helper fails, it stops and the other seven go on.
- DaylightUI calls `OnSettingChanged` only after a fight (`DaylightUI/Core.lua:1158`). So a switch flipped in a fight counts when the fight ends. That suits every helper here.
- Secret values: a secret value is one the game lets an AddOn hold but not read, for example in an encounter. Each helper asks `issecretvalue` before it compares a name, a text or a link. A secret means "do nothing".

### Macros that keep up

**Source:** Blizzard's macro window calls `CreateMacro(name, icon, body, perCharacter)` and `EditMacro(index, name, icon, body)` (`Blizzard_MacroUI.lua:364`). DaylightFishing does too. They are not in the API documents. `Constants.MacroConsts` gives 30 places for a character. Item data comes from `C_Container.GetContainerItemInfo`, `C_Item.GetItemInfo`, `C_Item.GetItemInfoInstant`, `C_Item.GetItemSpell` and `C_Spell.GetSpellName`.

1. The button on the page makes the macro, for this character only. We never make one by ourselves. Names: `Sundry Food`, `Sundry Drink`, `Sundry Heal`, `Sundry Mana`, `Sundry Bandage`.
2. The body is two lines: `#showtooltip item:ID` and `/use item:ID`. The bandage uses `/use [@player] item:ID`. The icon is the question mark (134400), so the game shows the item's own icon.
3. A potion macro holds up to three `/use` lines, best first. A macro cannot change in a fight. With more lines the next potion is used when the best ones run out. **Game:** whether a used-up line lets the next one run.
4. What an item is:
   - Food and drink: class Consumable, subclass 5 (`Fooddrink`), and the name of its spell is the same as that of spell 433 (food) or 430 (drink). Polestar tells them apart this way. It works in every language.
   - Potions: subclass 1. Bandages: subclass 7. Healing and mana potions are told apart by their spell's name. **Game:** the sample spells (439 and 437, from memory).
5. The best is the one with the highest required level that you can use. Then the highest item level, then the smaller stack. Conjured goes first when that switch is on. We read "conjured" from the item's tooltip (`C_TooltipInfo.GetItemByID` against `ITEM_CONJURED`).
6. Food that gives a buff has another spell name as far as we know. Then it is never eaten by mistake. **Game.**
7. When: `BAG_UPDATE_DELAYED`, `PLAYER_LEVEL_UP`, the end of a fight, and at login. Many changes at once count as one. We write only if the body differs.
8. When not: in a fight, and while `MacroFrame` is open. Closing that window saves its old text over ours.
9. We change a macro only if its name is ours and its body starts with our two-line form. If the player rewrote it, we leave it alone, and the page says "You changed this macro, so it stays as it is".
10. Nothing left in the bags: the macro stays as it was. Switching the helper off leaves the macros too. They just stop changing.

### Riding set

**Source:** `C_EquipmentSet.UseEquipmentSet(id)`, `GetEquipmentSetIDs`, `GetEquipmentSetInfo`, `C_Item.EquipItemByName(item, slot)`, and the events `PLAYER_MOUNT_DISPLAY_CHANGED` and `EQUIPMENT_SWAP_FINISHED`. Blizzard's own `EquipmentManager_EquipSet` (`EquipmentManager.lua:259`) first asks for locked items and a running cast. We ask the same.

1. Mounted (`IsMounted()` and not `UnitOnTaxi("player")`): wait 0.3 seconds and look again, so a quick dismount does nothing.
2. Note the gear in slots 1 to 19 with `GetInventoryItemLink`. Save the note per character. So a `/reload` or a logout on the mount does not lose it.
3. Put the set on. When `EQUIPMENT_SWAP_FINISHED` comes, compare. Keep only the slots that changed.
4. Dismounted: put those pieces back, each into its slot. Then drop the note. A second "normal" set would be worse: it would bring back old gear after an upgrade.
5. If the player changed one of those slots while riding, that slot is left alone.
6. In a fight: wait for `PLAYER_REGEN_ENABLED`, then do what fits the state at that moment.
7. A piece is gone or the bags are full: one line in the chat, and the note is dropped.

We never call `C_EquipmentSet.GetItemLocations`. DaylightUI notes that it crashed the client (`Sets.lua`, near line 108).

### Unwanted buffs

**Source:** `C_UnitAuras.CancelAuraByInstanceID(unit, id)` is in the API documents. It carries `HasRestrictions` and `RequiresUnitAuraAccess`. So it does nothing, or raises an error, while the game's limits are on. Blizzard's older call, `CancelSpellByName`, runs only from a secure command (`SlashCommands.lua:402`). **Game:** whether an AddOn may call the new one out of a fight, without a click.

1. The filter `HELPFUL|CANCELABLE` lists the buffs you may take off.
2. The player picks a buff from the ones they have. We save the spell's number, name and icon.
3. Events: `UNIT_AURA` for the player, and the end of a fight. We look only outside a fight, and only once per frame.
4. A found buff is taken off once. If it is still there a second later, we do not try again until it is gone and comes back. That stops an endless loop with an aura that returns.
5. There is no list from us. A built-in list would take off things some players want.

### Muted sounds

**Source:** `MuteSoundFile(file)` and `UnmuteSoundFile(file)` are in no document and not in Blizzard's UI code, but DaylightUI calls them (`DaylightUI/Sound.lua`). Its notes say a mute lasts until the game is closed. So we mute again at login and unmute when a switch goes off.

- A sound file has one on and off for the whole game, shared by all AddOns. So our list never holds a file that another AddOn mutes. A test compares it with DaylightUI's numbers, written down in the test.
- We unmute only what we muted in this session.

**The sound list.** The numbers are facts, but they must be right. The builder takes them from a public file list, writes the link and the date in `tools/sundry-art/README.md`, and keeps groups small. First groups: failed spells, mechanostriders. More, if the files are easy to tell apart: gnome and goblin machines, mount footsteps, pet growls. A group we cannot hear working in the game is not shipped.

### Battleground timer

**Source:** `UPDATE_BATTLEFIELD_STATUS(index)` and `GetBattlefieldStatus(index)`, which answers "confirm" when you may enter. Blizzard's window (`PVPHelper.lua:319`) plays a sound and flashes the icon, but shows no time. `GetBattlefieldPortExpiration(index)` is only in Blizzard code that Forever does not load. **Game:** whether it exists.

1. On "confirm" a strip appears: the name of the battleground, the seconds, and a line that runs out. It uses `API.ProgressBar` and our own frame. We do not touch or anchor to Blizzard's window.
2. It has a handle in `/dui unlock` through `me.RegisterMover` (`DaylightUI/API.lua:2026`). It starts under the top middle of the screen.
3. Seconds left come from `GetBattlefieldPortExpiration` if it exists. If not, we count from the moment of "confirm", with the length the probe measures.
4. After a `/reload` in the second case we cannot know the time. The strip then says "Ready" with no number. A wrong number would be worse.
5. At the warning time: `C_Sound.PlaySound` with `SOUNDKIT.READY_CHECK` on the Master channel, and `FlashClientIcon()`.
6. It never enters or leaves by itself. It has no buttons.
7. In a fight the strip still works. It is our own plain frame and holds nothing protected.

### Invite by whisper

**Source:** `CHAT_MSG_WHISPER`, `C_PartyInfo.InviteUnit`, `C_PartyInfo.CanInvite`, `C_FriendList.IsFriend(guid)`, `C_BattleNet.GetGameAccountInfoByGUID(guid)`, `C_GuildInfo.MemberExistsByName(name)`. In dungeons, raids and PvP matches the text and the name are secret.

1. Skip a secret. Then trim the text, make it lower case, and compare it with the words. It must match as a whole.
2. Ask who it is: friend, Battle.net friend or guild. "Everyone" skips this.
3. Ask `CanInvite()`. If the group is full, do nothing. We never turn a party into a raid.
4. Invite. The same person at most once in ten seconds, and at most five people in ten seconds.
5. An empty word box means the helper does nothing, and the page says so.

Whispers through Battle.net are not read in the first version. They name an account and not a character.

### Trade log

**Source:** `TRADE_SHOW`, `TRADE_PLAYER_ITEM_CHANGED`, `TRADE_TARGET_ITEM_CHANGED`, `TRADE_MONEY_CHANGED`, `TRADE_ACCEPT_UPDATE`, `TRADE_CLOSED`, `UI_INFO_MESSAGE`. Blizzard's trade window reads `GetTradePlayerItemLink`, `GetTradeTargetItemLink`, `GetPlayerTradeMoney` and `GetTargetTradeMoney`. Those four are not in the API documents. **Game:** the order of the events, and `ERR_TRADE_COMPLETE`.

1. While the trade window is open, note both sides at each change.
2. Keep the note only when the message "trade complete" comes. A canceled trade leaves nothing.
3. Slots 1 to 6 are items. Slot 7 is the one that is only shown, for an enchantment. We write it as "Enchanted", not as given.
4. Keep the newest 200. The name is saved as the game shows it. If it is secret, we save "Someone".
5. The list is saved per character, on this computer. It is never sent and never part of a Lightning Bug report.

### Picture at each level

**Source:** `PLAYER_LEVEL_UP` and `Screenshot()`. DaylightUI calls `Screenshot` the same way in its own test (`WorldWatch.lua:302`).

Wait 1.5 seconds, so DaylightUI's level-up animation is in the picture. Two levels at once give one picture. A fight does not matter. `SCREENSHOT_FAILED` gives one line in the chat.

## What cannot be done, and why

| Wish | Why not |
| --- | --- |
| Change a macro in a fight | The game forbids it. Hence the extra `/use` lines |
| Change armor in a fight, for example when something knocks you off the mount | The game forbids it. We wait for the end of the fight |
| Take off a buff in a fight | The call is closed while the game's limits are on |
| Invite by whisper inside dungeons and battlegrounds | The game hides the whisper there |
| Enter the battleground for you | It would play for you. We leave it out on purpose |
| Leave a form by yourself when it blocks you | The calls for it run only from secure commands |

Left out of the first set, with a reason:

- **Stand up, or dismount, when an action needs it.** The game may already do this with its own settings. A probe asks. If there is a real gap, it is a ninth helper later.
- **A focus macro.** DaylightUI and Polestar already cover targets and focus.
- **Weather and glow.** No document names those settings on Forever.
- **Accept shared quests.** Guide AddOns do it, and DaylightUI's Enter key answers the question.
- **Block friend requests.** The call for it is in no document.
- **Notes, warnings for elixirs and blessings, attunements.** Each is as big as an AddOn of its own. Later, if the owner wants one.

## Probes

The chat box holds 255 letters, and some of these lines are longer. So the test AddOn `tools/probe/LustreProbe/` holds them all, with a button each, beside the probes of the other plans. It never ships. [Its README](../../tools/probe/README.md) tells what each answer decides. The lines below show what is asked.

`C_Timer.After` matters: it runs the call without a click, as a helper would. All of them are for outside a fight.

### 1. May an AddOn take off a buff?

Cast a buff on yourself that you can right-click away.

```text
/run C_Timer.After(1,function() local a=C_UnitAuras.GetAuraDataByIndex("player",1,"HELPFUL|CANCELABLE") print(a and a.name) C_UnitAuras.CancelAuraByInstanceID("player",a.auraInstanceID) end)
```

- The buff goes: build the helper as written.
- It stays, or an error comes: run the inner part again without `C_Timer.After`. If it works only then, the helper becomes a button "Take them off now". If it never works, drop the helper.

### 2. Do sound mutes work?

```text
/run print(type(MuteSoundFile),type(UnmuteSoundFile)) MuteSoundFile(567481) C_Sound.PlaySound(SOUNDKIT.IG_MAINMENU_OPTION,"Master")
/run UnmuteSoundFile(567481) C_Sound.PlaySound(SOUNDKIT.IG_MAINMENU_OPTION,"Master")
```

DaylightUI mutes this file too, so first set its click sound to the game's own. Then `/reload`.

- Silent, then a click: build it.
- `nil`, or never silent: drop the helper.

### 3. Do the macros work, and what are the spells named?

```text
/run local i=CreateMacro("SundryTest",134400,"#showtooltip item:117\n/use item:117",true) print(i,GetMacroInfo(i))
/run for _,s in ipairs({433,430,439,437,746}) do print(s,C_Spell.GetSpellName(s)) end
/run for b=0,4 do for s=1,C_Container.GetContainerNumSlots(b) do local i=C_Container.GetContainerItemID(b,s) if i then local n=C_Item.GetItemSpell(i) if n then print(i,n,select(6,C_Item.GetItemInfoInstant(i)),select(7,C_Item.GetItemInfoInstant(i))) end end end end
```

Carry food, drink, one buff food, a healing potion, a mana potion and a bandage. Delete the test macro after.

- Spell names of the items equal the sample names: use them as planned.
- Potions have other names: compare with the spell of a known potion (items 118 and 2455) in place of 439 and 437.
- Buff food has the name of plain food: leave food out whose tooltip has the line for "well fed".
- Then make a macro with two `/use` lines, the first for a potion you do not have. If the second one is used, keep up to three lines. If not, one line.

### 4. Does gear change while mounting, without a click?

Make a set named `Ride` that changes the gloves.

```text
/run local f=CreateFrame("Frame") f:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED") f:RegisterEvent("EQUIPMENT_SWAP_FINISHED") f:SetScript("OnEvent",function(_,e,...) print(e,IsMounted(),...) if e:find("MOUNT") and IsMounted() then C_EquipmentSet.UseEquipmentSet(C_EquipmentSet.GetEquipmentSetID("Ride")) end end)
/run local l=GetInventoryItemLink("player",10) C_Timer.After(5,function() C_Item.EquipItemByName(l,10) end)
```

For the second line, change gloves by hand within the five seconds.

- Both work: build as written.
- The first does nothing: try `C_Timer.After(0.5, ...)` inside. If that fails too, drop the helper.
- The second does nothing: dismounting needs a second set, picked by the player ("Set to walk in"). That adds one dropdown.

### 5. How long is a battleground open?

Before you join a queue:

```text
/run print(type(GetBattlefieldPortExpiration),type(GetMaxBattlefieldID)) local f=CreateFrame("Frame") f:RegisterEvent("UPDATE_BATTLEFIELD_STATUS") f:SetScript("OnEvent",function(_,_,i) local g=GetBattlefieldPortExpiration print(GetTime(),i,GetBattlefieldStatus(i),g and g(i)) end)
```

Let one run out and read the times.

- It is a function: use its number. Its first value shows if it is in seconds.
- `nil`: use the time between "confirm" and the end as the length. If that time differs between two queues, show no number, only the warning that it is ready. Then the helper is not worth it and we drop it.

### 6. What does a trade tell us?

```text
/run local f=CreateFrame("Frame") for _,e in ipairs({"TRADE_SHOW","TRADE_ACCEPT_UPDATE","TRADE_CLOSED","UI_INFO_MESSAGE"}) do f:RegisterEvent(e) end f:SetScript("OnEvent",function(_,...) print(GetTime(),...) end) print(ERR_TRADE_COMPLETE,GetPlayerTradeMoney)
```

Make one trade and cancel one.

- The message comes and equals `ERR_TRADE_COMPLETE`: build as written.
- `ERR_TRADE_COMPLETE` is `nil`: compare with the number of the message (its first value).
- No message at all: a trade counts as done when both sides had accepted (`1, 1`) and no cancel event followed.

### 7. Who is in the guild, and may we invite?

```text
/run print(type(IsGuildMember),C_PartyInfo.CanInvite()) local f=CreateFrame("Frame") f:RegisterEvent("CHAT_MSG_WHISPER") f:SetScript("OnEvent",function(_,_,t,n,...) local g=select(10,...) print(t,n,g,C_FriendList.IsFriend(g),C_GuildInfo.MemberExistsByName(n)) if t=="inv" then C_PartyInfo.InviteUnit(n) end end)
```

Ask a guild member to whisper "inv".

- Invited: build it. Use whichever guild check answered true. With none, "Friends and guild" becomes "Friends".
- Not invited: the helper cannot work by itself. Drop it, since DaylightUI has the button already.

### 8. Does the game stand you up by itself?

```text
/run for _,c in ipairs({"autoStand","autoDismount","autoUnshift","autoDismountFlying"}) do print(c,C_CVar.GetCVarInfo(c)) end
```

This changes nothing in the first set. It decides whether a ninth helper is worth a plan.

## Risks

- **Taint.** Taint is the mark the game puts on everything an AddOn has touched. Tainted code may not do protected things. We hook nothing, write nothing on Blizzard's frames and change no game settings. The only writes into shared state are the macros and the sound mutes.
- **A fight.** Macros, gear and buffs wait for its end. The timer, the trade log, the invite and the picture do not need to.
- **Secrets.** Whisper text, names and buffs can be secret. Each is asked first. The stubs in the tests can make values secret, so there is a spec for each.
- **Lost gear or macros.** The riding set never deletes or sells anything. Macros are made only by a click and changed only if they are ours.
- **Other players' names.** The trade log holds names, only in the saved file of that character. No name appears in reports, tests or pictures of the store page.
- **Cost.** Off means nothing runs. The bag scan is the biggest work: once per burst, at most 200 places, item answers kept by item number. The aim is under one millisecond.
- **Calls that are not in the documents.** Each one is asked with `type(f) == "function"` at the start. If it is missing, the card stays closed with "The game does not offer this".
- **DaylightUI adds one of these later.** Then we take ours out (ADR-0145).

## Files

### The new AddOn

| File | What it is |
| --- | --- |
| `addons/Sundry/Sundry.toc` | As in `GuideTandem.toc`: Interface 16001, `Sundry (DaylightUI Plugin)`, category and group, `Dependencies: DaylightUI`, `OptionalDeps: BigWigs, DaylightArmory`, `SavedVariablesPerCharacter: SundryCharDB`, the version block for release-please |
| `addons/Sundry/CLAUDE.md`, `README.md`, `LICENSE`, `CHANGELOG.md` | Rules for agents, text for players, All Rights Reserved, an empty change log |
| `Core/Version.lua`, `Core/Plugin.lua`, `Core/Helpers.lua` | The version, the plugin, the register that starts and stops helpers |
| `Overview.lua`, `Media/mascot.png`, `Media/icon.png` | Made by scripts |
| `Macros.lua`, `Riding.lua`, `Buffs.lua`, `Sounds.lua`, `SoundList.lua`, `Queue.lua`, `Invite.lua`, `Trades.lua`, `LevelPicture.lua` | One helper each |
| `Page.lua` | The options. Last in the `.toc` |
| `tools/sundry-art/` | The icon's source and a `README.md` with the sources of the art and the sound numbers |
| `tests/Sundry/` | `boot.lua` and the specs below |
| `.github/workflows/sundry.yml` | A copy of `guide-tandem.yml` with the job `Sundry CI` |
| `docs/store/Sundry.md`, `docs/store/Sundry-icon.png` | Made by scripts |

### Shared files to change

These also belong to others. Take them in one go at the start, and only add.

| File | Change |
| --- | --- |
| `scripts/addons.ts` | The entry: name, folder, component, scope `sundry`, workflow, check `Sundry CI`, extra paths. The commit scope follows from it |
| `scripts/icons.ts`, `scripts/jewel.ts` | The icon in the V2 look |
| `scripts/icons.test.ts`, `scripts/build.test.ts`, `scripts/validate-commit-msg.test.ts` | Where they list AddOns or scopes |
| `tools/overview/overview.json`, `tools/overview/art/`, `tools/overview/README.md` | The Overview entry and the mascot's pose |
| `release-please-config.json`, `.release-please-manifest.json` | The package, at `0.0.0` |
| `.luacheckrc` | `SundryCharDB` and the game calls it lacks |
| `types/forever.lua` | Types for the calls that are not in the documents, if the check asks |
| `tests/stubs/wow.lua` | Macros, sets, trades, sounds, queue, screenshot |
| `addons/!LightningBug/Report.lua`, `.github/ISSUE_TEMPLATE/bug.yml`, `.github/ISSUE_TEMPLATE/feature.yml` | The name in the list. `Report.lua` and `bug.yml` must match |
| `.github/pull_request_template.md` | The name, where the others stand |
| `README.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `package.json` | Tables, map, scopes, description |
| `.claude/` agents, rules and skills that name each AddOn | The name |
| `docs/RELEASING.md` | The table, and `Sundry CI` in the list of required checks |
| `docs/THIRD-PARTY.md` | The icon row, and the source of the sound numbers |
| `docs/decisions/` | One ADR for the AddOn: its name, its first set, what was left out |
| `docs/plan/PLAN.md`, `docs/WORKLOG.md`, `docs/next-test.md`, `docs/agents/in-game-test-run.md` | The plan, the log and the test rows |

**The Overview page** has four features, one for each page of settings. Headline: "Small things that should just work". The mascot needs a new pose: he unpacks a small leather bag full of odd, useful things. It is made the same way as the others, and he has blue eyes. The pose is the owner's to look at, so a first draft can use an existing pose until then.

**The icon:** a small leather pouch with a cord, one clear shape, in the gradient of the other icons.

**On GitHub,** the owner adds `Sundry CI` to the required checks after its first run. On CurseForge and Wago the owner reserves the name.

## Build steps

1. The folder, the `.toc`, `Core/`, an empty page, the workflow, the release files and all shared files. `bun run check` is green with no helpers in it. Do this after the owner picked the name, or with the working name and one rename later.
2. `Core/Helpers.lua` with its spec: start, stop, a helper that fails, a switch flipped in a fight.
3. Picture at each level. It is the smallest and tries the frame around it.
4. The probes, all in one visit to the game. Steps 1 to 3 do not wait for them.
5. Trade log and invite by whisper.
6. Macros that keep up.
7. Riding set.
8. Battleground timer.
9. Muted sounds with its list. Unwanted buffs. Both only if the probes say yes.
10. Icon, mascot, Overview, store text, ADR, test rows.
11. The `taint-auditor` and `lua-reviewer` agents look at it. Then the owner plays with it.

If time gets short, the order of worth is: macros, riding set, trade log, battleground timer, invite, sounds, buffs, picture. Each step leaves an AddOn that can be released.

## Specs

| Spec | What it proves |
| --- | --- |
| `load_spec` | Loads with DaylightUI. Without it, or with an old one, it says so and stays still. With everything off it has no events and no frames |
| `helpers_spec` | Start and stop, one failing helper does not stop the others, the error reaches the handler |
| `page_spec` | Every row has a default and passes DaylightUI's checks. Missing calls close the card |
| `macros_spec` | Picks the best by level. Conjured first. Writes nothing in a fight, nothing when equal, nothing while the macro window is open, nothing into a macro that is not ours. Made only by a click. All 30 places full gives a message |
| `riding_spec` | Set on, same pieces back. Fight, taxi, dungeon, `/reload`, full bags, a slot the player changed, a deleted set |
| `buffs_spec` | Only chosen buffs, only outside a fight, no endless loop, secrets do nothing |
| `sounds_spec` | Mutes at login, unmutes only its own, no file of the other AddOns in the list |
| `queue_spec` | With and without the expiration call, after a `/reload`, two queues at once, the warning once |
| `invite_spec` | Whole word only, capital letters, strangers, a full group, the limits, secrets |
| `trades_spec` | Done and canceled, gold on both sides, slot 7, 200 rows, a secret name |
| `level_spec` | One picture for two quick levels |
| `overview_spec` | As in Guide Tandem |

## Test steps for the game

Numbers are given when they go into `docs/next-test.md`. Use easy hostile mobs for fights.

1. Open DaylightUI's options. Sundry is there with its Overview and four pages. Every switch is off.
2. Turn on "Macros that keep up". Make the food macro and put it on your bar. Carry two kinds of food. It eats the better one.
3. Sell or eat the better one. The icon changes to the other.
4. Hit an easy mob and use up a potion in the fight. No error. After the fight the macro shows the next potion.
5. Change the text of the macro yourself. It stays as you wrote it.
6. Make a set for riding and pick it. Mount up: it goes on. Dismount: your own gear is back, every piece.
7. Mount up, `/reload`, dismount. Your gear is back.
8. Ride into an easy mob until you are off the mount. Fight in the riding gear. After the fight your gear is back.
9. Ride a flight path. Nothing changes.
10. Add a buff to "Unwanted buffs" and get it again. It goes. Get it in a fight with an easy mob: it goes after the fight.
11. Turn on "Muted sounds" and fail a spell. Silence. Turn it off: the sound is back. DaylightUI's own sounds are as before.
12. Join a battleground queue. When it is ready, the seconds run down and the warning comes. Put the game in the background once.
13. Ask a friend to whisper "inv". They are invited. "invite me please" does nothing.
14. Trade one item and some gold. It is in the list. Cancel a trade: it is not.
15. Gain a level. The picture is in the Screenshots folder with DaylightUI's animation on it.
16. Turn everything off and `/reload`. Lightning Bug has nothing from Sundry.

## What the owner decides

1. **The name.** Decided: Sundry. Before it is reserved, look for it on CurseForge and Wago.
2. **The mascot's pose** for the Overview page. Recommended: he unpacks a small leather bag.

Everything else above is decided here, and can change after the test.
