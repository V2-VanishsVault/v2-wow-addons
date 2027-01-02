# The Overview pages

What the Overview pages in the game and the store texts are made of (ADR-0128). Nothing here goes into an AddOn's package.

| File | What it is |
| --- | --- |
| `overview.json` | The words, one entry per AddOn. `features` are for the store page, `welcome.stops` for the tour and the Overview page. `best` marks the eight or fewer stops of the short tour |
| `View.lua`, `Page.lua` | The shared Lua. `scripts/overview.ts` copies it into each `Overview.lua` |
| `Welcome.lua`, `WelcomeKit.lua` | The start window, the card of the tour, the news and the overlaps (ADR-0198, ADR-0221). `bun run welcome:build` copies them into each AddOn's `Welcome/`, writes the words, and raises the number in `welcome-version.json` when the text of the window changed |
| `news.json` | The news of each release, oldest first: `number`, `version`, `features`, or `quiet` with a reason |
| `pictures.json` | Which part of a screenshot in `raw/` is a picture of a store page, and what is made unreadable in it. `raw/` is never committed. Cut with `bun scripts/welcome.ts cut <name>`, look for names, set `looked` to true |
| `art/*.webp` | The mascot, one pose per AddOn |
| `pictures/` | Screenshots for the store pages, once there are any. None goes into an AddOn |

## The mascot

He is the owner's own character: black hooded jacket, blue headband, sash and belt, two sword handles on his back, and **blue eyes**.

The first three pictures (`mascot-jeweler`, `mascot-pathfinder`, `mascot-lightning-bugs`) were made on 2026-12-28 with an online AI image tool (Seedream 5.5, 2048 x 2048, clear background) from a sheet of three of the owner's poses: learn, browse and welcome. For each, one of three results was chosen (the lightning bug one by the owner, for his slightly worried look). We cut off the empty border and made them 1100 pixels tall. The lightning bug one also fades out at the lower edge, where his legs end. The tool gives another picture each time, so these files are the source.

The texts they were made with, each after a paragraph that asks for the exact character of the sheet with bright blue eyes, never brown. For the jeweler:

> He is a master jeweler standing behind a sturdy dark wooden workbench, seen from the front, from the waist up above the bench. In one raised hand he holds a large brilliant-cut diamond between thumb and forefinger, up near his face, sparkling with bright white and icy blue light. Over one eye he wears a jeweler's loupe: a short, thick, black cylindrical eyepiece like a chunky monocle, held in the eye socket, pointed at the diamond. His other eye is wide open, clearly visible and bright blue. His other hand rests on the bench holding small steel jeweler's tweezers. On the workbench: a small stack of gold, silver and copper ingots, a few large cut gems, a small jeweler's hammer, fine pliers and a needle file. Clean cutout on a fully transparent background.

And for the lightning bugs:

> He stands facing us, seen from the knees up, and holds out one open hand, palm up, in front of his chest. On his palm sits one large, friendly cartoon lightning bug (firefly): a rounded dark brown beetle body with small orange-red shoulder shield, two short antennae, six little legs, small wings, and a big round tail that glows bright warm yellow-green. Its light shines warmly on his fingers, mask and the edge of his hood. He looks down at it with wide, delighted, gentle bright blue eyes, eyebrows raised in wonder. His other hand is raised a little, open, as if careful not to scare it. Around him fly eight to ten smaller lightning bugs of the same kind, wings out, each with a glowing yellow-green tail and a small soft halo. Clean cutout on a fully transparent background.

And for the pathfinder:

> Keep the left pose of the sheet (learn): he sits cross-legged on the ground, facing us, holding an open old parchment scroll with dark wooden rollers in both hands, the parchment softly glowing gold. The scroll is magic and shows him where to go. A dotted path of small round glowing golden dots rises off the parchment and floats up through the air in one clear, graceful S-curve toward the upper right beside his head. At the end of the path floats one large navigation arrow: a thick, beveled, polished golden chevron arrowhead with a notched tail and a round bright blue gem set in its middle, tilted in 3D, pointing onward along the path. He looks up from the scroll at the arrow with curious, delighted bright blue eyes. Clean cutout on a fully transparent background.

And for Sundry's pouch (`mascot-pouch`, 2027-01-01, the same tool and sheet, one of three results, approved by the owner):

> He kneels on the ground facing us, whole body visible, and happily unpacks a small, round, well-worn brown leather pouch bag with a drawstring cord, which stands wide open on the ground right in front of him. One hand holds the rim of the bag open. With his other hand he has just pulled out a small round glass potion bottle with glowing red liquid and a cork, and holds it up beside his face. He looks at the bottle with a pleased, curious look, eyebrows raised, both bright blue eyes wide open and clearly visible. Out of the top of the bag peek odd, useful things: a rolled white linen bandage, a small brass spyglass, a rolled parchment with a blue ribbon. On the ground around the bag, neatly laid out, compact and not hiding him: a round loaf of bread, a red apple, a small stack of gold coins, a small brass hand bell, and a little old-fashioned wooden box camera with a brass lens. Clean cutout on a fully transparent background.

After a change of the art run `bun scripts/overview.ts mascot`, then `bun run overview:build`.
