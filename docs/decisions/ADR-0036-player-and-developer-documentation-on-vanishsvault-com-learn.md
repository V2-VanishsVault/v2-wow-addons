# ADR-0036: Player documentation on vanishsvault.com/learn

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Owner (the location: vanishsvault.com/learn). Agent, within that decision: the folder and the publishing step
- **Related:** [ADR-0010](ADR-0010-claude-code-is-the-agent-tool.md), [ADR-0011](ADR-0011-monorepo-layout-and-per-addon-releases.md)

## Context

Players need to know how to install and use the AddOns. The owner decided that this lives on the owner's site, in its Learn section.

`docs/` in this repository is internal: ADRs, research, the plan and the work log. It is written for the owner, contributors and agents, not for players.

How the site's Learn section works (read in the site repository on 2026-12-17, not changed):

- Learn content is Markdown kept in the site's repository, reviewed in pull requests and built in at build time.
- Frontmatter is plain `key: value` lines: `title` and `slug` are required, `description` and `publishedAt` optional. A duplicate slug fails the build.
- The site's own parser accepts GitHub-flavored Markdown plus a few directives. Any Markdown node it does not support fails the build, including raw HTML, footnotes and reference-style links.
- A link must start with `#`, `/`, `./`, `../` or `http(s)://`. Anything else fails the build.
- That parser is a private package of the site repository, so this repository cannot import it.

## Decision

We will write player docs in this repository, next to the code, and publish them to vanishsvault.com/learn.

- **A new top-level `learn/` folder**, apart from the internal `docs/`: `learn/player/<AddOn>/` has install, settings, slash commands and troubleshooting, one page per topic. It does not exist yet.
- Each page uses the site's frontmatter and only the Markdown the site's parser accepts.
- **The real gate is the site's own parser**, which runs in the site repository on every publish pull request. A check here is only a fast pre-check for the common mistakes.
- A doc change ships in the same pull request as the code it describes.
- **We publish from release tags, not from `main`,** so the docs match what players have. Each AddOn's pages come from that AddOn's latest tag (`<AddOn>/vX.Y.Z`, ADR-0011).
- **The owner runs the publish step,** because it writes into the site's checkout, outside this repository. It ends in a pull request there.
- **One source of truth:** release notes, posts and in-game text link to the Learn page instead of repeating it. The game cannot open links, so in-game text shows the address in a box the player can copy.
- The site's own changes (routes and the folder it reads) are decided and made in its repository.

The parts of this record about a developer reference and a calendar of retired APIs belonged to a project that is not published here.

## Consequences

- Docs are reviewed with the code and cannot drift as easily.
- Our pages are limited to the site's Markdown subset. Anything richer needs a change there first.
- Two repositories take part in each publish.
- Until this is built, the README of each AddOn and the store pages are the player docs.

## Alternatives considered

- **Write the docs in the site repository:** they would drift from the code and miss code review.
- **Put public docs under `docs/`:** mixes player pages with internal ADRs and research.
- **GitHub Pages or the GitHub wiki:** a second site to run, away from where the owner sends players.
- **Read this repository from the site at build time:** couples the site's build to this repository's `main` and to unreleased changes.
