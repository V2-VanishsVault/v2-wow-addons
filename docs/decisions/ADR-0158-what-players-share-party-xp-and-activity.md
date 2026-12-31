# ADR-0158: Party XP and Activity share through one channel, and what each may send

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (both items, what they show); agent for the details below (reversible, open to the owner's veto)
- **Related:** [Info Bar plan](../plan/info-bar.md), [ADR-0137](ADR-0137-how-the-info-bar-is-laid-out.md), [ADR-0140](ADR-0140-helper-addons-fill-what-the-game-does-not-tell.md) (other AddOns as sources), [ADR-0117](ADR-0117-errors-always-reach-the-error-handler.md)

## Context

The game tells little about other players: their level, but perhaps not their XP, and nothing about their quests or loot. AddOns can send each other hidden messages. The game limits how many, and takes none in dungeons, raids, boss fights and PvP matches.

## Decision

1. **One channel**, `InfoBar/Share.lua`, with the prefix `LustreShare` and a version in each message. Three messages at once, then one a second. It takes messages from the group and the guild only, never whispers, and every field is checked before use.
2. **The switch is asked again right before a message goes out.** DaylightUI tells plugins of a changed setting only after a fight, so a message in the queue could otherwise leave after the player turned sharing off.
3. **Party XP** shows, for each member, the first of these that is there: the game's number, what Lustre sent, what Polestar sent, else "XP not shared". The row names the source. Numbers older than ten minutes are gray.
4. **Party XP shares from the start**, but only while the item stands on a shown bar, only level and XP, and only with the group. The first time it really shares, one line in the chat says so and where to turn it off, once per account. The owner may still turn this default around.
5. **Polestar is only listened to.** `InfoBar/PolestarXP.lua` is the one file that knows its message. If Polestar changes it, the row says "XP not shared".
6. **Activity shares nothing until the player turns it on.** Then the whole guild gets rare loot, rare crafts, bosses, cleared dungeons and the number of quests finished that day, each with a switch. Never which quests. The page names every field that is sent.
7. **What was done while a switch was off is not kept**, so it cannot be sent later. What waits belongs to one guild and is dropped in another.
8. **Nothing is said for the player.** The "Say grats" card is off at first and sends one message for one click.
9. **History** is in a saved variable of its own, `LustreActivityDB`: 300 entries and 30 days for each guild and for the friends. The first reading of a guild makes no entries, and somebody has left only when they are still missing in a second reading.

## Consequences

- Members without Lustre show only what the game tells: levels, joins, leaves and, if Forever has them, guild news and achievements.
- A changed client can claim loot it never had. The answer is to mute that person.
- Whether Forever fills the guild news, and whether it tells members' XP, is known only after a test in the game.
