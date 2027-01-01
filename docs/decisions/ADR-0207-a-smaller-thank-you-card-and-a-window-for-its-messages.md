# ADR-0207: A smaller thank-you card, sized by the player, and a window for its messages

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (a smaller card, more messages, a proper place to edit them), agent (the details)
- **Related:** adds to [ADR-0206](ADR-0206-thanks-for-a-buff-finds-out-what-the-game-allows.md) and [ADR-0194](ADR-0194-sundry-as-built.md); plan: [helpers-addon.md](../plan/helpers-addon.md), "Thanks for a buff"

## Context

The owner found the card of Thanks for a buff too large and wanted it at 50% to 75% of its size. Five messages were too few, and the list on the options page had room for ten. Plain scaling to 65% would give letters of about 8 to 10, too small to read.

## Decision

- **The card is 65% of its first size by default.** A slider, "Size of the card", goes from 50% to 125%. The example on the screen follows it.
- **The card is laid out anew for each size and never scaled.** DaylightUI's movers own the scale, and the place the player picked stays.
- **Below 95% it has two lines:** the name, then the buff. What went out takes the buff's place. A tooltip under the mouse shows everything in full. No letter is smaller than 11.
- **The secure button** for the buff back takes its place and size from the card's layout, and changes only outside a fight.
- **The messages have a window of their own,** with room for 100: change, add, take out, one step back, a try in the player's own chat, and our list back with a second click. The page keeps one row with the count and the button "Edit messages". The window remembers its place for each character.
- **We ship 30 messages,** all our own. A list the player changed is never touched. An empty box keeps its old words; only the X takes a message out.
- **The window drops its own Undo step** when the list changes somewhere else, such as by DaylightUI's Undo or Reset page.
- **Only the whisper uses the messages.** The emote and the buff back send no words, and the page says so.

## Consequences

- Players who never changed the list get the 30 messages by themselves: DaylightUI takes values equal to the default out of the profile at logout.
- Long names and long whispers end in "..." on a small card.
- The window and DaylightUI's options lie on the same layer, so a click on the options can bring them in front.
- The round arrow on the page puts our list back with one click. DaylightUI's Undo brings the player's list back.
- Nothing of this was seen in the game yet. Open there: the small card in DaylightUI's own font, the button exactly over its picture, Escape while the options are open, and the window's first opening during a fight.

## Alternatives considered

- **Scale the card.** The letters get too small, and two owners of the scale would fight.
- **A longer list on the options page.** It would push every other setting away.
- **Send a message with the buff back too.** Nobody asked for it clearly; it is a question to the owner.
