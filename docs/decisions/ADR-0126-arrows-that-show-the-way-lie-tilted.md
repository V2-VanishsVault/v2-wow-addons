# ADR-0126: Arrows that show the way lie tilted, and three more guides

- **Status:** Accepted; the raised inset is amended by [ADR-0170](ADR-0170-gems-set-into-the-tilted-arrow.md)
- **Date:** 2026-12-28
- **Decided by:** Owner (seen from the side, a domed body, a raised inset, Zygor's arrow too); agent (drawn live from the flat pictures, tilted as the default, Guidelime and Azeroth Pilot Reloaded, how each is read; reversible)
- **Related:** adds to [ADR-0113](ADR-0113-arrows-in-lustre.md); [research 31](../research/31-navigation-arrows.md)

## Context

Lustre's arrows are drawn from above. The owner showed Zygor's arrow, which lies in the scene and is seen from the side, and asked for that look for every arrow that shows the way: "It feels more natural". Most guide AddOns already draw theirs so; DaylightUI's quest arrow is seen from above. The owner expected a second set with several images for each style.

After the first drawing, a flat plate with an edge, the owner asked for more: the arrows are drawn domed, so the body has to rise, and the insets have to stand up too.

## Decision

- **The game draws the tilt, from the pictures we have** (`ArrowTilt.lua`). No new pictures. All sets, shapes and colors work, and the arrow turns smoothly instead of in steps.
- **The body** is cut in four facets that meet in a peak under the inset. Each facet is a flat plane, so four corners moved with `SetVertexOffset` show it exactly. The game splits a texture in two triangles; a facet that is not flat would show a crease between them.
- **The edge** is the same picture several times, each a step higher, in less than half the brightness. All the black outlines lie under it, so no black line runs between edge and face.
- **The inset** is a stone on top, with an edge and a peak of its own. `tools/lustre-arrows/tilt.ts gems` finds where it lies in each drawing.
- **The light stays where it is.** The facets get brighter and darker as the arrow turns, never brighter than the picked color.
- **View** on the Arrows page: Tilted (the default) or From above, for all arrows or one. The player's own arrow on the maps is always seen from above, as the map is.
- **A secret angle** cannot be tilted: it needs a sine, and `SetVertexOffset` takes no secrets. The arrow is then seen from above.
- **Three more arrows:** Zygor's, Guidelime's and Azeroth Pilot Reloaded's. All start off and say that they are not tested.
- **Zygor's frame is protected in a fight.** We only change the alpha of the plain frame in it that holds the picture. Zygor's other signs stay.
- **Guidelime and Azeroth Pilot Reloaded** show one of 64 or 108 small pictures and keep the angle to themselves. We read it back from the part of the sheet they show, and glide from one step to the next.
- **Hooks that stay.** `hooksecurefunc` cannot be taken away. Zygor's `ShowTraveling` and the `SetVertexColor` of the other two pictures get one when their switch is first turned on. While the switch is off it looks at one value and does nothing. This is the one exception to "off means off" for arrows.

## Internals we use

Read on 2026-12-28 in the installed AddOns.

| What | Where | What we do with it |
| --- | --- | --- |
| The global `ZygorGuidesViewer`, and in it `Pointer.ArrowFrame`, a new one for each arrow skin | Zygor Guides, `ZygorGuidesViewer.lua:20`, `Pointer.lua:1481`, `Arrows/Arrows.lua:11` | Ours is a child of it. Looked at again every two seconds |
| `ShowTraveling(elapsed, angle, distance)`, the angle in radians to the left | `Arrows/ArrowSkin.lua:44`, called at `Pointer.lua:3231`, the angle from `:3203` | Hooked for the angle |
| `ArrowFrame.arrow`, hidden while another sign shows | `Arrows/ArrowSkin.lua:87` to `:94` | Alpha 0; ours shows only while it is shown |
| `db.profile.arrowshow` | `Pointer.lua:1532` | A line on the page |
| The global `GuidelimeArrow` with `texture`, made at its first use | Guidelime, `Map.lua:249` | Looked for every two seconds until it is there |
| Its two sheets, 8 x 8 to the right and 9 x 12 to the left, rounded down | `Map.lua:520` to `:535` | The angle |
| The global `APR_Arrow` with `arrow`, 9 x 12 to the left, rounded to the nearest | Azeroth Pilot Reloaded, in `APR-Core/features/navigation/`: `Arrow.lua:61`, `arrow/ArrowGuidance.lua:260` | The angle |

## Consequences

- A tilted arrow is 64 textures instead of 3, and each turn moves their corners. That is little work for the few arrows on screen. An arrow that stands still costs nothing.
- There is no real perspective: the far end is as wide as the near one. It does not show at the size of an arrow.
- The drawings keep the light painted into them, which turns with the arrow. The light on the facets does not.
- Not seen in the game yet: whether the facets meet without a line at every size, and the three new arrows.
- Zygor colors its arrow by direction and distance. Ours keeps the picked color, as with Polestar.

## Alternatives considered

- **Several images for each style,** as the owner first thought. Real perspective and a true dome, but 21 drawings times 30 or more directions is several MiB, the arrow turns in steps, and every new shape has to be drawn again. It stays the way out if the facets do not hold up in the game.
- **A flat plate with a thick edge.** Drawn and shown first; the owner found it too flat.
- **A 3D model.** The game only shows models that it ships.
