# A circle for each talent tree

27 circles: nine classes with three trees each. All are drawn since 2026-12-30; the owner has not approved the seventeen new ones. The new ones go into a pack ([ADR-0152](../decisions/ADR-0152-one-optional-pack-for-the-circles-of-the-talent-trees.md), [plan](lustre-packs.md)).

## Rules for the art

- **The shape tells the tree, not only the color.** In one gray, at 40 pixels, the three of a class must still differ.
- The build is that of the twelve: drawn by `scripts/circles/`, white masks over slices of color, at most 8 layers and 3 masks, small cuts for small portraits, a "simple" form.
- Something bright goes round in 100 seconds or less, or the circle seems to stand still ([ADR-0171](../decisions/ADR-0171-every-circle-is-seen-to-turn.md)).
- The middle stays clear for the face. Nothing bright lies over eyes and mouth.
- Colors come from V2 families. Where a gradient exists already it is named by its key.
- No sign of the game or of another AddOn. Runes and writing are our own.
- **The existing twelve stay as they are.** The owner approved them as drawn. No art, layer, turn or gradient of them changes.
- The owner sees each new class as a picture and a moving example before its files are pinned.

## The 27

The names of the trees are the classic ones. In the game the text comes from the game.

| Class | Tree | Circle | Gradient |
| --- | --- | --- | --- |
| Mage | Arcane | **Astral**, exists | `circle:violet` when following talents, its own ice blue when picked by hand |
| Mage | Fire | **Pyre**, new. A ring of tongues of flame that lean one way, a coiled salamander as the inner line, sparks that rise. No star and no writing | Gold, pumpkin, scarlet |
| Mage | Frost | **Glacier**, new. A six-armed snow crystal with broken edges, a rim of ice splinters pointing outward, slow falling flakes | Azure, sky, slate |
| Warlock | Affliction | **Fumes**, exists | Its own, purple to forest |
| Warlock | Demonology | **Hex**, exists | Its own, purple to forest |
| Warlock | Destruction | **Cinderfall**, new. A cracked disk of dark stone whose cracks glow, three claws of fire that reach in from the rim, ash | Scarlet, pumpkin, purple at the rim |
| Paladin | Holy | **Oathbound**, exists | Its own, gold |
| Paladin | Protection | **Aegis**, new. Four overlapping shield plates that close to a ring, with rivets and a thin light at each seam | Wheat, gold, slate |
| Paladin | Retribution | **Verdict**, new. Two war hammers crossed behind the rim, a balance as the inner line, rays that strike outward one after the other | Gold, amber, crimson |
| Priest | Discipline | **Concord**, new. Two rings, one light and one dark, linked like a chain, with a feather quill between them | Neutral, sky, violet |
| Priest | Holy | **Vesper**, exists | Its own, gold to pink to violet |
| Priest | Shadow | **Umbra**, new. A black sun: a thick rim whose light is on the outside, thin tendrils that curl inward and withdraw | Violet, purple, almost black |
| Warrior | Arms | **Battle-forged**, exists | Its own, forge |
| Warrior | Fury | **Bloodrage**, new. Two axes that chase each other round the rim, torn slashes as the ring, a beat like a heart | Crimson, strawberry, rose |
| Warrior | Protection | **Bulwark**, new. A round shield seen from the front: a studded iron band, eight bosses, a dented edge. The whole shield turns once in 64 seconds | Slate, cobalt, gold |
| Rogue | Assassination | **Venom and Shadow**, exists | Its own, venom |
| Rogue | Combat | **Riposte**, new. Two curved swords that cross and part, arcs of steel left in the air, a coin edge as the rim | Amber, wheat, scarlet |
| Rogue | Subtlety | **Nightfall**, new. A hood of smoke that opens at the bottom, a crescent of small blades, footprints that fade round the rim | Slate, royal, violet |
| Druid | Balance | **Moonwheel**, new. The phases of the moon round the rim, a sun disk behind them, stars joined by thin lines | Royal, sky, slate |
| Druid | Feral | **Fang and Claw**, new. Three strikes of four claw marks across the ring, a cat's eye at the top, a row of teeth inside | Pumpkin, chestnut, olive |
| Druid | Restoration | **Wildgrove**, exists | Its own, lime to green to gold |
| Hunter | Beast Mastery | **Wild Hunt**, exists | Its own, lime to blue |
| Hunter | Marksmanship | **Deadeye**, new. Thin rings of a target with marks for the distance, one long arrow that crosses the rim, a lens that narrows | Sky, azure, neutral |
| Hunter | Survival | **Snare**, new. A steel trap half open as the rim, tied rope and thorns inside, one glint that runs along the teeth | Olive, chestnut, amber |
| Shaman | Elemental | **Stormcall**, exists | Its own, five elements |
| Shaman | Enhancement | **Windfury**, new. Two maces wrapped in lightning, a spiral of wind with carved knots, short bursts of three | Cobalt, teal, amber |
| Shaman | Restoration | **Tidecaller**, new. A ring of standing water with waves that travel round it, drops that rise, shells on the rim | Turquoise, teal, meadow |

