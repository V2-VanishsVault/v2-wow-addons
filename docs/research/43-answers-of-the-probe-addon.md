# Answers of the probe AddOn

Research note 43. Status: measured in the game by the owner on 2026-12-31, with [Lustre Probe](../../tools/probe/README.md). Client 1.60.1, build 71619; DaylightUI 3.5.3; 91 AddOns loaded. Our copy of Blizzard's API docs is of build 71427. Group 1, the quick checks, is complete. Groups 2 to 6 are open.

| Question | Answer | What follows |
| --- | --- | --- |
| Is waiting for a missing AddOn quiet? | Yes: `IsAddOnLoaded`, `ContinueOnAddOnLoaded` and `DoesAddOnExist` raise nothing | The example for `LustreAPI` stays as it is |
| Does `xpcall` hand values on, and is the author's file in the stack? | Yes, both | Errors in items of others name their AddOn |
| What do LibDataBroker objects hold? | 25 objects. 21 are launchers, mostly without a text. 4 are data sources with a real text, one of them Lightning Bug's | Only data sources with a text are worth offering |
| Looks as text | 5,340 letters there and back in 1.5 ms, whole. Damaged Base64 raises nothing; damaged compression and CBOR raise an error | `Presets/Text.lua` catches both and tells the player |
| Does the game name who made a global? | Yes, `issecurevariable` gives the AddOn's folder. 50,812 names listed in 15 ms; 5,000 asked in 8 ms, so about 77 ms for all | Lightning Bug's Globals page as planned, in slices |
| Reading all settings (CVars) | 1,868 listed in 5 ms, 1,761 read in 9 ms, none secret, no error | The CVars page as planned |
| What does the profiler cost? | It is on. All 91 AddOns in 0.02 ms, the top 20 in 0.03 ms. Counting the **memory** takes 174 ms | Times can be read often. Memory is a visible hitch: only when the player presses a button, never by itself and never in a fight |
| Does the game stand you up and dismount you? | Yes: `autoStand`, `autoDismount` and `autoUnshift` are on from the start | No helper for that in Sundry |
| Names of food, potion and bandage spells | The samples are right: Food, Drink, Healing Potion, Restore Mana, First Aid, Well Fed. Potions and bandages in the bags were known by them. Items 118 and 2455, not in the bags, had no spell yet | The macros work as planned. Sundry asks the game for those two items and waits |
| Calls for helpers | All there. `C_PartyInfo.CanInvite` is true out of a group. `ERR_TRADE_COMPLETE` is "Trade complete." | Trade log and macros as built |
