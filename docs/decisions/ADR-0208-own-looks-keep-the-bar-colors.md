# ADR-0208: Own looks keep the colors of health, power and cast bars, and Reset page removes own looks

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (own looks keep these colors, Reset page removes own looks), agent (the details)
- **Related:** adds to [ADR-0187](ADR-0187-presets-are-lists-of-settings.md); [the plan](../plan/presets.md)

## Context

The owner saved a look and its example showed the bars in the accent color. Power was in no rule, health was switched off, and a color equal to DaylightUI's default was not saved at all. Reset page put the switches back and left the saved looks.

## Decision

- **Own looks always hold the colors of health, power and cast bars,** also when they are DaylightUI's default. That covers the shared colors, each unit frame's own colors and the nameplates, in every color mode.
- **Lustre's ready looks leave health and power alone,** because they would hide class colors and power type colors. The switch "Lustre's looks color health and power", off at the start, lets them. They never touch a single frame's own color or a nameplate.
- **The parts Health bars and Power bars are on at the start.** A part that is off always wins, for both kinds of looks.
- **An own look from before this** leaves health and power alone. The page says so, and "Save over" adds the colors.
- **The example shows each bar in the look's own colors,** or in the player's color of now where the look leaves a bar alone. The accent has a strip of its own. The tile of an own look has that look's health color.
- **Reset page also removes the player's own looks.** The page's Undo brings them back, also after a `/reload`, and so does DaylightUI's Undo. The last three resets are kept, and looks saved since then stay.

## Consequences

- Somebody who had turned Health bars on for Lustre's looks must now turn on the new switch. The old setting can't tell the two wishes apart.
- DaylightUI's Undo sees only settings, so a reset also raises the number `presets.removed`. The looks come back when that Undo puts the number back.
- The text of a look is longer. Its limits are 16,000 letters, 64,000 bytes and 1,600 entries.
- Not in a look yet: DaylightUI's own gradient pairs, the colors of interrupted and locked casts, and more; the plan has the list. Shapes stay out on purpose ([ADR-0209](ADR-0209-how-the-end-shapes-are-built.md)).
- Known and left: a look saved while DaylightUI's unit frames are off sets the cast bar's fill to DaylightUI's default.
- Nothing of this was seen in the game yet.

## Alternatives considered

- **Ready looks color health and power at once.** Players would lose class colors without asking for it.
- **Save only what differs from DaylightUI's default.** "Class color" then looks the same as "not saved", which was the fault.
- **Reset page deletes the looks for good.** One wrong click would cost all of them.
