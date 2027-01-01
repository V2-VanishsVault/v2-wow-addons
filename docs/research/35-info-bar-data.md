# Info Bar: what the game and other AddOns can tell

Research note 35. Status: desk research, 2026-12-29. Checked against Blizzard's generated docs and UI source, build 1.60.1.71427, and the installed DaylightUI 3.5 (API 1.33), Glowey's Recipes 5.10.0 and Forever Data Bar. Nothing in this note was run in the game.

Tags: **verified (Blizzard source)** (the generated docs, or Blizzard code that loads on Forever), **verified (local)** (this repository), **prior art** (another AddOn's guide or code, read to learn, never copied), **measured**, **unverified** (an inference to test). A tag at the end of a paragraph, bullet or table holds for all of it, except where a claim has its own.

"No secret flag" means the docs do not mark the return as secret. It does not prove it never is, and calls Blizzard does not document have no flags to read. Check `issecretvalue` on what comes in.

## Summary

- **Nearly every item can be built** from calls Blizzard's own Forever code uses. verified (Blizzard source)
- **Secret at times:** character stats and speed, and the guild roster in dungeons, raids, boss fights and PvP. Show such a value alone or keep the last readable one, dimmed. verified (Blizzard source)
- **The game never says why money changed.** The source is worked out from what is open and what was just called; the rest is "Other". verified (Blizzard source)
- **Currencies:** the game lists only what its own currency list shows. Marks and tokens that are items must be counted as items. verified (Blizzard source)
- **Gathering:** the game does not tell what can be gathered at which skill. Glowey's Recipes does, for reading in the game. prior art
- **Room at the screen's edge** exists at the bottom only, through a DaylightUI internal. prior art
- **We must draw** the anvil, FPS, ping, memory, stats, boot, sun and moon ourselves: no such icon was found in Blizzard's Forever code. verified (Blizzard source)

## Rules for all items

- `UnitStat`, armor, attack power, crit, hit modifiers, haste, dodge and `GetUnitSpeed` carry `SecretWhenUnitStatsRestricted`. Ask `C_Secrets.ShouldUnitStatsBeSecret()`, and check each value. verified (Blizzard source) Whether an ordinary fight triggers it: unverified.
- `ADDON_RESTRICTION_STATE_CHANGED(type, state)` fires before a restriction starts and after it ends. `C_RestrictedActions.IsAddOnRestrictionActive` always answers false while it is being sent: use the payload, or read again on the next frame. verified (Blizzard source)
- A secret may go to `FontString:SetText`, `FontString:SetFormattedText`, `StatusBar:SetValue` and `SetMinMaxValues`. `Button:SetText` refuses it. verified (Blizzard source) `GameTooltip:AddLine` and `AddDoubleLine`: unverified.
- Never pass a secret as an argument: most calls take one only from Blizzard's code. verified (Blizzard source)
- `ShowUIPanel` and `HideUIPanel` refuse AddOn code in combat and show "action blocked". The functions that end in them do other work first, so test `InCombatLockdown()` before calling. This covers character, professions, guild, friends, map and calendar. verified (Blizzard source)
- `hooksecurefunc` cannot be undone. Install a hook when the bar is first turned on and gate it with our switch. verified (Blizzard source)

## Currency

- `GetMoney()` gives copper, no secret flag. `PLAYER_MONEY` has no payload: keep the last value and take the difference. Coin atlases: `coin-gold`, `coin-silver`, `coin-copper`. verified (Blizzard source)
- `C_CurrencyInfo.GetCurrencyListSize()` and `GetCurrencyListInfo(index)` walk the list; a row has `name`, `iconFileID`, `quantity`, `maxQuantity`, `isHeader`, `isHeaderExpanded`, `currencyID`, `discovered`. It may return nothing. Event `CURRENCY_DISPLAY_UPDATE`. verified (Blizzard source)
- The list holds only what the game's own currency window shows, not every currency of the version. `GetCurrencyInfo(currencyID)` answers for an ID we know. verified (Blizzard source) So "every currency, also those at zero" needs our own list of IDs next to the game's, and an ID that answers nothing is left out. Rows under a closed header may be missing: unverified. Do not open headers, that changes the player's window.
- `C_Item.GetItemCount(itemInfo, includeBank)` counts battleground marks and event tokens; `C_Item.GetItemInfo` gives name and icon and may return nothing until the item is loaded. verified (Blizzard source) Blizzard's UI code names no mark IDs (searched for the words and three IDs), so our list of item IDs is unverified until seen in the game.

### Where gold came from

No event names a reason. Keep a context (which window is open), a short intent (from a hook that runs after the call), and give each difference to the intent, then the context, then "Other". The events and calls below exist, verified (Blizzard source); their order against `PLAYER_MONEY` is unverified.

| Source | Signals |
| --- | --- |
| Loot | `LOOT_OPENED`, `LOOT_CLOSED`, `CHAT_MSG_MONEY` (as a signal, do not read its text) |
| Quest | `QUEST_TURNED_IN(questID, xpReward, moneyReward)` |
| Vendor | `MERCHANT_SHOW`, `MERCHANT_CLOSED`; a gain is a sale, a loss a purchase |
| Repair | hook `RepairAllItems(guildBankRepair)`, with `GetRepairAllCost()` read before; one piece: `InRepairMode()`, a loss and `UPDATE_INVENTORY_DURABILITY` |
| Auction house | `AUCTION_HOUSE_SHOW`, `AUCTION_HOUSE_CLOSED`, `AUCTION_HOUSE_AUCTION_CREATED`; hooks on `C_AuctionHouse`. If `PostItem` returns `needsConfirmation`, the confirm call follows: count once |
| Mail | `MAIL_SHOW`, `MAIL_CLOSED`; hooks `TakeInboxMoney`, `AutoLootMailItem`, `SendMail`; `GetInboxInvoiceInfo` tells auction income from other mail. Read the inbox on `MAIL_INBOX_UPDATE` |
| Trade | `TRADE_SHOW`, `TRADE_CLOSED`, `GetPlayerTradeMoney()`, `GetTargetTradeMoney()` |
| Flight, trainer | `TAXIMAP_OPENED` with hook `TakeTaxiNode`; `TRAINER_SHOW` with hook `BuyTrainerService` |
| Guild bank | hooks `DepositGuildBankMoney`, `WithdrawGuildBankMoney`; a transfer, neither earned nor spent |

- Money can arrive just after a window closed. Keep the context for a moment. unverified
- Forever Data Bar's notes say `MAIL_CLOSED` and the auction purchase events did not fire on Forever. Listen to `PLAYER_INTERACTION_MANAGER_FRAME_HIDE(type)` too. prior art
- Other characters appear only after one login with Lustre. The history needs a saved variable of our own, because DaylightUI's settings belong to the profile. prior art

## Professions

- `GetProfessions()` returns up to two main and further secondary indexes. Blizzard's own files disagree on the order of the secondary ones: save by `skillLine`, never by place. `GetProfessionInfo(index)` gives name, icon, rank, maxRank, skillLine and more. Both undocumented. Event `SKILL_LINES_CHANGED`. verified (Blizzard source)
- `C_TradeSkillUI.GetRecipeInfo(recipeSpellID)` has `learned`, `relativeDifficulty` (0 orange, 1 yellow, 2 green, 3 gray), `numSkillUps`, `canSkillUp`, `maxTrivialLevel`. `GetFilteredRecipeIDs()` lists what the open window shows, after its filters. `TRADE_SKILL_LIST_UPDATE` tells of changes. verified (Blizzard source) Whether they answer before the window was opened: unverified.
- `OpenProfessionUIToSkillLine(skillLineID)` opens a profession, out of combat. verified (Blizzard source) From AddOn code without a block: unverified. Some professions have no crafting window.

### Glowey's Recipes

- The AddOn is `DaylightRecipes`. Its public API is the global `DaylightRecipes.API`, `major` 1, `minor` 4. A change that breaks a call raises `major`; some calls came without a new `minor`, so type-check each. prior art, `API.lua`
- Its `LICENSE.md` invites other AddOns to use what it offers in the game, the API included, without copying its code or art. prior art

| Call | Gives |
| --- | --- |
| `Known()` | spell to true: recipes this character knows; read only |
| `Recipes()` | spell to `{ skill line, { orange, yellow, green, gray }, materials as a flat list, output or false, recipe item or false, ... }`; its own table, never write to it |
| `Materials(spell)` | `{ { itemID, count }, ... }`, a copy |
| `Output(spell)` | itemID and count, nothing for an enchant |
| `LearnAt(spell)`, `TrainerCost(spell)` | skill it is learned at; cheapest fee in copper; or nil |

All prior art, `API.lua` and the data AddOn's `README.md`.

- **Gathering** comes from the load-on-demand AddOn `DaylightRecipes_GatherData` (GPL-3.0). Once loaded it sets the global `DaylightRecipesGatherData`, `{ format = 1, tables = ... }`. Another `format` counts as no data. prior art
- `tables.GatherNodes` maps an object's entry to **`{ skill, loot key, skill line, English name }`, in that order**. `skill` is false for a fishing pool. Lines: 182 Herbalism, 186 Mining, 356 Fishing. `GatherMobs` holds creatures by level (393 Skinning), `GatherZones` what stands in each map. The names are English only. prior art
- The data has the skill a node needs, not where it changes color. Glowey's Recipes counts yellow from 25 above, green from 50, gray from 100. prior art; on the live game unverified.
- Load it with `C_AddOns.LoadAddOn(name)`, which returns `loaded` and a reason, both optional. verified (Blizzard source) Only out of combat and on the first hover ([ADR-0138](../decisions/ADR-0138-gloweys-recipes-gives-the-profession-details.md)). It is GPL-3.0 and Lustre is not: read it while the game runs, ship none of it.

## Skills

- `C_SkillInfo.GetNumSkillLines()`, `GetSkillLineInfo(index)`, `GetSkillLineInfoByID(ID)`; fields `skillID`, `name`, `isHeader`, `rank`, `modifier`, `maxRank`, `parentSkillLineID`, `skillLineCategoryID`. No secret flag, no icon. verified (Blizzard source)
- Read by ID, so closed headers do not matter. IDs: Swords 43, Axes 44, Bows 45, Guns 46, Maces 54, two-handed Swords 55, Defense 95, Staves 136, two-handed Maces 160, Unarmed 162, two-handed Axes 172, Daggers 173, Thrown 176, Crossbows 226, Wands 228, Polearms 229, Feral Combat 3014. verified (Blizzard source)
- Equipped weapon: `GetInventoryItemID("player", slot)`, then class and subclass from `C_Item.GetItemInfoInstant`. An empty hand is 162, a druid in a form 3014. Guard `maxRank` 0. verified (Blizzard source)
- Languages and riding: no IDs found in Blizzard's code. unverified

## Character stats, XP and speed

- `UnitStat(unit, 1..5)` returns current, effective, positive and negative: strength, agility, stamina, intellect, spirit. `UnitArmor` returns base, effective, real, bonus. Attack power and hit chance need a sum, impossible while secret. verified (Blizzard source)
- `UnitHealthMax` and `UnitPowerMax` should stay readable for the player; `UnitHealth` is always secret. verified (Blizzard source)
- XP: `UnitXP`, `UnitXPMax`, `GetXPExhaustion()` (nil when not rested), no secret flag. Events `PLAYER_XP_UPDATE`, `PLAYER_LEVEL_UP`, `UPDATE_EXHAUSTION`. `GameRulesUtil.CanShowExperienceBar()` is Blizzard's own test for showing the bar. verified (Blizzard source)
- XP in finished quests: `C_QuestLog.GetInfo(i)`, `ReadyForTurnIn(questID)`, `GetQuestLogRewardXP(questID)`. verified (Blizzard source) Right for a quest that is not selected: unverified.
- `GetUnitSpeed("player")` returns current, run, flight and swim speed. Blizzard shows speed / 7 * 100 of the possible speed, not the current one. No event covers every change: a timer of about 0.2 s, only while moving. verified (Blizzard source); the interval is our choice.

## Durability, bags, mail, hearthstone

- `GetInventoryItemDurability(slot)` returns current and maximum, undocumented; skip nil and 0. Events `UPDATE_INVENTORY_DURABILITY`, `PLAYER_EQUIPMENT_CHANGED`. verified (Blizzard source)
- Repair cost: sure at a vendor only, `GetRepairAllCost()`. Away from one, `C_TooltipInfo.GetInventoryItem("player", slot).repairCost` may be filled. unverified. Otherwise show the last vendor's cost and say so.
- `C_Container.GetContainerNumSlots(bag)` and `GetContainerNumFreeSlots(bag)`, which also returns the bag family; 0 is a normal bag. Loop from 0 to `NUM_BAG_SLOTS`. Event `BAG_UPDATE_DELAYED`. Vendor price: `sellPrice`, the 11th return of `C_Item.GetItemInfo`. verified (Blizzard source)
- `ToggleAllBags()` from our click may taint the item buttons. unverified
- `HasNewMail()` and `GetLatestThreeSenders()`, undocumented; event `UPDATE_PENDING_MAIL`. No call found for how much mail waits. verified (Blizzard source)
- `GetBindLocation()`, event `HEARTHSTONE_BOUND`; item 6948; `C_Container.GetItemCooldown(6948)` returns start, duration, enable or nothing. Do not use `C_Spell.GetSpellCooldown`, it can be secret. verified (Blizzard source)
- Using it needs a secure button: `type="item"`, `item="item:6948"`. Digits alone mean an inventory slot. Register both "AnyUp" and "AnyDown", or set `useOnKeyDown=false`: with "AnyUp" alone and the CVar `ActionButtonUseKeyDown` on, nothing happens. verified (Blizzard source)
- DaylightUI's `API.Caster` lays one secure button over a hovered row, out of combat only, so the bar is neither its parent nor its anchor. It passes on left drags only. prior art

## Friends, guild, party loot

- Friends: ask `C_FriendList.IsLegacyFriendSystemEnabled()` first. `GetNumOnlineFriends()`, `GetFriendInfoByIndex(i)`; the calls return nothing when the list is not ready. Event `FRIENDLIST_UPDATE`. verified (Blizzard source)
- Battle.net: `BNGetNumFriends()` (undocumented) returns total and online; `C_BattleNet.GetFriendAccountInfo(i)` has `gameAccountInfo`. Never sort by, read apart or save `accountName`; sort by `battleTag` or character. Give the name a fixed width. verified (Blizzard source)
- Guild: `C_Club.GetGuildClubId()`, `FocusMembers(clubId)`, wait for `AreMembersReady(clubId)`, then `GetClubMembers` and `GetMemberInfo`. Online is presence 1, 4 or 5. verified (Blizzard source)
- Both roster calls are secret in chat lockdown: boss fights, challenge mode, PvP matches, and dungeon and raid maps. Test `C_ChatInfo.InChatMessagingLockdown()` and keep the last plain list, marked old. verified (Blizzard source)
- `GetNumGuildMembers()` exists; that its second return is the online count is unverified. `GetGuildRosterInfo` was not found: treat it as absent.
- Clicks: `ChatFrameUtil.SendTell(name)`, `ChatFrameUtil.SendBNetTell(accountName)`, `C_PartyInfo.InviteUnit(name)`. verified (Blizzard source)
- Loot: `C_PartyInfo.GetLootMethod()` returns the method (0 free for all, 1 round robin, 2 master looter, 3 group, 4 need before greed, 5 personal) and the master looter's IDs. `GetLootThreshold()` is undocumented. Events `PARTY_LOOT_METHOD_CHANGED`, `GROUP_ROSTER_UPDATE`; no event found for the threshold. verified (Blizzard source)

## Location, clock, performance

- `GetZoneText()`, `GetSubZoneText()`; events `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS`, `ZONE_CHANGED_NEW_AREA`. `C_PvP.GetZonePVPInfo()` and `C_Map.GetMapLevels(mapID)` may return nothing; use levels only above 0. Coordinates have no event: poll while shown. verified (Blizzard source)
- `GetGameTime()` returns the realm's hour and minute. `C_DateAndTime.IsDayTime()` with `DIEL_CYCLE_CHANGED` is the game's own day and night. `GetSecondsUntilDailyReset()` and `GetSecondsUntilWeeklyReset()` exist. No event for the minute: aim one timer at the next one. verified (Blizzard source)
- `GetFramerate()`; `GetNetStats()`, third and fourth returns are home and world ping. No events. verified (Blizzard source)
- AddOn memory: `UpdateAddOnMemoryUsage()`, then `GetAddOnMemoryUsage(name)` in KB. Blizzard's code calls the scan expensive and spaces it 15 s. On hover only, not in combat (our choice). verified (Blizzard source)

## Lightning Bug

- It publishes a LibDataBroker object named "Lightning Bug", of type "data source", when its files load. Read it with `LibStub("LibDataBroker-1.1", true)` and `GetDataObjectByName("Lightning Bug")`. verified (local), `addons/!LightningBug/Broker.lua`
- `text` is "0", "1 error" or "3 errors", not a number: errors since login or the last Clear all. `icon` is a path. `OnClick(frame, button)`: left opens or closes the window, right opens the menu. `OnTooltipShow(tooltip)` adds plain lines with `AddLine`: errors, unread, whether it is blocked. verified (local)
- Changes come through the library's callback `LibDataBroker_AttributeChanged_Lightning Bug`, with name, key and value. verified (local), the library's embedded copy

## DaylightUI as the platform

All prior art, from DaylightUI's `API.md` and code. What is marked internal may change with any update, so guard it.

- **Movers:** `me.RegisterMover(frame, key, label, default, opts)` scales the frame. Full width is `UIParent:GetWidth() * UIParent:GetEffectiveScale() / frame:GetEffectiveScale()`, worked out again when scale or display changes. No unregister: register on first use, `SuspendMover` while off. After a resize, `SaveMover`.
- **Fades:** `me.RegisterFade` owns the alpha of the frames it is given. Hand it the outer frame. No unregister: give it an empty list while off.
- **Room at the bottom (internal):** wrap `DataBar.Room` of the InfoPanel module and call `DUI.Movers.SetBottomRoom`. Calling the second alone is overwritten.
- **Its own bar off:** `me.Override("InfoPanel", "databar.enabled", false)` returns nil when another plugin holds it. The hold ends without a callback when the player changes the setting.
- **Settings:** values equal to the default are removed at logout, entry by entry. Default lists must be empty and filled once by code, with a flag. Path parts are strings: use `b1`, not `1`. `me.Get` returns the live table: copy before changing.
- **Options pages** must be declared at load. DaylightUI has no list to drag; draw a ghost on `UIParent`, keep up and down buttons. This corrects note 32: a card can no longer be put on DaylightUI's own Data bar page.
- **Menus:** no submenus. Bar, then section, is a second `API.Menu` in the first one's pick.
- **Tooltips:** there is no public tooltip call. Fill `GameTooltip` with plain lines; DaylightUI skins it.

## Icons and art

- Confirmed art by reference: `ui-hud-minimap-mail-icon`, `Interface\Icons\XP_Icon`, `Interface\Buttons\UI-GroupLoot-Dice-Up`, `waypoint-mappin-minimap-untracked`, `Interface\Icons\ui-hud-actionbar-bag`, `UI-HUD-MicroMenu-GuildCommunities-Up`, `friends-icon-addFriend`, `Interface\Icons\INV_Misc_PocketWatch_01`. Hearthstone: `C_Item.GetItemIconByID(6948)`. Professions: the icon from `GetProfessionInfo`. verified (Blizzard source)
- Ask `C_Texture.GetAtlasInfo(atlas)` before using an atlas; fall back to our own icon. verified (Blizzard source)
- Bar backgrounds: a 512x64 strip that repeats in x, `SetTexture(file, "REPEAT")` and `SetTexCoord(0, width / (height * 8), 0, 1)`; eight numbers turn it for a vertical bar. verified (Blizzard source) Turned and repeated at once: unverified.
- Clock line: one 512x32 sky strip, the spark at `minutes / 1440 * width`, set once a minute. A gradient takes two colors per texture only. verified (Blizzard source)
- Lustre's image budget had 17 KiB left before this work. measured. The new art needs an estimated 250 to 400 KB, so the budget must be raised.
- Forever has nine classes: Warrior, Paladin, Priest, Shaman, Druid, Rogue, Mage, Warlock, Hunter. verified (Blizzard source)

## Not possible

- A sure source for every copper, or gold history from before Lustre ran.
- A complete list of currencies from the game alone.
- What can be gathered at which skill, from the game alone.
- Arithmetic, colors by value or fitted widths on a secret stat or speed.
- Counting or sorting the guild roster in chat lockdown.
- Opening the game's panels from our code in combat, or moving, showing or hiding the Hearthstone button then.
- The number of waiting mails, or their gold, away from a mailbox.
- Room for a bar at the top, left or right in DaylightUI.
- Icons for weapon skills from `C_SkillInfo`.

## Open questions

To test in the game:

1. Open the Currency tooltip with a header closed in the game's currency window, then open: do rows go missing? Which currency IDs answer `GetCurrencyInfo`? Which item IDs do the marks and event tokens have?
2. Loot, sell, repair, fly, train, mail, trade and use the auction house: in which order do `PLAYER_MONEY`, our hooks and the close events come? Does `MAIL_CLOSED` fire?
3. After login, before opening a profession: does `GetRecipeInfo` answer? After opening it once and closing it?
4. With Glowey's Recipes on, does `C_AddOns.LoadAddOn("DaylightRecipes_GatherData")` from our hover set the global, how long does it take, and do gathering colors change at 25, 50 and 100?
5. In an open-world fight, a dungeon boss fight and a battleground: which of stats, speed, durability, professions, skill ranks and item cooldown are secret (`issecretvalue`)?
6. Does `SKILL_LINES_CHANGED` fire on each weapon and Defense point in combat?
7. Is `repairCost` filled away from a vendor?
8. Hearthstone button with `ActionButtonUseKeyDown` on and off: does it fire once each time?
9. Click bags, professions, guild and friends from the bar, then use a bag item: any "action blocked"?
10. Guild: what does `GetNumGuildMembers()` return, and is the roster empty before `FocusMembers`?
11. Does waiting quest XP match the turn-in window, also with closed quest headers?
12. Does `GetMapLevels` answer in the old zones? Are coordinates nil in dungeons?
13. When does `IsDayTime()` change, against realm time? Are the daily and weekly resets right?
14. Does wrapping `DataBar.Room` move the action bars and chat, also after a fight? Is a full-width bar right at a DaylightUI scale other than 1?
15. Do repeated and turned strips show seams at full width? Are 64 px icons sharp at 12 to 16 px?
16. Dragging over a clickable item: does the secure button take the right-drag?
17. How long does the memory scan take?

## Sources

- Blizzard's generated API docs and UI source, build 1.60.1.71427 (`bun run api`, `bun run api:grep`). Main files: `Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua`, `PaperDollFrameStats.lua` and `SkillsFrame.lua`; `Blizzard_TokenUI/Camelot/Blizzard_TokenUI.lua`; `Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.lua`; `Blizzard_Communities/CommunitiesMemberList.lua`; `Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua`; `Blizzard_Minimap/Mainline/Minimap.lua`; `SecureTemplates.lua`.
- The installed DaylightUI 3.5: `API.md`, `API.lua`, `Movers.lua`, `DB.lua`, and `DataBar.lua` and `DataTexts.lua` of its InfoPanel module. prior art.
- The installed Glowey's Recipes 5.10.0: `API.lua`, `LICENSE.md`; `README.md` of `DaylightRecipes_Data`; `Export.lua` and the shape of `Gather.lua` in `DaylightRecipes_GatherData`. prior art.
- The installed Forever Data Bar, All Rights Reserved: behavior only. prior art.
- `addons/!LightningBug/Broker.lua` in this repository.
- Related: [note 32](32-info-bars.md), [ADR-0112](../decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md), [ADR-0137](../decisions/ADR-0137-how-the-info-bar-is-laid-out.md), [ADR-0138](../decisions/ADR-0138-gloweys-recipes-gives-the-profession-details.md).
