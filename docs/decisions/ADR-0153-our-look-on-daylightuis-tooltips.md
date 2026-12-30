# ADR-0153: Our look is painted on DaylightUI's tooltips, with a picture for each class

- **Status:** Accepted, not built
- **Date:** 2026-12-30
- **Decided by:** Owner (a rich tooltip of our own, an image for each class instead of the faction's crest); agent (painting DaylightUI's card, the art, the settings; reversible, open to the owner's veto)
- **Related:** [research note 40](../research/40-media-packs-and-tooltips.md), [the plan](../plan/lustre-tooltips.md), [ADR-0110](ADR-0110-flat-and-3d-bar-textures.md), [ADR-0117](ADR-0117-errors-always-reach-the-error-handler.md), [ADR-0141](ADR-0141-realistic-looks-for-the-info-bar.md)

## Context

The owner switched Aurora back on for its tooltips: a dark card in the class's color with the faction's crest at the right. They want such a look from Lustre, with a picture of the class instead.

DaylightUI has a Rich card with nearly the same pieces, and lets a plugin paint it. Aurora does not use that. It switches DaylightUI's tooltip module off and draws its own.

## Decision

- **We will paint DaylightUI's Rich card,** not draw tooltips of our own. Its content, place, scale and behavior in a fight stay DaylightUI's.
- **A player's card gets a picture of their class:** nine of our own, realistic, dark, at the right side, fading out to the left. Never a faction's sign.
- **It is colored by the class** at the start. The player can take the accent or the picture's own colors.
- **A creature gets no class picture.** An elite, rare or boss can have the dragon that Lustre already has. **An item or spell** can have its own icon, large and faint. Both are switches.
- **The border comes from the Borders page.** The new page links there and repeats nothing.
- **Text stays readable:** the brightest spot behind text keeps a contrast of 4.5 to 1 at the strongest setting. The build checks it.
- **When the class is secret, no picture shows.** We ask first and never compare a secret.
- **We never switch another AddOn's tooltip off.** With Aurora's or PrettyTooltip's on, ours do nothing and the page says who draws them and how to change that.
- **A page of its own, "Tooltips", off at the start.** Off, no painter, hook or picture exists.
- **The nine pictures stay in Lustre,** with a budget of 0.6 MiB.

## Consequences

- Our look needs the style Rich. With Simple the page offers a button that switches it.
- The card can look different from Aurora's: its layout and text are DaylightUI's.
- In a dungeon fight a stranger's or creature's card may have no picture. A player's own group should keep theirs.
- When a tooltip is only a frame, DaylightUI does not call us. We read one internal field to hide an old picture, and hide it always when that field is gone.

## Alternatives considered

- **Tooltips of our own, like Aurora:** full control, but every kind of tooltip, comparison, secret value and other AddOn's line would be ours to keep working. DaylightUI does that already.
- **Painting over Aurora's:** its panels are private, and it offers no way in.
- **Switching Aurora's off for the player:** it is their choice, and it needs a reload.
- **Drawn emblems:** flat beside the realistic looks the owner chose for the Info Bar.
- **Colored pictures, one for each class color:** three times the files for what a tint does.
