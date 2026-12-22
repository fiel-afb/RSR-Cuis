# RSR-Cuis

RemoteServiceReplication (RSR, GemTalk Systems) ported to Cuis Smalltalk 7.8: Base and Core are the upstream
code with a handful of changes, each a commit on branch `cuis` of this fork, plus a Cuis platform package. The
Cuis distribution (the `.pck.st` files, their configuration and the documentation) lives in `cuis/`; the upstream
README is on branch `main-v2`.

## Disclosure

The author of this repository is not a programmer. The port, its platform package, the test adaptations and
the documentation were written by Claude (Anthropic's Claude Code) under his direction: he chose what to port,
how faithful to stay and what to leave out, but he did not read the code, and no human has read every line of
it. What stands in for that reading: every change to upstream is a commit on this branch (one per method, with
the reason in the message); `git diff main-v2..cuis -- src/` shows them all; the six `.pck.st` in `cuis/pkg/`
regenerate from `src/` of this branch with Tonel-Pck; upstream's own test suites (RSR-Test, 353 tests; RSR-Platform-Test, 18) pass on Windows and on Linux
(Debian 12 in WSL2), with one environment-dependent failure explained in `cuis/doc/running-the-tests.md`; the
socket tests of those suites make real TCP round trips over the loopback, for protocols V1 and V2; the direct replacement of the Core line (`ex exception resume:`) was rejected after it overflowed the stack in a GemStone/S 3.7.6 probe, and the seam `RsrProcessModel resume:with:` was adopted instead; before
publication the code and the documentation went through read-only audits by model instances that had not
written them.

Not reviewed or endorsed by GemTalk Systems. Use it with that in mind.

## Prerequisites

Tested on Cuis Smalltalk 7.8 (update #7977), 64-bit, on Windows x64 and on Linux x86-64. Other Cuis versions
will probably work but might not.

Cuis must have the `Network-Kernel` package (it ships in `Packages/System`).

RSR-Base requires `Announcements` (sibling repository): `Announcer`, `Announcement` and weak subscriptions on
the Cuis event engine. Upstream declares Announcements as an external dependency too.

RSR needs `BlockClosure>>cull:`, which the Cuis 7.8 kernel does not have. Load one of:

- Cuis's own `SqueakCompatibility` — `CompatibilityPackages/SqueakCompatibility.pck.st` in the Cuis-Smalltalk-Dev repository at commit `f634172` (`provides 1 45`; not in the 7.8 release, and later commits use semver headers that Cuis 7.8 does not read); 37 new globals and one kernel override. Copy that one
  file into a subdirectory of your Cuis project directory; do not clone Cuis-Smalltalk-Dev there (`Feature
  require:` would find the HEAD copy)
- or just that method: copy `BlockClosure>>cull:` verbatim from that package (stamp `bp 11/29/2014 17:29`)
  into a small package of your own

RSR-Cuis does not declare a requirement on either, so the choice is the installer's; loading nothing makes RSR
fail at run time at the first `cull:`.

No GemStone is needed to run RSR itself.

## Installation

Clone the repositories side by side in the Cuis project directory (Cuis finds packages in any of its
subdirectories), or download them as zips and unzip them there:

```
git clone https://github.com/fiel-afb/Cuis-Announcements.git Announcements
git clone https://github.com/fiel-afb/RSR-Cuis.git RSR-Cuis
```

(branch `cuis` is the default branch of this repository)

Start a Cuis image and execute, in a Workspace, in this order (the first line is the `cull:` provider of your
choice; the last two are optional and load the tests):

```smalltalk
Feature require: 'SqueakCompatibility'.   "or your own cull: package"
Feature require: 'RSR-Core'.
Feature require: 'RSR-Test'.
Feature require: 'RSR-Cuis-Test'.
```

The `requires` lines of the packages pull in the rest:

```
RSR-Base           requires Announcements
RSR-Cuis           requires RSR-Base, Network-Kernel
RSR-Core           requires RSR-Cuis
RSR-Platform-Test  requires RSR-Core
RSR-Test           requires RSR-Platform-Test
RSR-Cuis-Test      requires RSR-Test
```

so the load order is Network-Kernel, Announcements, the `cull:` provider, RSR-Base, RSR-Cuis, RSR-Core,
RSR-Platform-Test, RSR-Test, RSR-Cuis-Test (the `cull:` provider only has to precede RSR-Base; the Workspace
lines above load it first). It is the order of upstream's `BaselineOfRemoteServiceReplication` (platform
requires Base; Core requires platform), and the only one that works: Core subclasses and extends classes of
the platform package.

The packages, in `cuis/pkg/`:

- `RSR-Base`, `RSR-Core` — upstream `RemoteServiceReplication-Base` and `RemoteServiceReplication`, with the
  changes on branch `cuis`
- `RSR-Cuis` — the platform package (`RemoteServiceReplication-Cuis`): upstream's
  `RemoteServiceReplication-Pharo-13`, changed where Cuis differs, plus the seams moved out of Base and Core
- `RSR-Platform-Test`, `RSR-Test` — upstream's test suites, adapted where Cuis differs
- `RSR-Cuis-Test` — platform test fixtures (`RemoteServiceReplication-Cuis-Test`, in the mold of upstream's
  `RemoteServiceReplication-GemStone-Test`); loads after RSR-Test

Save the image.

### Regenerating the packages

The `.pck.st` files in `cuis/pkg/` are generated from the Tonel sources in `src/` of this branch with Tonel-Pck
(https://github.com/fiel-afb/Tonel-Pck); do not edit them. `cuis/tonel-pck.json` says which Tonel package becomes
which Cuis package, with its requires and description. In an image with Tonel-Pck loaded (its README lists its
prerequisites):

```smalltalk
Feature require: 'Tonel-Pck'.
TonelPck convert: '/path/to/RSR-Cuis' config: '/path/to/RSR-Cuis/cuis/tonel-pck.json' into: '/path/to/RSR-Cuis/cuis/pkg'.
```

or headless: `/path/to/Tonel-Pck/tools/convert.sh /path/to/RSR-Cuis/cuis/tonel-pck.json /path/to/RSR-Cuis /path/to/RSR-Cuis/cuis/pkg`.
This branch starts from upstream branch `main-v2` at commit `0f71aca`; `git diff main-v2..cuis -- src/` is every
change of the port, and the commits under `cuis/` are the distribution.

## Running the Unit Tests

See `cuis/doc/running-the-tests.md`. RSR-Platform-Test passes 18/18 and RSR-Test 353/353 on Windows and on
Debian 12 in WSL2. On a host with `net.ipv4.ip_nonlocal_bind=1`, `RsrSocketTestCase>>testInvalidBind` fails:
the bind to a non-local address that it expects to be refused succeeds there. That is the environment, not
the port.

## Documentation

- `cuis/doc/differences.md` — what changed in upstream Base and Core, and why; the seams
- `cuis/doc/cuis-notes.md` — defects and behaviours of Cuis 7.8 found while porting
- `cuis/doc/running-the-tests.md` — running the suites; the environment-dependent failure

## License

MIT (see `LICENSE`). RemoteServiceReplication is Copyright (c) 2017-2024 GemTalk Systems, under the MIT
license; the port is Copyright (c) 2026 Andros.

## Maintenance

The Cuis port is a patch series on top of upstream. Each series is an immutable branch named after the upstream commit it sits on (`cuis-0f71aca` today); `cuis` is a moving pointer to the current series.
When upstream moves, a new series is created by rebasing the current one onto the new base (never by merging), the `git range-diff` between the two series is saved under `cuis/doc/`, `cuis/pkg` is regenerated with Tonel-Pck, the tests run, and only then `cuis` moves.
`cuis/patches/` is the same series as files (`git format-patch`, commits touching `src/` only): read them there if you prefer patches to branches; `git diff <base>..cuis -- src/` shows the whole change at once.
The script that does this lives with the house tooling (`sync-upstream.sh`); it refuses to rewrite a named series.
