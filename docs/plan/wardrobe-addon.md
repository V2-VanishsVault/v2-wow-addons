# A later AddOn for the wardrobe

Owner, 2027-01-01: an AddOn of its own will look after what you wear. Nothing is decided yet, not its name, not what it holds, not when. It is not in the first release.

One part has a design and was built once: the riding set. It was in Sundry until [ADR-0222](../decisions/ADR-0222-the-riding-set-leaves-sundry.md). Its code and its tests are in the git history: `git show c23359f:addons/Sundry/Riding.lua` and `git show c23359f:tests/Sundry/riding_spec.lua`. It was never seen in the game.

## Before it is planned

- What DaylightUI and DaylightArmory already do with equipment sets ([ADR-0145](../decisions/ADR-0145-the-helpers-addon-repeats-nothing.md)). `DaylightUI/Character/Sets.lua` puts a set on by click. DaylightArmory saves gear by itself. In the search of 2026-12-31 nothing had a set that follows the mount.
- The answer of the probe `gear-mount` ([tools/probe/README.md](../../tools/probe/README.md)): whether gear changes without a click as you mount.

## The riding set

### Settings

**Card "Riding set"**, switch `riding`, off. Line: "Puts on one of your equipment sets when you mount, and your own gear again when you dismount."

| Key | Row | Default | Words |
| --- | --- | --- | --- |
| per character `ridingSet` | dropdown | none | "Set to ride in". With no sets: "Make a set in the character window first" |
| `ridingNotInside` | switch | on | "Not in dungeons and battlegrounds" |
| | text | | "If you are attacked while you ride, you fight in your riding gear. Gear cannot change in a fight." |

With `DaylightArmory` loaded and its own `autoSave` on, one more line: "Daylight Armory saves the gear you wear when you change your talents. Dismount first."

### How it works

**Source:** `C_EquipmentSet.UseEquipmentSet(id)`, `GetEquipmentSetIDs`, `GetEquipmentSetInfo`, `C_Item.EquipItemByName(item, slot)`, and the events `PLAYER_MOUNT_DISPLAY_CHANGED` and `EQUIPMENT_SWAP_FINISHED`. Blizzard's own `EquipmentManager_EquipSet` (`EquipmentManager.lua:259`) first asks for locked items and a running cast. We ask the same.

1. Mounted (`IsMounted()` and not `UnitOnTaxi("player")`): wait 0.3 seconds and look again, so a quick dismount does nothing.
2. Note the gear in slots 1 to 19 with `GetInventoryItemLink`. Save the note per character. So a `/reload` or a logout on the mount does not lose it.
3. Put the set on. When `EQUIPMENT_SWAP_FINISHED` comes, compare. Keep only the slots that changed.
4. Dismounted: put those pieces back, each into its slot. Then drop the note. A second "normal" set would be worse: it would bring back old gear after an upgrade.
5. If the player changed one of those slots while riding, that slot is left alone.
6. In a fight: wait for `PLAYER_REGEN_ENABLED`, then do what fits the state at that moment.
7. A piece is gone or the bags are full: one line in the chat, and the note is dropped.

We never call `C_EquipmentSet.GetItemLocations`. DaylightUI notes that it crashed the client (`Sets.lua`, near line 108).
