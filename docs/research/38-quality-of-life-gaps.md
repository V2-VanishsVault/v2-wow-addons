# Quality of life: what DaylightUI and its plugins do not have

Research note 38. Status: read on 2026-12-29 for a new AddOn, still without a name. The owner wants no overlap with DaylightUI or its popular plugins. Sources: the pages of [Naowh Forever](https://www.curseforge.com/wow/addons/naowhforever) 3.4.0 and [Leatrix Plus](https://www.curseforge.com/wow/addons/leatrix-plus) 1.60.50 (both All Rights Reserved: ideas only, ADR-0019); DaylightUI 3.5 and the plugins on the owner's computer, searched by text; the CurseForge pages of 19 more plugins and AddOns that work with DaylightUI.

Limits: "not found" is the result of a text search, not a proof. The search for DaylightUI on CurseForge has 115 results; we saw the first 50 and read 19 pages. Leatrix Plus's page names groups of options, not each of its 80 or so. Nothing was tried in the game.

## Covered already, so not for us

| Feature | Who has it |
| --- | --- |
| Sell junk, repair, fast looting, accept and hand in quests, skip gossip, skip cinematics, type DELETE, train all, hide red errors, camera distance | DaylightUI |
| Bags, mail, auction house, tooltips, chat copy and history, map, coordinates, flight times, data texts, AFK screen, swing timers, threat, loot feed | DaylightUI |
| Accept summons, resurrection and invites; refuse duels, guild and party invites; release in battlegrounds | Polestar only |
| Gear upgrades, guides, rare alerts, instance lockouts, alts | Polestar, Glowey's Gear, Daylight Armory |
| Combat timer, pet and seal reminders, buff offers, casts left, kill on sight, ready spells at the cursor; also fast looting, a repair reminder, an XP bar, graphics presets, a note after an instance reset | Glowey's Essentials |
| Dungeon preparation, consumables, party buffs | Field Kit |
| Session loot, gold in an hour, enchant and crafting plans, loot rolls | HALO |
| Clean up quest items | QuestSweep |

Glowey's Essentials is mostly about fighting, but not only.

## The gaps

"Game" says whether the client allows it: **yes** (the call is in Blizzard's docs), **test** (a call the docs do not list, or a limit we have to see).

| Idea | From | Game | Notes |
| --- | --- | --- | --- |
| Macros that keep themselves up to date: best food, potion, bandage, a focus macro | Naowh | test | Out of a fight only. Nothing found in the DaylightUI family writes macros |
| Riding set: put on an equipment set when you mount, and the old one when you get off | Naowh | yes | `C_EquipmentSet.UseEquipmentSet`, never in a fight. Daylight Armory changes sets with the spec, not with the mount |
| Stand up, get off the mount or leave a form when an action fails because of it | ours | test | `Dismount` is documented. Leaving a form in a fight is likely blocked. The second press does the action, not the first |
| Take off costumes and other unwanted transformations | Leatrix | test | `C_UnitAuras.CancelAuraByInstanceID` has limits on units; not in a fight |
| Mute single sounds: mounts, pets, fizzles, emotes while resting | Leatrix | test | `MuteSoundFile` is not in the docs. We need our own list of sound numbers |
| Weather, screen glow and death effect as switches | Leatrix | test | Console variables. Glowey's presets change some graphics settings |
| Battleground queue: time left to accept, with a sound | ours | test | `UPDATE_BATTLEFIELD_STATUS` is there; the call for the time left is not in the docs |
| Invite who whispers a word, with a list of who may | Leatrix | yes | `C_PartyInfo.InviteUnit`. LFG Filters recruits by whisper, but for its group finder |
| Trade log: what you gave and got, with whom | ours | test | The names of players stay on the computer |
| Picture at each level | ours | yes | `Screenshot` |
| Copy any text or a Wowhead link under the mouse | both | test | DaylightUI has the link in quest menus only |
| Accept shared and escort quests | Leatrix | test | `QUEST_ACCEPT_CONFIRM` is there; the call to answer it is not in the docs |
| Block friend requests | Leatrix | test | The call is not in the docs |
| Notes on players | ours | yes | Shown in the tooltip. Nearby: kill on sight in Glowey's |
| Fade the world map while you walk | Leatrix | test | |
| Attunement and key chains, a reputation planner, a list for each week | Naowh | yes | Much data to collect and keep right. An AddOn of its own size |
| Paladin blessings shared out in a group | Naowh | test | Needs the others to have it too |

## Proposal

**One AddOn of small helpers, each off until switched on**, as a plugin for DaylightUI with its options pages. First version, eight helpers: macros, riding set, stand up and dismount, costumes, muted sounds, queue timer, invite by whisper, trade log. The picture at each level is small enough to add.

- Left out: everything in the first table. Each helper asks at login whether another AddOn does the same, and stands aside.
- Later, or never: attunements and reputations. They need data that has to be right, and guides have much of it.
- First step: a test in the game of every "test" row, before any page is built.
- Names to think about: Sundry, Pocketknife, Odds and Ends. Not checked against CurseForge.

## Decided and open

- **Polestar counts as covered** (owner, 2026-12-29, [ADR-0145](../decisions/ADR-0145-the-helpers-addon-repeats-nothing.md)): its social switches (summons, duels, invites) stay out.
- Open: a name.
