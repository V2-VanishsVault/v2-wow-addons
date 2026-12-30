# ADR-0144: Lightning Bug's report has colors to read and is plain to copy

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (colors, as in a code editor); agent (which words, plain while copying; reversible, open to the owner's veto)
- **Related:** adds to [ADR-0096](ADR-0096-lightning-bugs-copy-selects-all-escape-closes.md) and [ADR-0105](ADR-0105-lightning-bugs-window-takes-daylightuis-look.md); [research 37](../research/37-other-error-viewers.md)

## Context

The report was one block of text in one color. The owner showed another error window that colors files, line numbers and names, and asked for the same.

## Decision

- **The report is colored:** files, numbers, names in quotes, `nil`, `true` and `false`, the names of locals, the two titles; the game's own `[C]` is dim. `Highlight.lua` adds color codes and changes no letter.
- **There are two sets of colors,** for dark and light backgrounds. Each color is checked against the style's background, as the text is.
- **The box is plain while it has the focus.** Copying needs the focus, so a copied report never has color codes in it.
- **When coloring fails, the plain report shows,** and the error goes to Lightning Bug's own list.

## Consequences

- The colors go away while the player copies and come back after a click elsewhere.
- **The lines of code themselves cannot be shown:** the game gives AddOns no way to read a file.
