# ADR-0140: Other AddOns may fill what the game does not tell, those made for DaylightUI first

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (use such AddOns, tell the player, prefer those that work with DaylightUI); agent (the first list and how it is built, reversible)
- **Related:** ADR-0019, ADR-0112, ADR-0137, ADR-0138, [the plan](../plan/info-bar.md)

## Context

Some things an Info Bar tooltip should tell cannot be had from the game: Auction House prices away from the Auction House, characters that have not logged in since Lustre was installed, what can be gathered. Other AddOns know them and offer them to others. ADR-0138 settled this for professions. The owner wants it as the rule for every item.

## Decision

- **The game comes first.** A helper AddOn is asked only for what the game does not tell, or not then.
- **For each kind of data there is an ordered list of helpers.** DaylightUI and its modules come first, then AddOns that work with DaylightUI, then others. The first that is on and answers is used. Answers are never mixed.
- **Only what an AddOn offers to others is used:** its documented functions and exported tables. Nothing is copied, and its saved data is not read behind its back.
- **The player is told.** The tooltip says where a helped number comes from. When no helper is on, one quiet line names the best one. The page has a card with every helper, what it adds, and whether it is on. The line can be turned off.
- **No helper is needed.** Every item works without them.

The first list:

| Kind | Adds | Helpers, in order |
| --- | --- | --- |
| Professions | What still gives a point, also when gathering | Glowey's Recipes (ADR-0138) |
| Prices | What the contents of the bags would bring at the Auction House | DaylightUI's Auction House module, Glowey's Recipes, Auctionator |
| Characters | Gold and currencies of characters Lustre has not seen yet | Syndicator |

## Consequences

- Each helper is one more thing that can change. Every call is type-checked and goes through `ns.Try`; an answer of the wrong shape counts as none.
- A new helper is one entry and a spec.

## Alternatives considered

- **Only the game's data:** thinner tooltips, although the player already has the AddOn that knows.
- **Data tables of our own:** much work to gather and keep right, and most sources have licenses we cannot take in.
- **Asking all helpers and taking the best number:** the player could not tell where it comes from.
