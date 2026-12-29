# ADR-0119: One portrait look at a time, metal rings, and circles for every class

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (metal on portraits; one of ring, own image and circle at a time, with a switch to stack them; any circle for any class); agent (how the turn is kept, what happens on other portraits, how metal is drawn; reversible)
- **Related:** ADR-0107, ADR-0109, ADR-0117

## Context

Lustre has three looks for the player's own portrait: a ring, an image and an animated circle. All three could be on at once, which is crowded. The owner asked for one at a time, or a choice to stack them. The owner also asked for the metals of the Brushed metal border on portraits, and for every circle to be open to every class.

Two limits shape the answer:

- DaylightUI hands over the rings of a whole kind of frame together. The player, the target and the focus are one kind. While we hold that claim, DaylightUI does not color any of those rings.
- The texture budget has about 0.02 MiB left, so metal needs to work without new pictures.

## Decision

### One look at a time

- **"Stack looks" is a switch near the top of the Portraits page, off at the start.** Off: only the look picked last shows. On: ring, image and circle together, as before.
- **Nothing is deleted.** A click on a tile saves the pick and which look it was (`portraitLast`), in one step of Undo. The parts ask `PortraitLooks.lua` before they draw. Turning the switch on brings every pick back.
- **None in the look that has the turn shows none.** None in a look that rests only clears its pick: the look that shows keeps the turn. The page says which look rests and why, with a button that gives it its turn, or one that stacks them.
- **Players with several looks saved** see the one picked last. When that is not known, the circle goes first, then the image, then the ring.
- **A look that rests costs nothing:** no hook, no claim, no listener and no moving frame.
- **Images for elites, bosses and rares never rest.** They are marks of rank.

### Other portraits

- **A ring is on every portrait or on none.** When the ring does not have the turn, it also leaves the target, the focus and the party frames. A ring on the target only would mean painting DaylightUI's own ring ourselves on the player's frame.
- **Circles on other players rest only while our ring shows**, because the ring is on the same portraits. With the image or a circle in turn, or with stacking on, their own switches decide. Those switches do not change whose turn it is.
- **DaylightUI's own dragon** in one of our colors is no image of ours, so it takes no turn.

### Metal and gemstones

- **"Brushed metal" is a sixth ring.** Metal, Gemstone and Finish are three rows of tiles. The choice is the ring's own (`ringMetal`), not the border's.
- **It uses shipped pictures only:** the Bevel ring in the metal's flat color, the metal's face over it at 80%, and the brushing on top. The Bevel ring's picture is also the mask, twice: a little smaller for the outside, a little larger for the opening. So the dark outline stays, and the metal fits round, square and angled rings in all three widths.
- **No size is measured to place it.** All pieces take DaylightUI's size and place, so a secret size does no harm. Only the brushing needs the size: it stays off on a band under 3 pixels, and when the size is secret.
- **Threat stays visible.** The metal is on sublevels -1 to 1, and DaylightUI's red is on 2.
- **Images can be metal too.** "Metal or gemstone" is a third look beside Drawn and Realistic, with its own metal for elites, rares and yourself. The drawn image takes the metal's flat color, and its face lies over it at 35%, cut out by the image. More than that hid the drawn lines.
- **Without masks,** or when a picture does not load into one, the ring or image keeps the metal's flat color.
- **A Hairline ring, or a wide or tall one,** takes only the metal's flat color, as other rings do.

### Circles

- **Every class sees all twelve circles, its own first.** The tile of another class's circle names that class. Each design keeps its own colors, and picks are still saved for each class.
- **Other players get a circle of their own class:** the one you picked for that class when it is one of its own, else the first.

## Consequences

- After the update, a player with several looks on sees one of them. The page says so, and one click brings the rest back.
- A player with a ring and with circles on other players sees only the ring until they stack them.
- New settings: `stackLooks`, `portraitLast`, `ringMetal`, `eliteMetal`, `rareMetal`, `ownMetal`. "Reset page" covers all of them. The saved words of older settings did not change.
- The live example shows the player's whole portrait for Ring, Your own portrait and Animated circle, and the target's image for the two ranks.
- Turning or zooming a mask's picture with `SetTexCoord` is known from Blizzard's own code, but must be looked at in the game on these rings.

## Alternatives considered

- **Clear the other picks on a click.** Simple, but stacking could not bring them back.
- **Rest the ring on the player's frame only.** DaylightUI does not color a ring we have claimed, so we would have to copy its rules for every ring color.
- **A turn for each frame.** More switches, and harder to explain than one rule.
- **New ring pictures for every metal.** Over the texture budget, and a new picture for each metal added later.
- **The metal on the border and the ring as one setting.** The two pages would change each other.
