# ADR-0147: A border is as wide as its box allows, with a width for each place, and action buttons get one

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (thinner borders on small icons, a width for each place, borders on action buttons in every shape); agent (the rule, the limits, how it is done; reversible, open to the owner's veto)
- **Related:** supersedes "No thickness per place" in [ADR-0127](ADR-0127-borders-for-more-places.md); [ADR-0118](ADR-0118-borders-by-place-gem-colors-and-finishes.md), [ADR-0107](ADR-0107-border-styles-portrait-rings-and-portrait-images.md); [ADR-0150](ADR-0150-day-and-night-wears-the-border-of-frames.md)

## Context

DaylightUI draws every border with the same number of pixels, 8 by default. On an icon of 20 pixels that leaves 4 for the picture. The owner saw it in the game: "Small icons should have a narrower border. Tiny icons should be even more narrower." Action buttons had no style at all, because their border of 3 pixels leaves a band of one pixel, and a shaped button has no shell border to draw on.

ADR-0127 gave no thickness per place, because a thinner border would leave an empty ring round the icon. That reason holds only while the contents stay where they are.

## Decision

- **The width goes by the size of the box**, while one of our styles is on it. An icon (no side more than half as long again as the other) gets 9% of its short side, any other box 20%. The result is in whole pixels, at least 1, and never more than DaylightUI would draw. With 8 pixels in DaylightUI an icon of 24 gets 2, one of 36 gets 3, one of 44 gets 4. Windows and most frames stay as they are.
- **"Border width" is a slider for each place**, 25% to 200% of that width. The one for all borders multiplies the others. A place has its own width also while it follows another in style. The player may go above DaylightUI's width, but never over a quarter of the short side.
- **DaylightUI draws the thinner border itself.** It asks a shell's options for the width (`borderPx`, a function is allowed). We lay options of our own before the maker's, with only that answer in them. What DaylightUI writes into those options goes on to the maker's, so nothing of the player's own is lost. So nothing has to be covered or hidden, and whoever asks DaylightUI how far to move contents in gets the right number.
- **Contents that did not ask are moved.** What lies exactly the old width in on all four sides goes to the new edge, one frame later, and back when our style goes. Protected frames are left alone. The picture on a secure button is moved only outside of fights.
- **A bar that measures for itself keeps DaylightUI's width.** DaylightUI's cast bars, and the thin bars made like them, take General's number for the icon beside them and for an angled end. That cannot be put right from outside: a thinner border would leave a gap. So the rule and the slider do not change such a bar.
- **Nameplates keep DaylightUI's rule**, and the slider is a percentage of it.
- **A border under 3 pixels has no room for a band.** Its one line takes the color of the place.
- **Action buttons are a place of their own**, with DaylightUI's thin border until a style is picked: until then neither the rule nor the slider for all borders touches them. They get 3 pixels at least. DaylightUI lays the button out from our width, so the icon, the cooldown and the washes stay inside.
- **Shaped buttons** (circle, diamond, hexagon, octagon, shield) get thin rings cut from DaylightUI's own shapes over the band, a set for each style.
- **What a button says goes first.** While its border stands for a proc, a press, the mouse or a stance, DaylightUI's color shows and our shading steps back to about a third.

## Consequences

- Nothing changes on the button itself: no attribute, script or anchor of a secure frame. DaylightUI lays buttons out only outside of fights, so a change made in a fight shows after it.
- While a style is picked for action buttons, it stands before the border style and color of each bar in DaylightUI.
- On shaped buttons Jeweled has no gems, the finishes do not show, and a gradient uses its first and last color. Brushed metal shows its mean color with a lit edge there. The page says it of the gems and finishes.
- Action buttons, small icons and nameplates have no shine: too small.
- The client's aura buttons (buffs) keep DaylightUI's own thickness. They are locked in fights and have a setting there.
- This leans on DaylightUI's internals (`s.opts`, the action bars' `Skin`). Without them the place is not offered, and an error of ours puts DaylightUI's borders back.

## Alternatives considered

- **Our own border over DaylightUI's:** two borders on each icon, and theirs still takes the room.
- **Changing General's thickness:** it would change every frame.
- **A slider without the rule:** the player would have to find a number for each size, and one place holds icons of many sizes.
