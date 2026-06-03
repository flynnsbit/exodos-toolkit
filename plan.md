# ExoDOS Toolkit — MiSTer Export Automation Plan

Workspace: `C:\Projects\ExoDosToolkit\`
- `ExoDOSConverter\` — converter (this is the project we edit)
- `dosforge\` — cross-platform VHD/IMG utility (CLI we shell out to)
- `DOS_Shareware_MyMenu\` — MyMenu DOS front-end (reference; user supplies a versioned release payload at build time)
- `Top300_updates\` — 300 hand-fixed game bats (reference only — used to derive generic rules; nothing is shipped per-game)

## Problem statement

ExoDOSConverter today can produce a MiSTer payload, but the resulting VHD step (`ao486vhd.py`) is Linux-only (requires `qemu-img`, `mtools`, `sfdisk`, `fatresize`), and the per-game bats produced by the converter still need significant manual editing before a game "just runs" on real MiSTer ao486 hardware — sound init, CD mounts (`imgset`/`imgtry`), joystick init, MyMenu folder naming, path conventions, `CONFIG.SYS`/`AUTOEXEC.BAT` for the chosen DOS, etc.

The user has hand-fixed ~300 games (Top300_updates repo) to learn the patterns. We want to encode those patterns as **generic rules** so any game exported from the eXoDOS v6 collection comes out runnable without per-game intervention.

## Goal (this plan, MiSTer only)

Produce a single, repeatable, cross-platform build flow such that:

1. User points ExoDOSConverter at an installed eXoDOS v6 collection.
2. User selects games (single, or a multi-game pack) and a target = MiSTer.
3. The converter:
   - generates per-game bats with all sound/CD/floppy/joystick/path conventions baked in (rules-based, generalized from Top300),
   - stages a complete C:\ tree (DOS system files via dosforge boot mode + MyMenu front-end payload supplied by the user + GAMES tree),
   - shells out to `dosforge create` to produce a bootable VHD that contains everything the VHD needs,
   - leaves CD, **floppy**, and bootdisk files in sibling `cd/`, `floppy/`, `bootdisk/` companion folders next to the VHD (NOT inside the VHD — MiSTer's `imgset`/`imgtry` helpers reference them externally; **both `imgset ide10/ide11` (CDs) and `imgset fdd0/fdd1` (floppies) work the same way**; a game can ship with CDs and floppies side-by-side).
4. The resulting `ao486/<packname>/` folder is drop-in for MiSTer's ao486 core.

Native PC + PicoGUS + PicoIDE is **out of scope for this plan** (follow-up plan after MiSTer is solid). The work in this plan should leave a clean seam for the Native PC backend to slot into later (e.g. helper-name abstraction for `imgset` vs PicoIDE equivalent).

## Approach (phased)

### Phase A — Analysis & baseline
- Inventory the existing MiSTer flow end-to-end (`ExoConverter` → `GameGenerator.__postConversionForMister__` → `mister.batsAndMounts` → `exoconverter.__postConversion__` → `mymenupacker` → `ao486vhd.Ao486VhdBuilder`).
- Catalog every Linux-only or OS-coupled call (path separators, mtools/sfdisk/fatresize, hardcoded `/home/shawn/...`, subprocess assumptions).
- Catalog every hardcoded per-game artifact (`mister.removeUnusedCds` dict, `mister.handleRunBat` dict, `lists.gamesWithRunBatHandling`).
- Reverse-engineer Top300_updates: enumerate distinct patterns in `games/**/AUTORUN.BAT` and `games/**/RUN.BAT`. Bucket them into rule categories (single-CD games, multi-CD games, **single-floppy games, multi-floppy games, CD+floppy games, bootdisk games**, MyMenu-folder-named games, joystick-init games, sound-init-from-menu games, etc.). Output: a written rules spec stored in `ExoDOSConverter/AUTOMATION_RULES.md` (in-repo so it ships with the code).
- **Checkpoint A**: present the rules spec to the user before any code changes. User must validate it captures all the manual-fix patterns they recall encoding by hand.

### Phase B — Portability cleanups (do not break existing Linux flow)
- Remove hardcoded user paths (`/home/shawn/exodos-build`) and replace with documented env vars / config keys.
- Audit all `os.path.join`/`ntpath`/`localOSPath` usage; verify Windows + Linux behave identically when generating DOS-style bats (CRLF + backslash inside generated content, OS-native separators on filesystem ops).
- Audit subprocess usage: nothing should fail on Windows just because a *nix-only tool is missing on a code path that isn't being run.
- Audit file open() calls for explicit `encoding=` + newline mode where DOS files are produced (cp437/latin-1, `newline='\r\n'`).
- Address known smells (typos like `setupBat.write('gotto :END\n')` in `mister.createSetupBat`; only when on the path we're touching — no unrelated bug-fixes).
- Add a `check-deps` style precheck to the converter UI/TUI for the MiSTer flow that reports missing external tools clearly (dosforge binary path, etc.) before starting.

### Phase C — Replace `ao486vhd.py` builder with a `dosforge`-driven builder
- New module `ExoDOSConverter/dosforgevhd.py` (Linux + Windows). Old `ao486vhd.py` retained as fallback / deprecated, hidden behind a config flag for one release while we validate.
- Config additions in `conf/conf-exo.conf`:
  - `misterDosforgeExecutable` — absolute path to `dosforge` binary (file picker in GUI). Default: try `PATH`, then `../dosforge/dist/dosforge/dosforge.exe` (Windows) or `../dosforge/dosforge` (Linux).
  - `misterMyMenuPayload` — absolute path to a folder containing a user-supplied MyMenu release tree (or .zip). Required for MiSTer builds.
  - `misterDosVersion` — enum: `auto` (default), `msdos622`, `msdos71`, `pcdos71`, `freedos`. `auto` rule: `msdos622` unless staged C:\ payload exceeds FAT16 capacity (~1.9 GiB), in which case promote to `pcdos71` (FAT32). **CDs, floppies, and bootdisks all stay external in `cd/`, `floppy/`, `bootdisk/` and do NOT count toward this size budget.**
  - `misterPackName` — required for multi-game packs; auto-derived from sole game for single-game runs (existing behavior).
- `DosforgeVhdBuilder` responsibilities:
  1. Stage C:\ tree in a temp directory: `GAMES/<DOSNAME>/...`, `MYMENU/...`, `AUTOEXEC.BAT`, `CONFIG.SYS` (templated per DOS version), `AUTORUN_EDC.BAT`.
  2. Compute payload size and pick FAT16 vs FAT32; size VHD with margin.
  3. Shell out to `dosforge create --media-type vhd --format <fat16|fat32> --size <N>M --boot-mode <mode> --boot-assets-path <path> --custom-payload-path <tempC> --path <out>.vhd --dos-install-profile full`.
  4. Verify build, log free space, leave `cd/`/`floppy/`/`bootdisk/` next to VHD (already done by `__prepareExternalMediaForBuild__`).
- DOS-system-files staging:
  - Bundle a `data/mister/dosassets/` tree in ExoDOSConverter with placeholder + readme telling the user where to drop boot images (matches the dosforge dosassets layout). Document this in README.
  - For `msdos622` `full` profile, dosforge stages `\DOS` utilities automatically — we rely on that.
- **Checkpoint C**: build a single-game test pack on both Windows and Linux. Both must produce byte-similar VHDs and identical companion folder layout.

### Phase D — Generic bat-rewrite rules (the "no hardcoding" automation)
- New module `ExoDOSConverter/misterbatrules.py` containing the generalized rules derived in Phase A. Rules consume the dosbox-source bats + collection metadata + selected DOS version + presence of CDs/**floppies/bootdisks** (detected by walking the source game folder and parsing `imgmount`/`mount`/`boot` lines in the source dosbox bats), and emit:
  - `GAMES/<DOSNAME>/AUTORUN.BAT` (or per-game launcher under `GAMES/MYMENU/<Pretty Name>/AUTORUN.BAT` if MyMenu-style addressing is configured)
  - sound init invocation via `MOUNT\SETSOUND` / `SBSET` / `mt32-pi` helpers as appropriate to the source `config sound`/`mididevice` line
  - **media mounts using the standard MiSTer helpers — `imgset ide10`/`ide11` (CDs), `imgset fdd0`/`fdd1` (floppies), `imgset ide00` (bootdisk), and `imgtry` for multi-source/multi-disk fallback chains** — helper names are abstracted via a small constants module so the Native PC backend can swap to PicoIDE equivalents later. A single game can have any combination of CD + floppy + bootdisk and all three companion folders are populated alongside the VHD.
  - joystick init (`@jchoice` equivalent) if a `keyb2joypad` mapping or a known joystick-using game profile is present
  - `CONFIG.SYS` and `AUTOEXEC.BAT` content selected from a few templates keyed on `<DOS version, has-himem, has-emm386, has-cdrom-driver>` — NOT per-game
- Replace the hardcoded `mister.removeUnusedCds` dict and `mister.handleRunBat` dict with a **single data-driven overrides file** `ExoDOSConverter/data/mister/overrides.csv` that the rules engine consults for the small minority of edge cases that genuinely cannot be generalized. CSV row = `dosname,override_type,payload`. New per-game corner cases get added by editing CSV, not Python.
- Remove `lists.gamesWithRunBatHandling` and route those games through the same rules + overrides.csv path.
- **Checkpoint D**: build a 10-game test pack of titles you remember hand-fixing in Top300, diff the produced bats against your hand-fixed bats. Iterate the rules until the diff is empty (or the only diffs are improvements).

### Phase E — Validation packs + docs
- Build pack 1: 5–10 small DOS games (FAT16, MS-DOS 6.22), **including at least one floppy-only game and one bootdisk game** to exercise the non-CD media paths.
- Build pack 2: 10–20 mid-size games with CDs (forces FAT32 PC-DOS 7.1), **including at least one game that needs CD + floppy together** to confirm both companion folders co-populate correctly and the generated bat issues both `imgset ide10` and `imgset fdd0` lines.
- Run each on a MiSTer (or document the exact files for you to test).
- Diff produced output against the curated Top300_updates equivalents; close the gap.
- Update `README.md`, `CODEBASE_REFERENCE.md`, add `AUTOMATION_RULES.md`, add `MISTER_BUILD_GUIDE.md` (user-facing).
- **Checkpoint E**: user validates both packs on real MiSTer hardware before we close the plan.

## Out-of-scope (deferred to follow-up plans)
- Native PC + PicoGUS + PicoIDE backend (Phase A of next plan will leverage the helper-name abstraction added in Phase D).
- Easymount integration (Linux VHD post-edit UX).
- All other ExoConverter targets (Batocera, Retropie, Recalbox, etc.) — left untouched.
- C64Dreams / AppleIIGS / ScummVM converters — untouched.
- Auto-download of eXoDOS v6 collection itself.

## Working principles
- Slow and thorough. Each phase ends with a checkpoint where the user reviews before moving on. No shortcuts.
- **No new development technology / no new packages.** Every change uses Python stdlib + the libraries already in `requirements.txt` (`Pillow`, `requests`, `chardet`, urllib/idna/certifi/charset-normalizer, `tk`, `textual`). No new test framework, no new linter, no new build system, no new packaging tool. Anything else needs an explicit conversation first.
  - The CSV overrides file uses stdlib `csv`.
  - The dosforge CLI is shelled out to as an external binary supplied by the user (path is configured); ExoDOSConverter does not import dosforge as a Python package and does not inherit any of dosforge's runtime dependencies into its own environment.
  - The cross-platform precheck uses stdlib `shutil.which` and `subprocess`.
  - New modules (`dosforgevhd.py`, `misterbatrules.py`) and new docs (`AUTOMATION_RULES.md`, `MISTER_BUILD_GUIDE.md`) are pure additions inside the existing ExoDOSConverter project — no project structure change, no new build target.
- No per-game Python hardcoding. Edge cases go in a CSV overrides file.
- Do not break the existing Linux ao486vhd.py path while building its replacement.
- All changes must work on both Windows and Linux from day one.
- Generated DOS artifacts are always CRLF + cp437/latin-1 + DOS-style backslash paths.
- Run `./pre_commit_cleanup.sh` before commits per repo convention.
