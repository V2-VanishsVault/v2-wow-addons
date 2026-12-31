# Lightning Bug: the next window

What the owner asked for on 2026-12-29: the useful features of two other error viewers, a well-formatted bug report with its stack, and the kinds kept apart: bugs, locals, globals, blocked actions, CVars. Facts: [research 37](../research/37-other-error-viewers.md). The tiles are built ([ADR-0156](../decisions/ADR-0156-lightning-bugs-tiles.md)), and so are the three report shapes (ADR-0146). The rest is not started and gets an ADR of its own.

## The layout (proposal)

- **Top:** search, "This session / All", settings.
- **A row of tiles across the top** (owner, 2026-12-30: this is what they liked in 0xgle Bugs, because a row of text is hard to take in). Each tile has a small label and a large value: Session, Problems, Times seen, Errors, Blocked, Warnings, Catching (on, or paused by the game). A click on Errors, Blocked or Warnings shows only that kind. The status line under the title goes away. **Built.** Those three have a red, an orange and a gold edge ([ADR-0172](../decisions/ADR-0172-lightning-bug-tiles-in-the-color-of-their-kind.md)).
- **The facts of the picked problem are tiles too:** AddOn, Where, Seen, First, Last, in place of the three lines of text.
- **Left:** the problems, by AddOn, with counts. Pinned ones first.
- **Right:** the problem. Its title, AddOn and version, count, first and last time, the meaning in plain words, then the tabs below. At the bottom Copy, Report, Pin, Ignore.

| Tab of a problem | Shows |
| --- | --- |
| Stack | The way to the error, the AddOn's own lines bright, the game's lines dim |
| Locals | The variables of the failing function, one on a line. When they are off: why, and the switch |
| Context | Versions, client, zone, in a fight or not, how long after login, and which other AddOns stand in the stack |
| Report | The finished report as it will be copied, with the choice of its format |

**Globals and CVars are not kinds of errors.** An error has locals, but globals and CVars belong to the whole session. As tabs of one problem they would show the same list each time. So they get pages beside the problems:

| Page | Shows |
| --- | --- |
| Problems | The window above |
| Globals | Names AddOns put into the shared space, by AddOn. First those that look like a forgotten `local`: short or common names |
| CVars | Settings that differ from the game's default, and those changed this session, with the old and the new value |
| Performance | Planned already ([PLAN.md](PLAN.md), "Later") |

## The report

One report in three shapes. Every shape has the names of characters and realms taken out, and never holds locals unless the player ticks them.

1. **GitHub** (Markdown): a title, "What happened" in plain words, a small table (AddOn and version, client, times seen, first and last, in a fight), the message, then the stack in a code block that folds.
2. **Discord:** the same, within the limit of a message, only the key lines of the stack.
3. **Plain text:** for a comment on CurseForge or an email.

It has a place for "What I was doing", because authors ask for that first.

## In what order

1. The three report shapes, and the Report tab. The smallest part, and useful at once.
2. The new window: counters, search, tabs, Pin and Ignore.
3. "New since the update": keep the AddOn's version with each problem, and mark one that first appears after a change.
4. Globals and CVars, after a test in the game of how each can name the AddOn, and what it costs.
5. The timeline: errors, fights, zones and reloads on one line.
6. Performance and reports to other authors, as planned.

## Rules that stay

- It must work when every other AddOn is broken. New pages load after the catching part and never run inside it.
- Nothing is recorded that the player did not switch on, when it costs time in a fight.
- Values can be secret: they show as hidden.
- No console that runs typed code (ADR-0008).

## Settled

- The names of the last events before an error: off, with a switch. It would cost a little time on every event of the game.
- Locals: off by default. They can hold names and chat text ([ADR-0154](../decisions/ADR-0154-tested-and-decided-up-to-2026-12-30.md)).
