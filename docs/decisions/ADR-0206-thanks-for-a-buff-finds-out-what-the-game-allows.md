# ADR-0206: Thanks for a buff finds out by itself what the game allows

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wish, the three ways, no `/say`), agent (how, and to build before the probe has answered)
- **Related:** an exception from [ADR-0145](ADR-0145-the-helpers-addon-repeats-nothing.md), adds to [ADR-0194](ADR-0194-sundry-as-built.md); [research 45](../research/45-how-manners-thanks.md); plan: [helpers-addon.md](../plan/helpers-addon.md), "Thanks for a buff"

## Context

The owner misses the thank-you of the AddOn Manners and wants a fancier one in Sundry. Only the game can show whether it names a stranger who buffs you, lets a whisper out without a click, and casts on a stranger from our button. The probe has not answered yet.

## Decision

- A small card shows who gave you the buff. There are three ways to answer: an emote on a click, a whisper by itself, and your own buff back through the game's secure button. The helper and each way have a switch of their own, all off at the start.
- **Each way asks the game for an answer after it acted.** When the game blocks it, or twice in a row gives no answer, only that way stands aside, and the page says why. Turning its switch off and on, or a reload, tries again.
- **Nobody is guessed.** When the game does not name the giver, there is no card and no message. The page counts such buffs.
- **Limits:** only buffs of a minute or longer, each person once in ten minutes, and at most three messages a minute, emotes among them. Nothing in a fight, an instance, a raid or a battleground.
- What we keep is the player id, for this character. Old ones are removed when the next buff comes.
- The secure button hangs on the screen, not on the card, so that the card is never locked in a fight.
- If Manners is on, the whole helper stands aside.

## Consequences

- Sundry's rule is that a helper waiting for a probe has no card on the page. This one is the exception.
- It gets no line in the Overview, the welcome or the README until the test in the game has passed.
- With all three ways off the card still comes, and clicks go through it to the game.
- Mages, priests, druids and paladins can buff back. The other classes can't.
- The test needs a second player.

## Alternatives considered

- **Wait for the probe.** The build would stand still, and the answers may change with a patch.
- **Guess the giver from who is near.** It would thank the wrong person.
