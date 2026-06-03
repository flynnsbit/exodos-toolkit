# Copilot Instructions — ExoDOS Toolkit

This repo is the orchestration / planning layer for converting eXoDOS v6 game packs into runnable MiSTer ao486 VHDs (Native PC + PicoIDE is a follow-up phase). The actual code lives in sibling repos: `flynnsbit/ExoDOSConverter`, `flynnsbit/dosforge`, `flynnsbit/DOS_Shareware_MyMenu`, `flynnsbit/Top300_updates`.

## Hard rules

- **No new development technology / no new packages.** Use Python stdlib + what is already in `ExoDOSConverter/requirements.txt` (`Pillow`, `requests`, `chardet`, urllib/idna/certifi/charset-normalizer stack, `tk`, `textual`). Do not add new test frameworks, linters, packagers, build tools, or runtime dependencies. Anything else requires an explicit conversation with the user first.
- **No per-game Python hardcoding.** Per-game edge cases go into `ExoDOSConverter/data/mister/overrides.csv` (consumed via stdlib `csv`). Existing hardcoded dicts (`mister.removeUnusedCds`, `mister.handleRunBat`, `lists.gamesWithRunBatHandling`) are scheduled to migrate to that CSV in Phase D — do not extend them with new entries.
- **Cross-platform from day one.** Everything must work on Windows AND Linux. Do not introduce Linux-only tool dependencies (mtools / sfdisk / fatresize / qemu-img). Cross-platform VHD work shells out to the external `dosforge` binary supplied by the user.
- **CDs, floppies, and bootdisks stay external** alongside the VHD (in sibling `cd/`, `floppy/`, `bootdisk/` folders). They are not embedded inside the VHD. MiSTer mounts them at runtime via `imgset ide10/ide11` (CDs), `imgset fdd0/fdd1` (floppies), `imgset ide00` (bootdisk), and `imgtry` for multi-disk fallback chains.
- **Generated DOS artifacts** must always be CRLF line endings, cp437/latin-1 encoding, and DOS-style backslash paths inside file contents.
- **Checkpoints are non-negotiable.** Each phase of `plan.md` ends with a user-review pause. Do not skip ahead.

## Scope guardrails

In scope for the current plan:
- MiSTer ao486 export flow only.
- Portability work in ExoDOSConverter (Windows + Linux parity).
- Replacing the Linux-only `ao486vhd.py` builder with a cross-platform `dosforgevhd.py` that shells out to the dosforge CLI.
- A generic, rules-based bat-rewrite layer (`misterbatrules.py`) derived from analyzing Top300_updates patterns.

Out of scope (do NOT touch without an explicit ask):
- Native PC + PicoGUS + PicoIDE backend (planned for the NEXT phase after MiSTer is solid; the Phase D helper-name abstraction is the seam it will plug into).
- Other ExoConverter targets (Batocera, Retropie, Recalbox, Retrobat, Emuelec, OpenDingux). Leave their code paths alone.
- C64Dreams / AppleIIGS / ScummVM converters.
- Auto-download of the eXoDOS v6 collection itself.
- Anything in the `dosforge`, `MyMenu`, or `Top300_updates` repos. Treat them as upstream inputs.

## ExoDOSConverter-specific conventions

When editing `flynnsbit/ExoDOSConverter`, follow its existing copilot instructions (see `ExoDOSConverter/.github/copilot-instructions.md`):
- Use constants/helpers in `util.py` (collection IDs, conversion type names, path derivation). Do not hardcode collection layouts.
- Use the queue-based `Logger` (not Python's `logging` module).
- Metadata keys are lowercase DOS shortname (`metadatas[dosname.lower()]`).
- Genre logic centralized in `genre_mapping.py` + `data/fixGenres-*.csv`. No ad-hoc genre logic.
- `GameGenerator.isWin3x()` is intentionally hardcoded to `True`; do not "fix" it without validating downstream.
- Run `./pre_commit_cleanup.sh` before every commit.

## Plan reference

The full plan lives in `plan.md` at the root of this repo. Always read it before making changes — phases depend on prior checkpoints.
