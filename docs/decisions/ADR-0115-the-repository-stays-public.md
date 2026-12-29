# ADR-0115: The repository stays public

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (leans to public), on the agent's advice; reversible
- **Related:** ADR-0024, ADR-0033, ADR-0037, ADR-0111, ADR-0114

## Context

Lustre and Lightning Bug are All Rights Reserved now. The owner asked whether the repository should stay public, with their intellectual property in mind.

- Every player gets the Lua code and the finished pictures with the AddOn, readable. A private repository would not hide those.
- What only the repository shows: the scripts that draw the art, the AI originals and their prompts, the plans for features that are not out yet, and the research notes.

## Decision

- **It stays public.** Players can read what they install and report problems, and other authors can see how to work with our AddOns.
- **It is "source-available", not "open source".** Open source means that others may reuse the code. For Lustre and Lightning Bug they may only read it. We do not call those two open source.
- **The full V2 gradient packs stay out** (ADR-0037).

## Consequences

- GitHub's terms let other users view a public repository and fork it on GitHub. The license still forbids using or publishing the code elsewhere.
- Plans are readable before a feature is out. An idea has no copyright, so a plan that must stay a surprise should not be committed.
- What was once public can't be called back. So this is looked at again before something is added that is worth keeping secret.

## Alternatives considered

- **A private repository:** hides the art scripts, originals and plans, but not the AddOns. Free GitHub plans also limit CI minutes and branch rules on private repositories.
- **A public repository with a private one for the art sources:** possible later, but it splits what the owner wants in one place.
