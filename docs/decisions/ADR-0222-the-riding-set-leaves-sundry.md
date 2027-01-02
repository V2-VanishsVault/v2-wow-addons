# ADR-0222: The riding set leaves Sundry, and Sundry gets its own mascot

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (that the riding set goes, and that Sundry has a picture of its own), agent (the pose, the page's new name; reversible)
- **Related:** changes [ADR-0183](ADR-0183-the-helpers-addon-is-sundry.md) and [ADR-0194](ADR-0194-sundry-as-built.md); [ADR-0128](ADR-0128-an-overview-page-with-the-mascot.md), [the plan](../plan/helpers-addon.md), [the later AddOn](../plan/wardrobe-addon.md)

## Context

Sundry had a helper that put a set of gear on when you mount. The owner wants an AddOn of its own later for the wardrobe, and the riding set belongs there. Sundry's Overview page also still showed Lustre's jeweler, a stand-in since ADR-0194.

## Decision

- **The riding set is out of Sundry:** its file, its spec, its words, its picture on the shot list and the test rows 912 to 917. Nothing of it was released.
- **Its design is kept** in [wardrobe-addon.md](../plan/wardrobe-addon.md), which also names the commit that still has the code.
- **The page "Bags and gear" is now "Bags".** Its id stays `bags`, so links to it still work.
- **Old values stay unread** in the profile and in `SundryCharDB`. Only someone who tried an early version has them, and they do nothing.
- **Sundry's mascot** kneels and unpacks a leather pouch full of odd, useful things: `tools/overview/art/mascot-pouch.webp`. The pouch is also Sundry's icon. The potion, the bread, the bandage, the coins and the camera stand for the macros, the trade log and the level pictures.

## Consequences

- Sundry changes no gear any more, so it no longer looks at DaylightArmory.
- Somebody who updates while mounted in a riding set must put their own gear back by hand. So: get off the mount before the update.

## Alternatives considered

- **Keep it until the new AddOn exists.** Players would then have to move a setting from one AddOn to the other.
