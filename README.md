# ExoDOS Toolkit

Orchestration workspace for converting [eXoDOS v6](https://www.retro-exo.com) game packs into runnable VHD builds for **MiSTer ao486** today, and **Native PC + PicoGUS + PicoIDE** later.

This repo holds the toolkit-level plan, instructions, and status. The actual tools live in sibling repos and are cloned alongside this one under `C:\Projects\ExoDosToolkit\`:

```
ExoDosToolkit/
├── exodos-toolkit/          # THIS repo (plan + docs + orchestration)
├── ExoDOSConverter/         # github.com/flynnsbit/ExoDOSConverter
├── dosforge/                # github.com/flynnsbit/dosforge
├── DOS_Shareware_MyMenu/    # github.com/flynnsbit/DOS_Shareware_MyMenu (reference)
└── Top300_updates/          # github.com/flynnsbit/Top300_updates (reference)
```

## What each piece does

| Repo | Role in toolkit |
|---|---|
| **ExoDOSConverter** | The converter app itself. Takes selected eXoDOS games, transforms their DOSBox bats into MiSTer-runnable bats, stages a C:\ tree, and triggers the VHD build. **This is the project we are actively modifying.** |
| **dosforge** | Cross-platform (Linux + Windows) CLI for creating bootable VHD/IMG images with FreeDOS / MS-DOS 6.22 / MS-DOS 7.1 / PC-DOS 7.1 (FAT32) / etc. ExoDOSConverter shells out to this — no Python package coupling. |
| **DOS_Shareware_MyMenu** | DOS front-end (MyMenu) that auto-launches on the VHD and lets the user pick a game. The user supplies a release tarball/folder at build time; the converter consumes it as the MYMENU/ payload. |
| **Top300_updates** | 300 hand-fixed game bats from a previous manual MiSTer Top-300 pack. **Reference only.** We mine these for patterns and encode the patterns as generic rules in ExoDOSConverter — we do NOT ship per-game data. |
| **macos/MisterDOSPack** | Native macOS (SwiftUI) pack builder app wrapping `ExoDOSConverter` and `dosforge`. Provides searchable game selection with Genre, Release Year, and CD-ROM filters, guided one-time setup, MS-DOS 7.1 VHD builds, and Finder handoff for MiSTer ao486. Build with `macos/MisterDOSPack/scripts/build-app.sh`. |

## Current plan

See [`plan.md`](./plan.md) for the full approved plan.

**Scope of this plan:** MiSTer ao486 export only. Native PC + PicoIDE is a follow-up plan after MiSTer is solid.

**Phases (each ends in a checkpoint where the user reviews):**

1. **Phase A — Analysis.** Inventory the existing MiSTer flow + reverse-engineer Top300_updates patterns into `AUTOMATION_RULES.md`.
2. **Phase B — Portability.** Remove Linux-only assumptions; no regression on Linux.
3. **Phase C — Replace `ao486vhd.py` with a cross-platform `dosforge` driver.** Identical builds on Windows + Linux.
4. **Phase D — Generic bat-rewrite rules.** Implement `misterbatrules.py`; migrate all per-game hardcoded dicts to a single `data/mister/overrides.csv`.
5. **Phase E — Validation.** Build two real packs (small FAT16 + CD/floppy FAT32), validate on real MiSTer hardware.

## Working principles

- **No new development technology / no new packages.** All work uses Python stdlib + the libraries already in ExoDOSConverter's `requirements.txt`. New tooling requires an explicit conversation first.
- **No per-game Python hardcoding.** Edge cases live in `data/mister/overrides.csv`, never in `.py` lists or dicts.
- **Cross-platform from day one.** Windows + Linux behave identically.
- **CDs, floppies, and bootdisks stay external** alongside the VHD (in `cd/`, `floppy/`, `bootdisk/`). They are not embedded inside the VHD — MiSTer's `imgset`/`imgtry` helpers mount them at runtime.
- **DOS artifacts are always CRLF + cp437/latin-1 + DOS-style backslash paths.**
- **Checkpoints are non-negotiable.** Each phase ends with a review pause; no shortcuts.

## Status

See [`plan.md`](./plan.md) for the live plan. Todo tracking is maintained in the active CLI session.

The toolkit is currently **at the start of Phase A** (analysis). No code changes have been made to ExoDOSConverter yet beyond the plan itself.
