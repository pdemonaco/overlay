# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# Rules

- CONSTRAINTS: Keep changes minimal; don't refactor unrelated code; no new deps.
- OUTPUT: (1) files changed list (2) patch (3) short rationale.
- DON'T: explain basics, restate prompt, or list possibilities.
- Before editing code: give a plan in <=5 bullets, each <=12 words. Then implement. No extra commentary.

# Workflow

- Always perform lint checks when you are done making a series of changes
- Prefer single tests, not the entire suite, for performance
- Do not evaluate acceptance tests unless asked

# Code style
- Use conventional commit syntax for commit messages

## What this is

A personal Gentoo ebuild overlay (repo name `pdemon`, `masters = gentoo`, see `profiles/repo_name` and `metadata/layout.conf`). Users add it with:

```bash
sudo eselect repository add pdemon git https://github.com/pdemonaco/overlay.git
```

There are no custom eclasses, profiles, or build system. Everything is standard `<category>/<package>/` directories with `*.ebuild`, `Manifest`, `metadata.xml`, and an optional `files/` dir for patches, init scripts, and config. Custom licenses not in `::gentoo` live in `licenses/`.

## Workflow

Run from inside the package directory (from `CONTRIBUTING.md`):

```bash
pkgdev manifest -f -v && git add ./* && pkgcheck scan -p stable . && pkgdev commit
```

- `pkgdev manifest -f -v` regenerates `Manifest` (it fetches distfiles). Run it after any `SRC_URI`/version change.
- `pkgcheck scan -p stable .` is the lint step. Run it on a single package dir, or on the repo root to scan everything.
- Build-test one ebuild with `ebuild <pkg>-<ver>.ebuild clean install` (this needs root/portage privileges).
- Commit with `pkgdev commit`. Commit messages follow Gentoo style: `category/package: summary`, e.g. `app-admin/openbolt: fix bolt wrapper`, `net-analyzer/tcpreplay: new package, add 4.5.2`, `app-admin/chezmoi: treeclean`. Use `*/*: ...` for changes that touch the whole tree.

`metadata/md5-cache/` is generated metadata and is not tracked. Don't commit it.

## Ebuild conventions in this tree

- New ebuilds use EAPI 8 with `KEYWORDS="~amd64"`. Older ebuilds still on EAPI 6/7 exist.
- Many packages repackage vendor binaries (for example Puppet/OpenVox RPMs, Brave, Insync, Duplicacy, CrashPlan). They use `inherit rpm` or `unpacker`, set `RESTRICT="mirror"` (some use `RESTRICT="strip"`), unpack into a manually created `${S}` in `src_unpack`, and install under `/opt`.
- Packages that patch vendor wrapper scripts with `sed` check afterwards that the change applied (`grep -q ... || die`) and that the result still parses (`sh -n`), because sed silently matches nothing when upstream changes the file. See `app-admin/openbolt` for the pattern.
- Service daemons such as `games-server/factorio` and `games-server/terraria` have matching `acct-user/` and `acct-group/` packages.
- In `metadata.xml`, the maintainer is `type="person"`.
