# ADR-0133: The three AddOns get a repository of their own

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (a new repository with only these AddOns and their support files, its name, nothing of the old one lost); agent (a fresh history, how the records were carried over; reversible until the first push)
- **Related:** [ADR-0011](ADR-0011-monorepo-layout-and-per-addon-releases.md), [ADR-0103](ADR-0103-lustre-a-daylightui-plugin.md) (its "a new repository" alternative is taken now), [ADR-0115](ADR-0115-the-repository-stays-public.md)

## Context

Lustre, Guide Tandem and Lightning Bug were built in an earlier monorepo of the owner's. It also holds other products, which are parked and may never come out. Everyone who looks for one of these three AddOns would find a repository named after, and mostly filled with, something else.

The owner wants a repository that shows only the products being worked on, with everything they need: generators, tests, art, scripts and agent set-up. What is in the old repository must not get lost.

## Decision

- **A new public repository, `v2-wow-addons`**, in the V2-VanishsVault organization, holds Lustre, Guide Tandem and Lightning Bug and every support file they need. The layout, the checks and the releases per AddOn stay as ADR-0011 has them.
- **Its Git history starts fresh.** The files were copied over on 2026-12-29. The old history stays in the old repository, which is kept as it is.
- **Nothing of the parked products comes along:** no code, tests, tools, workflows or plans of theirs.
- **LibStub, CallbackHandler-1.0 and LibSharedMedia-3.0 live in `tests/vendor/`**, unmodified. Only the fake DaylightUI of the specs loads them.
- **The decision records keep their numbers**, because code, comments and commits cite them. So the index has gaps: the missing numbers were decisions of the earlier project, which are not published here. New records count on from the highest number and never fill a gap.
- **Kept records were trimmed once, now.** Accepted records are not rewritten (ADR-0001). This move is the one exception: what they decided about a parked product or its shared library was cut or replaced, and the rest keeps its decision, date and reasons. One rule now says something else: rule 7 of ADR-0016 asks each AddOn to check secret values for itself, because the shared module it named is not here. From here on ADR-0001 holds without exception.
- **Research notes and checklists were trimmed the same way.** They keep their note and row numbers. The work log starts again; what was still open went into its first entry.

## Consequences

- A visitor sees three AddOns and what belongs to them.
- `git log` and `git blame` start on the day of the move. Whoever wants to know why an older line is the way it is reads the records, or asks the owner.
- Links, issue forms, the Report link of Lightning Bug, the release app and the branch rules must name the new repository. They are set up once more ([RELEASING.md](../RELEASING.md)).
- The game's AddOns folder must link to the new checkout: `bun run dev:link`.
- A fix made in the old repository does not arrive here. These three AddOns are worked on only here from now on.

## Alternatives considered

- **Rename the old repository and delete the parked products in it:** the least work, and the history stays. But the parked products would only live on in old commits, and everyone could still browse them there.
- **A filtered history** (`git filter-repo`, only the commits that touch these files): keeps `git blame`. But most commits changed several products at once, so their messages and leftovers would name things that are not here, and every rewritten commit would have to be checked before it goes public.
- **One repository for each AddOn:** the clearest name for each. But the three share the generators, the test stubs, the Overview pages, the release set-up and the agent set-up. Three copies would drift apart.
