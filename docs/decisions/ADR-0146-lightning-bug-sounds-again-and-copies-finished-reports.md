# ADR-0146: Lightning Bug sounds once per problem and session, and copies finished reports

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (hear errors and blocked actions again; a formatted report for GitHub or Discord); agent (the details; reversible, open to the owner's veto)
- **Related:** amends [ADR-0055](ADR-0055-a-report-link-in-lightning-bug-for-a-prefilled-github-issue.md) and [ADR-0096](ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md); adds to [ADR-0144](ADR-0144-colors-in-lightning-bugs-report.md); [the plan](../plan/lightning-bug.md), [research 37](../research/37-other-error-viewers.md)

## Context

The owner no longer heard the buzz, and Copy gave the raw stack. Reading the code found these causes of the silence:

- **Only a problem that was new to the saved list made a sound.** The list lives across sessions, so an error seen once on any earlier day was silent for good. The owner's own picture shows one: "Seen 2 times (1 this session)".
- **All blocked actions of an AddOn were one problem.** The words in quotes are left out when errors are grouped, and for a blocked action the function's name is in quotes. After an AddOn's first blocked action, every other one counted as a repeat.
- The sound played only while the bug button showed.
- An error while the game loads used up the sound behind the loading screen.
- `PlaySoundFile` answers that it will not play without raising an error, and nobody looked at the answer. The game's own sound was asked for on the "Master" channel, where a note in DaylightUI's code says such sounds were silent on Forever.

## Decision

### The sound

- It plays for the first time a problem turns up in a session, known from earlier or not: errors, blocked and forbidden actions, and warnings when they are recorded.
- It does not depend on the button. `/lbug sound none` is how to turn it off.
- One sound for a burst: at least 3 seconds apart. Sounds behind a loading screen, at login or later, wait until 2 seconds after the player is in the world, then one plays.
- When the game will not play the buzz, its own warning sound plays, on "SFX".
- `/lbug sound test` plays it now. `/lbug status` says what the last try did, and when the game's sound is off.
- **Blocked actions are grouped by AddOn and function.** Saved ones get their new grouping when they load.

### The copy

- A row above the buttons, "Copy as": GitHub, Discord, Plain text. A click copies in that format at once. Copy uses the last one, which is saved (`format`, GitHub at first).
- **GitHub:** Markdown. A title, what happened, "What I was doing", a table, the message, and the whole stack folded.
- **Discord:** at most 1,800 bytes, so there is room under its 2,000 characters to add a line. Bold words and one code block with the message and the key lines of the stack.
- **Plain text:** the report as the window shows it, short or full.
- **Locals** go in only with "With locals". It shows when there are some, holds for that problem only, and is not offered for Discord.
- Names become `<me>` in all three. An error's words stand only in code, and the fence is longer than any run of backticks in them. Discord knows only one fence, so there three or more backticks become quotes.
- The window shows its colored report without the raw fence. The copy stands in the box, plain and selected. The report comes back after the copy keys, or when the box loses the focus. A new error meanwhile leaves the copy, and the Report link too, as they are.
- **The Report link carries the GitHub Markdown** in the form's field "What happened, and what you expected". Its title and steps have fields of their own. It now also has the count and the dates, which ADR-0055 left out; never the locals. The limit of 8,000 characters stays.

## Consequences

- An error at every login makes one sound at every login, until it is fixed.
- Past 150 new kinds in a session nothing is kept, so nothing sounds either.
- AddOns cannot read whether a sound was really heard. `/lbug status` repeats only the game's answer.
- The form's field "Lightning Bug output" stays empty with the link. GitHub shows that field as code, so Markdown in it would stay raw.
- The report box is 24 units shorter, for the new row.

## Alternatives considered

- **A sound for every repeat, some time apart:** an AddOn that fails every few seconds would never be quiet.
- **One button that steps through the formats:** it hides the choices and takes up to three clicks.
- **A remembered "With locals":** locals can hold names and chat text, so the player decides each time.
