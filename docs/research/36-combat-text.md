# Combat text: icons and new animations

Research note 36. Status: desk research, 2026-12-29. Checked against Blizzard's generated docs and UI source, build 1.60.1.71427, and the installed DaylightUI 3.5 (API 1.33). Nothing in this note was run in the game.

Tags: **verified (Blizzard source)**, **prior art** (another AddOn's guide or code, read to learn, never copied), **community** (a listing page), **unverified** (an inference to test).

## Summary

- **New animations for critical hits: possible**, for hits on the player and hits the player deals. The game says plainly that a hit was critical, and a hidden number can still be shown and moved.
- **An icon for the player's own damage: possible as a good guess, not as a fact.** The game tells an AddOn which spell the player cast and which school a hit had, but not which spell a hit came from.
- **An icon for what hits the player: only its kind** (weapon, or the school of magic). The enemy's spell is hidden in a fight.
- **Numbers over the mobs' heads are the game's own.** An AddOn can change their font, not add icons or animations. To have those, we show the numbers in lines of our own.

## What the game tells

| Source | Tells | Hidden |
| --- | --- | --- |
| `COMBAT_LOG_EVENT_UNFILTERED` | Nothing: AddOns have no call to read it on Forever ([note 01](01-wow-forever-platform.md)). This was the way in older versions of the game | All. verified (Blizzard source) |
| `COMBAT_TEXT_UPDATE` with `C_CombatText.GetCurrentEventInfo()` | What happens **to the player**: the type (damage, spell damage, heal, critical, dodge and so on) | All values it returns. verified (Blizzard source) |
| `UNIT_COMBAT` for a unit (`target`, `player`, nameplates) | A hit or heal **on that unit**: the action, a flag such as `CRITICAL`, the school | The amount. verified (Blizzard source) |
| `UNIT_SPELLCAST_SUCCEEDED` for the player and the pet | Which spell was cast. A few single spells may be flagged secret | Casts of others, when restricted. verified (Blizzard source) |
| `C_DamageMeter` | Totals for each spell | In a fight ([note 01](01-wow-forever-platform.md)). verified (Blizzard source) |

`UNIT_COMBAT` does not say who dealt the hit. In a group, hits of others on the same target come in too. verified (Blizzard source)

## What DaylightUI does

- Its combat text shows what happens to the player, in three streams, from `COMBAT_TEXT_UPDATE`. It adds the school's color from `UNIT_COMBAT`. prior art
- The numbers the player deals stay the game's own. DaylightUI changes their font and spread. prior art
- **Plugins may paint its lines** (`"combattext"`, since 1.19): the parts `text`, `tick`, `rule` and `flare`, with `kind`, `crit`, `stream` and `school`. So Lustre can add an icon and light to a line with promised calls. How the line moves is DaylightUI's. prior art

## How an icon could be found for the player's own hits

Unverified, all of it:

- A hit of another school than physical, soon after a cast of that school: that spell.
- A hit in the rhythm of a damage-over-time spell on this target: that spell.
- A physical hit with no cast just before: the weapon in hand.
- When two spells fit, or in a group: the icon of the school, not a guess.

## Mik's Scrolling Battle Text on Forever

The [CurseForge page](https://www.curseforge.com/wow/addons/mikscrollingbattletext-forever) (read 2026-12-29) lists icons, critical hits and grouped hits. It also says that naming the exact spell and adding up several hits may be limited, because the game protects some combat data. It is All Rights Reserved: a source of ideas, never of code or art. community

## Open questions

- Does `UNIT_COMBAT` come for each hit of the player on the target, also for damage over time, and in the same frame as the game's number?
- How long after the cast does the hit come, for spells that fly?
- Can the game's own numbers over mobs be switched off alone (which console variable), so that they do not show twice?
- How often is the guess right? A probe in the game for each class the owner plays comes before any design.

## Sources

- `CombatTextDocumentation.lua`, `UnitDocumentation.lua`, `CombatLogDocumentation.lua`, `Blizzard_CombatText/Shared/CombatText.lua`, `Blizzard_FrameXML/Mainline/CombatFeedback.lua` at the pin
- DaylightUI's `API.md` and `CombatText/`, read to learn
