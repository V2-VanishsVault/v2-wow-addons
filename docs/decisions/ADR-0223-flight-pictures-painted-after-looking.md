# ADR-0223: Flight pictures painted after looking at the places

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (that all are painted again, and built in before the review), agent (how)
- **Related:** changes [ADR-0212](ADR-0212-lustre-postcards-as-built.md) and [ADR-0199](ADR-0199-flights-with-pictures-and-a-postcard.md); [the plan](../plan/flights.md); [how the pictures were made](../../tools/flight-art/README.md)

## Context

The first 54 pictures were painted from words alone. They showed what a place is known for, and the owner found them too inaccurate. The owner cannot visit every flight point for a screenshot, and does not want pictures of the map. Four places had no picture, because nobody here knew how they look.

## Decision

- **We look at each place from above, describe it in our own words, and have that text painted.** We looked with the public viewer Azeroth Earth, on its map of Forever.
- **Nothing of the viewer is used itself.** Its pictures are not in the repository and were not given to the painting tool.
- **All 58 places have a picture now,** also Rog'mar, Farholde Keep, the Summit of Eternity and the Tainted Foothills.
- **All texts ask for one style, daylight and one horizon.** The horizon still differs from picture to picture, so the script lays haze on the sides, and each picture has its own row. Undercity and Darkshire stay dark.
- **The texts for players say** that the pictures are AI-made from our descriptions, are not pictures from the game, and can differ from it.
- **A wrong picture is corrected one by one:** the owner says what is off, and it is painted again. Ironforge was the first: one gate on one level, and a steep road up the mountainside.

## Consequences

- The pictures are closer to the places, not exact. For Zoram'gar the viewer showed nothing. For Talonbranch, Valormok, Talrendis, Thalanaar, Stonard and Undercity it showed only a part. Those rest partly on general knowledge.
- The viewer's terms allow personal, non-commercial use only. If Lustre ever earns money, we ask its owner first.
- The pack is 14.6 MiB, of 15.5 allowed. The originals in the repository are about 24 MiB. The first 54 stay in its history.
- The icon of Lustre Postcards shows the new eagle of Aerie Peak.

## Alternatives considered

- **Screenshots by the owner.** Right in every detail, but 58 journeys, and the light and weather would differ.
- **Pictures of the map.** The owner does not want them.
- **Repaint the viewer's pictures with the tool.** More exact, but it would upload and rework somebody else's pictures.
- **Keep the first paintings.** Too far from the places.
