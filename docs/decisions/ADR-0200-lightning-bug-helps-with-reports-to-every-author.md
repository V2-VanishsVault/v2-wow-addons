# ADR-0200: Lightning Bug helps with reports to every author

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the wish), agent (how)
- **Related:** amends [ADR-0055](ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md); plan: [lightning-bug.md](../plan/lightning-bug.md)

## Context

Report worked for our own AddOns only. The owner wants it to help with any AddOn.

## Decision

- Copy and Report open one dialog, for any AddOn.
- It offers only the places an AddOn names in its own `.toc`. Our three fields, `X-LightningBug-Report`, `X-LightningBug-Discord` and `X-LightningBug-Note`, come before the common ones.
- Our own AddOns keep the filled-in bug form. Other repositories get a title and a text, because we do not know their forms.
- These fields are a stranger's words. Only safe addresses pass, and every link is `https`. Only Discord's own sites are called Discord. The places of a library an AddOn needs are never offered.
- Nothing is sent from the game. Links and Discord texts never hold locals, and the player's names are replaced.

## Consequences

- The three field names are a promise to other authors: they never change after the release. The owner has not confirmed them yet.
- GitHub may drop the text when an author has a form. The dialog says what to do then.
