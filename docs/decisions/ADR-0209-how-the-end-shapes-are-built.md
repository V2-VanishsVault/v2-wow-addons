# ADR-0209: How the end shapes of frames and cast bars are built

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the shapes), agent (how)
- **Related:** adds to [ADR-0193](ADR-0193-an-end-for-each-side.md); [the plan](../plan/unit-shapes.md), build steps 2 to 5 and 7

## Context

The owner looked for the new ends and found none: only their outlines and pictures were drawn, and nothing of them was in the AddOn. The plan gives DaylightUI's own masks another picture. A mask is a picture that hides what lies past a line. Whether the game shows a new picture on a mask that exists was probe 1, and the build began before it had an answer.

On 2027-01-01 the owner ran the probe: **the end became round.** So the game does show a new picture on DaylightUI's masks. The health and power bars looked squeezed. By our reading that comes only from the test picture: it is a whole circle, clear at its sides. Our pictures are solid there.

## Decision

- **We keep DaylightUI's masks and change their picture,** after each of its layouts.
- **One function, `maskOf` in `Shapes/Shapes.lua`, says which mask gets our picture.** If a later version of the game refuses, only this place changes.
- **With no end picked there is nothing:** no hook, no held setting, no cost. If a part of DaylightUI that we need is missing, nothing is hooked and the page says so. An error is reported once and everything goes back.
- **The player's own change wins.** When they change a frame's ends on DaylightUI's page, our hold is dropped for that frame until they pick a shape again. Another plugin's hold is left alone too.
- **Cast bars with a border of their own** get the shapes. Between the frames, a bar next to a shape stands 6 from both frames and does not lean. `CastBar.lua` owns the one change to DaylightUI's function for that place and asks the shapes first.
- **Shapes are not part of a saved look.** The form of the frames stays the player's, like their size.

## Consequences

- 176 small pictures (171 KB) ship in `Textures/shapes/`.
- We lean on more of DaylightUI's internals. `DUI.ShellGlow.Layout`, for the thin line of the Neon glow, is optional: without it only that line is not trimmed.
- **Step 6 is open:** Lustre's own border styles, weather and festive decorations still follow a straight line. Until then the shapes are best judged with DaylightUI's own border, and the page says so.
- Nameplates and raid frames have no shapes. The click area of a frame stays a rectangle.
- Only the probe was seen in the game. The shapes themselves, full-height bars among them, wait for the owner's test.

## Alternatives considered

- **Masks of our own in place of DaylightUI's.** It was the second way, had the probe failed. It is more work at every layout, and is not needed.
- **Wait for the probe before building.** The choice sits in one function, so waiting would have saved little.
- **Shapes on nameplates too.** A normal nameplate has no border masks to change, and 20 to 40 plates can show at once. Left out for now.
