# ADR-0152: One optional pack, for the circles of the talent trees

- **Status:** Accepted; amended by [ADR-0161](ADR-0161-the-pack-as-built-and-circles-that-follow-the-talents.md) and [ADR-0171](ADR-0171-every-circle-is-seen-to-turn.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (a circle for each talent tree, art as separate downloads if it is large, a page that explains and links); agent (what is large enough, what moves, how a pack works; reversible, open to the owner's veto)
- **Related:** [research note 40](../research/40-media-packs-and-tooltips.md), [the plan](../plan/lustre-packs.md), [the 27 circles](../plan/lustre-spec-circles.md), [ADR-0135](ADR-0135-lustre-ships-open-licensed-fonts.md), [ADR-0141](ADR-0141-realistic-looks-for-the-info-bar.md)

## Context

The owner wants three circles for each class, one for each talent tree, and asked whether the art should then be separate downloads. Lustre is 15.7 MiB on disk and 10.4 MiB as a zip. Seventeen new circles add about 2.1 MiB to both.

Size alone does not call for a split. A picture that is not shown takes no memory, and DaylightUI itself takes about 80 MB on disk. Each pack costs the player a second install, and us a release, two store pages and two versions that have to fit together.

What speaks for one pack is that these circles are extra: a player sees the three of their own class. They also load late without harm, and they are the part that will grow.

## Decision

- **We will make one pack, `LustreCircles`, titled "Lustre Circles".** It holds the seventeen new circles and nothing else.
- **Nothing that exists moves.** The twelve circles, the Info Bar's looks, the fonts, the bar textures and the scenes stay in Lustre. It works alone, and every saved choice keeps working.
- **The rule for another pack:** new optional art of one kind that passes 2 MiB, and that can load after login. The Info Bar's looks are at 1.65 MiB. Fonts and bar textures cannot be a pack of this kind, because DaylightUI needs them at login and saves their names.
- **The pack is data.** It loads on demand, depends on Lustre and runs no code of its own beyond its list. Lustre loads it when a circle of it is picked or its page opens, never in combat.
- **Lustre reads the pack's list with `C_AddOns.GetAddOnLocalTable`**, so no global name is added. If the game refuses that, the pack has one global, `LustreCirclesPack`. The list carries `api = 1`.
- **Without the pack the page says so** and shows the link in a box, selected, to copy. We will not call `LaunchURL`, because nothing shows that AddOns may.
- **A saved circle of a missing pack is kept.** Until the pack is back, the first circle of the class in Lustre shows, and the page says why.

## Consequences

- A player with Lustre alone sees no change, and downloads nothing more.
- The build, the release and the checks get a fourth AddOn. A new circle releases the pack alone, unless what draws it changes.
- After installing the pack the player has to restart the game. The page says that too.
- If the probe of the table call fails, `.luacheckrc` gets one global.

## Alternatives considered

- **Everything in Lustre:** the simplest, and honest at this size. It lost because the owner wants the choice, and because the circles are what grows.
- **A pack for each kind of art:** circles, looks, fonts, textures. Four more installs to save megabytes on disk, and fonts would break text that players have set.
- **All circles in the pack:** Lustre alone would lose a feature it has, and saved choices with it.
- **A required pack:** the stores would install it by themselves, and then it saves nothing.