Summoner and Moonscript stay as extra circles for mages. They belong to no tree.

"Dark" colors are for the thick shapes only: a circle draws light over the world, so a line that is nearly black would vanish. Umbra gets its black from the gap between two bright rims.

## Following the talents

- A switch for the player's own portrait: **"Follow my talents"**, off at the start. Key `circles.followTalents`. On, the circle is that of the tree with the most points.
- A tie or no points: the circle the player picked, or the first of the class.
- The player's pick is not overwritten. It comes back when the switch goes off.
- A gradient the player picked wins over the table above.
- Calls, in this order: `C_ClassTalents.GetActiveConfigID`, `C_Traits.GetConfigInfo`, `C_Traits.GetGroupDisplayInfoByTreeID`, `C_Traits.GetGroupCurrencyInfo`. Each may return nothing. It is read again after `TRAIT_CONFIG_UPDATED` and `PLAYER_TALENT_UPDATE`, together, and out of combat only.
- The tree is known by its place, `orderIndex`, not by its name, because the name is in the player's language. A probe has to confirm the order for each class first. Until it has, the switch is not shown.
- **Other players keep one circle for each class,** as today. DaylightUI has no public call for their tree, and asking the game ourselves would compete with its own requests.
- Without the pack, the switch works for the ten trees whose circle is in Lustre. For the others the page names the circle and the pack.

## On the page

The circles of a class stand in one row, with the name of the tree under each. Extra circles and those of other classes follow as today.

## Size

| | Files | On disk |
| --- | --- | --- |
| One new circle | about 16 | about 125 KiB |
| Seventeen | about 270 | about 2.1 MiB |
| Limit of the pack | | 2.5 MiB |

One circle may take 160 KiB. In memory only the one shown counts, plus those of the page while it is open.

## Order

| Step | What | Files |
| --- | --- | --- |
| 1 | Probe of the trees on each class | None |
| 2 | Pyre and Glacier, and Cinderfall. The mage is the owner's own example | `scripts/circles/` with a new `elemental-kit.ts`, `addons/LustreCircles/` |
| 3 | "Follow my talents" | New `TalentTree.lua`, `Circles.lua`, `Core/Plugin.lua`, `PortraitPage.lua`, `tests/Lustre/talent_tree_spec.lua` |
| 4 | Bloodrage, Bulwark, Riposte, Nightfall | `martial-kit.ts` |
| 5 | Aegis, Verdict, Concord, Umbra | `holy-kit.ts`; Umbra with the smoke of `warlock-kit.ts` |
| 6 | Moonwheel, Fang and Claw, Deadeye, Snare, Windfury, Tidecaller | `wild-kit.ts` |

Each step ends with a sheet of the new circles at 200, 80 and 40 pixels for the owner, in color and in gray. `approved_circles.txt` gets an entry only after the owner's yes.
