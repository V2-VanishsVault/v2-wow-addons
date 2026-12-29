# ADR-0060: Review fixes to the Report link

- **Status:** Accepted
- **Date:** 2026-12-19
- **Decided by:** Agent (reversible, low risk), from a code review; the owner asked for this amending ADR on 2026-12-19
- **Related:** [ADR-0055](ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md) (this ADR amends it), [ADR-0014](ADR-0014-lightning-bug-architecture.md), [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md), [ADR-0022](ADR-0022-lightning-bug-replaces-buggrabber.md)

## Context

A review of the Report link (ADR-0055) found two real problems, which were fixed in the code. The fixes change what ADR-0055 says, and accepted ADRs are not rewritten, so this ADR records them. The review covered a second feature of an earlier project too (hence the file's name); that part is not published here.

1. **Names leaked into the Report link.** ADR-0055 replaced "the character and realm names" with `<me>`. In practice that missed three cases:
   - `LightningBugDB` is account-wide, so a problem caught on one character can be reported from another. The first character's name was not replaced.
   - The realm appears in two forms: as shown ("Area 52") and normalized ("Area52", as in "Name-Area52"). Only the first was replaced.
   - WoW allows 2-letter character names. Replacing one everywhere would break other words, so these were skipped.
2. **A missing message was called secret.** The link said "The game kept this message secret" for any problem without a readable message, including ones that simply had none.

The review also asked that an error in a library of ours, embedded in another AddOn, get a Report button. ADR-0055 excludes that on purpose: that AddOn's author should see the report first. That stays, and a spec pins it.

## Decision

We will replace every character and realm name Lightning Bug knows with `<me>`, in the Report link and in Copy alike:

- **The names:** this character's name (`UnitName("player")`), its realm as shown (`GetRealmName`) and normalized (`GetNormalizedRealmName`), and the names of every character that logged in on this account with Lightning Bug installed. `Report.CurrentNames()` gives the first three. `Report.Names()` adds the remembered ones, and `Report.Url` always uses that full list, so a caller can't leave any out.
- **Remembering names:** at each `PLAYER_LOGIN`, `Store.RememberNames` keeps the current names in `LightningBugDB.names`. It keeps only readable strings of 2 to 64 bytes, each once, and forgets the oldest past 60. `Store.Load` cleans the list, `Store.Adopt` merges it, and `Store.Clear` (Clear all) keeps it. The list is used only for this.
- **Replacing names (`Text.Scrub`):** longer names are replaced first, so "Name-Area52" loses both parts. A 2-letter name is replaced only as a whole word (Lua's `%f` frontier pattern), so "Bo" is replaced but "Bonus" is not. A 1-letter name is skipped.
- **A missing message:** the link says "(No message.)", the same words as `Text.Report`. It says the message was kept secret only when Capture marked the problem `hidden`.

These change ADR-0055's "Where the code lives": `Store.lua`, `Text.lua` and `Init.lua` now change too. They still use only the WoW API and `ns.Capture.Readable`, so the capture path keeps its rules (ADR-0014, ADR-0022).

## Consequences

- A name that never logged in with Lightning Bug installed can still appear in a link. The player sees the whole link and the form before submitting, as ADR-0055 says.
- `LightningBugDB` now holds the account's character and realm names. It already could hold them inside error text; the new list is capped at 60 and used only for replacing names.
- `tests/LightningBug/report_spec.lua` covers each fix.
- In game: a problem caught on one character and reported from another shows `<me>`.

## Alternatives considered

- **Leave the gaps and rely on the player to check the form.** The player does check it, but a name in a long stack is easy to miss, and a public issue can't be fully taken back.
- **Store no names and scrub only the current character.** That keeps `LightningBugDB` smaller, but reports from a second character would leak the first one's name.
