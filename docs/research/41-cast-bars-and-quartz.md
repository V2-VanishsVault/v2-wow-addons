# Cast bars: Quartz, DaylightUI and what Forever tells

Research note 41. Status: desk research, 2026-12-30. The owner asked which features of Quartz Lustre can add to DaylightUI's cast bar. Read: the public pages of [Quartz](https://www.curseforge.com/wow/addons/quartz), [Quartz Redux](https://www.curseforge.com/wow/addons/quartz-midnight), [Quartz Rank](https://www.curseforge.com/wow/addons/quartz-rank) and [Quartz: Power Bar](https://www.curseforge.com/wow/addons/quartz-power-bar) (not their code), the installed DaylightUI 3.5.2, and Blizzard's API docs for Forever (build 1.60.1.71427). Nothing was run in the game. The plan: [cast-bar.md](../plan/cast-bar.md).

**Licenses:** Quartz and Quartz Redux are GPLv2, the Power Bar is GPLv3, Quartz Rank says All Rights Reserved on CurseForge. Ideas only: no code, art or text of them may go into Lustre.

## Each feature

| Feature | DaylightUI has it | Can Lustre add it | Why |
| --- | --- | --- | --- |
| Spell rank on your cast bar | No. It only uses ranks for its action bars, spell colors and tick counts. | Yes | Your own spell ID is plain in and out of combat, and C_Spell.GetSpellSubtext has no secret-result flag. Other units' spell IDs can be secret, so this is for your own bar only. |
| Your cast's target name | Only on target and focus bars and nameplates, not on yours. | Yes, with limits | The name comes with UNIT_SPELLCAST_SENT but may be secret. It can be displayed, but not compared, shortened or stripped of a realm name. |
| Who interrupted you | Yes for target, focus, party and nameplates. Your own bar says only 'Interrupted'. | Yes, with limits | For your own cast the interrupter's ID is plain. A creature's name can be secret, so it is display only. Moving or canceling should name nobody. |
| Latency | Yes, the zone and its color; off by default. I found no number. | Yes, with limits | A second zone would be a duplicate. Only the small number is missing. |
| Spell queue mark | No. Its zone shows network delay only. | Needs a probe | C_Spell.GetSpellQueueWindow is documented without a secret flag, and your cast times are plain. What it returns on Forever is not known. |
| Global cooldown bar | Partly: 'Show instant casts' runs the bar itself for instants; off by default. Lustre's cursor ring also shows the global cooldown. | Yes, with limits | The client can run a bar from a duration object without us reading secret times. It overlaps with two existing options, so it is a nice extra, not a gap. |
| Out of range | Not on the cast bar. It fades unit frames by range, and the swing timer shows reach. | Needs a probe | The range answer has no secret flag in the docs, but whom you cast at may be unknown. Original Quartz turned its version off for that reason; the fork kept its own. |
| Pet cast bar | No. It even hides the game's own while its player cast bar is on. | Yes | Pet casts are documented as readable like yours, and this fills a real hole. |
| Channel ticks | Yes, for the common channels at every rank; off by default. | No | It would be a duplicate. |
| Merged crafting bar | Yes, automatically. | No | It would be a duplicate. |
| Swing timer | Yes, on by default, also inside the cast bar, with queued attacks and an Auto Shot cue. | No | DaylightUI's covers this and goes further. Quartz's own has an open Forever bug, according to the first report. |
| Target and focus bars, and the uninterruptible look | Yes, with a locked color, cast target, interrupt colors, ready mark and interrupter. | No | It would be a duplicate. Other units' cast times and spell IDs are secret, so rank, ticks or latency cannot be added there. |
| Bars for nearby enemies | Yes in another form: cast bars on nameplates, with cast target and important-cast glow. | No | Nameplates already show this where the enemy stands. A separate list is a feature of its own and would show each cast twice. |
| Buff and debuff bars | As icons with time left. I found no bar form. | Needs a probe | In a fight, buff data is secret, so an AddOn cannot sort or filter it. Both Quartz versions had to move to Blizzard's aura container. |
| Breath, fatigue and other game timers | Yes for those four. I found no bars for party invite or resurrect timeouts, but did not search everything. | No | The useful ones exist. |
| Own named timers | Not checked thoroughly. | Yes, with limits | Easy, as it needs no game data, but it has little to do with a cast bar. |
| Flight progress | Yes, as a banner with destination, route and time left. It needs no other AddOn. | No | DaylightUI's is more complete. |
| Power bar at the cast bar | Yes: a power bar that can stand on its own, combo points, druid form bars, and a personal display with health, power and combo points under your character. It also previews a spell's mana cost, and offers a five-second-rule sweep that is off by default. | No | Most of the add-on's resources belong to later expansions. What matters on Forever is already there. Mana left as a number after a cast is not possible, because current mana is secret. |
| Look and text options | Yes, nearly all. Exception: the spell icon never shows between the frames. | Yes, with limits | Only the icon for the middle position is a gap. |

## How DaylightUI places the bar between the frames

- The setting is `playerCastbar.at` of the UnitFrames module: below (default), above, middle, free.
- `CB.Layout` calls `CB.Middle`, which ties the bar's top corners to the top corners of the player and target frames. So today is "top". The ends lean like the frame, with a gap of 6.
- The bar is a plain frame, not a protected one. DaylightUI still lays it out only outside combat.
- The slider "Your cast bar up / down" is added to the place. At default sizes -16 lines the bottoms up, but it does not follow a later change of size.
- `CB.Middle` and `CB.EdgeInset` are internals. No public call places a cast bar, and plugins cannot add rows to DaylightUI's own pages.
- The spell icon never shows between the frames, even when it is switched on.
- The latency zone, channel ticks and instant casts exist, but are off at first.

## Not known

- The exact rank text on Forever in each language, and whether every rank has one.
- When the target name of your own cast is secret, and whether the game gives one for self and mouseover casts.
- What C_Spell.GetSpellQueueWindow returns on Forever, and whether range answers stay readable in a fight.
- Whether Blizzard's aura container accepts an AddOn's use for enemies in combat.
- Quartz's code (left closed on purpose), its comments and pictures, and your saved DaylightUI settings. The web pages were read through a summarizing tool, so small details could be off.
- Whether DaylightUI's author would add Top / Bottom himself. That would be sturdier than our hook.
