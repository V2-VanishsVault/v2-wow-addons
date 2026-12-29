# ADR-0117: Errors always reach the error handler

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (the rule), agent (how)
- **Related:** ADR-0003, ADR-0107

## Context

While the owner tested borders, the Borders page went away and said that borders "do not work with this version of DaylightUI". The truth was an error of our own. `ns.Guard` had caught it, put DaylightUI's look back, and kept the message in a field nobody sees. Lightning Bug had nothing to show, so the cause was lost.

## Decision

We will never swallow an error. Falling back is fine, silence is not.

- Every failed `pcall` or `xpcall` in our AddOns hands its message to `geterrorhandler()`, where Lightning Bug and other error catchers get it.
- In Lustre, code calls `ns.Try` instead of `pcall`, and `ns.Guard` uses it. `ns.Report` sends each message once, so code that runs on every paint cannot flood the list.
- Words on a page never blame DaylightUI for an error of ours. They say what stopped and where the report is.
- Lightning Bug may not report an error in its own error handling to itself in a loop. There it keeps the error in its own list or says it in chat.

## Consequences

- A player without an error catcher sees no difference, unless they turned the game's own error window on.
- We hear about faults in the parts that lean on DaylightUI's internals as soon as one of its updates breaks them.

## Alternatives considered

- **Only a line on the page:** it says that something broke, not what.
- **No `pcall` at all:** an error in one of our hooks would stop DaylightUI's own drawing.
