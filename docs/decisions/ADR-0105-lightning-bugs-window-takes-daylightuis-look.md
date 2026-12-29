# ADR-0105: Lightning Bug's window takes DaylightUI's look

- **Status:** Accepted
- **Date:** 2026-12-27
- **Decided by:** Owner (styled by DaylightUI); agent (the plain fallback, no dependency line; reversible)
- **Related:** ADR-0014, ADR-0022, ADR-0096 (its look is superseded; Copy and Escape stay), ADR-0103

## Context

ADR-0096 gave the window a look of an earlier project of the owner's. The owner now uses DaylightUI and asked for Lightning Bug to be styled by it. An error catcher has to work when the UI it borrows its look from is the thing that broke.

## Decision

- When DaylightUI is loaded, the window uses its public API for the shell, text, buttons, scroll bars and colors, and follows the player's theme.
- When it is missing, too old, or any call fails while the window is built, the window is the plain one, and `/lbug status` says why.
- The earlier look is removed.
- Error capture does not touch DaylightUI, and Lightning Bug still loads before it.
- Copy, Escape, Report and the BugGrabber notice keep their behavior from ADR-0096, ADR-0055 and ADR-0022.

## Consequences

- Lightning Bug is not a DaylightUI plugin: it works alone and keeps its name.

## Alternatives considered

- **Both looks:** two sets of styling code to test, one for a look no longer in use.
- **Requiring DaylightUI:** it would load first, and its load errors would be missed.
