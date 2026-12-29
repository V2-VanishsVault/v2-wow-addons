# ADR-0095: Lightning Bug posts a chat line with its version when it loads

- **Status:** Accepted
- **Date:** 2026-12-21
- **Decided by:** Owner (post a chat line on load, with the version, for the AddOns players interact with); agent (the wording, the timing, the off switch and the order of the lines; reversible)
- **Related:** [ADR-0022](ADR-0022-lightning-bug-replaces-buggrabber.md), [ADR-0038](ADR-0038-lightning-bug-trusts-wrappers-that-pass-errors-on.md)

## Context

On 2026-12-21 the owner asked that the AddOns players interact with post to chat when they load, with their version number. Of the AddOns in this repository, that was Lightning Bug.

Until then it stayed quiet at login, with one exception: it prints one line per session when BugGrabber or another AddOn blocks it (ADR-0022). It prints nothing when another AddOn holds the error handler (ADR-0038).

The version comes from `Version.lua` (`ns.VERSION`), which release-please writes. A development checkout says `0.0.0`.

`ADDON_LOADED` can run before every chat frame is ready. `PLAYER_LOGIN` runs after it, at every login and every `/reload` (checked with `bun run api PLAYER_LOGIN`).

## Decision

We will print one chat line at `PLAYER_LOGIN`, at every login and every `/reload`, through Lightning Bug's own chat helper (`ns.Say`, a yellow "Lightning Bug" in front):

- "Lightning Bug v1.2.3 loaded. /lbug shows errors." (`Init.lua`, `ns.LoadMessage`).
- The version is `ns.VERSION` with a "v" in front, shown as it is: a development checkout prints "v0.0.0". `/lbug status` keeps its longer form.
- The text after the prefix starts with the version, so the AddOn's name is never written twice (a spec checks it).

The line can be turned off, and is on by default: `/lbug loadmessage on|off`, saved in `LightningBugDB.settings.loadmessage` only while off (`Store.DEFAULTS.loadmessage = true`). `/lbug help` lists it with the other settings.

The lines at login come in this order: the load line first, then the blocked line (ADR-0022) when Lightning Bug is blocked. We keep them as two lines rather than one: the blocked line is long and has its own advice, and the load line can be turned off on its own.

A failure never stops loading: the login wiring after the line (the blocked line and the button) still runs, and the failure counts as one of Lightning Bug's own, which `/lbug status` reports. No secret values are involved.

Lustre and Guide Tandem print no such line: they are pages of DaylightUI, which lists its plugins itself.

## Consequences

- Players see at a glance that Lightning Bug loaded and which version they run, which helps bug reports.
- One more line in chat at every login and `/reload`. Players who find that noisy can turn it off.
- Whether the chat frame shows a line added at `PLAYER_LOGIN` on Forever's first login, not only after `/reload`, is for the in-game checklist. If it goes missing, print from a one-shot `PLAYER_ENTERING_WORLD` handler instead.

## Alternatives considered

- **Print at `ADDON_LOADED`:** earlier, but some chat frames may not exist yet, so the line could be lost.
- **Print once per session, not after `/reload`:** the owner asked for the line when it loads, and a `/reload` loads it again. Printing every time also confirms that a `/reload` picked up a new version.
- **Show "dev" for 0.0.0:** the repository has no such convention.
- **Merge the blocked line into the load line:** one long line that could not be turned off separately; the blocked warning must stay even when the load line is off.
- **No off switch:** simpler, but some players keep chat clean and would have no way to hide the line.
