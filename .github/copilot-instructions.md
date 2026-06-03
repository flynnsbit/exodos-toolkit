# Copilot Instructions — ExoDOS Toolkit

This repo is the orchestration / planning layer for converting eXoDOS v6 game packs into runnable MiSTer ao486 VHDs (Native PC + PicoIDE is a follow-up phase). The actual code lives in sibling repos: `flynnsbit/ExoDOSConverter`, `flynnsbit/dosforge`, `flynnsbit/DOS_Shareware_MyMenu`, `flynnsbit/Top300_updates`.

## Hard rules

- **No new development technology / no new packages.** Use Python stdlib + what is already in `ExoDOSConverter/requirements.txt` (`Pillow`, `requests`, `chardet`, urllib/idna/certifi/charset-normalizer stack, `tk`, `textual`). Do not add new test frameworks, linters, packagers, build tools, or runtime dependencies. Anything else requires an explicit conversation with the user first.
- **Metadata-first.** Every user-visible label, folder name, sort key, description, and supporting file is derived from eXoDOS `MS-DOS.xml` (or one of the `xml/Playlists/*.xml` files for hardware hints). Never invent labels. Missing metadata → warning + skip that feature, fall back to a deterministic technical identifier (`dosname`) only when a path component is structurally required.
- **Sanitisation policy** for any path component derived from metadata (user-confirmed from A7 findings on 7667 games): apply in order: (1) transliterate Unicode punctuation to ASCII (smart quotes → `'`, em-dash → `-`, ellipsis → `...`, NBSP → space, unaccented Latin); (2) map illegal chars — `:` → ` - ` (space-dash-space), drop `?` `*` `|` `<` `>` `"` `/` `\` and all 0x00–0x1f control chars; (3) collapse whitespace, strip leading/trailing whitespace and trailing dots; (4) cap length at 64 chars; (5) reject Windows reserved names (`CON`, `PRN`, `AUX`, `NUL`, `COM[1-9]`, `LPT[1-9]`) → fall back to `dosname`; (6) case-fold for collision detection → fall back to `dosname` on collision. All goes through a single `sanitisePathComponent()` helper.
- **No per-game Python hardcoding.** Per-game edge cases go into `ExoDOSConverter/data/mister/overrides.csv` (consumed via stdlib `csv`). Existing hardcoded dicts (`mister.removeUnusedCds`, `mister.handleRunBat`, `lists.gamesWithRunBatHandling`) are scheduled to migrate to that CSV in Phase D — do not extend them with new entries.
- **Cross-platform from day one.** Everything must work on Windows AND Linux. Do not introduce Linux-only tool dependencies (mtools / sfdisk / fatresize / qemu-img). Cross-platform VHD work shells out to the external `dosforge` binary supplied by the user.
- **Single VHD layout.** One bootable VHD per pack, one FAT volume, DOS + MyMenu + GAMES together. Layout: `C:\` (boot files), `C:\FDOS\` or `C:\DOS\`, `C:\UTILS\`, `C:\MYMENU\`, `C:\GAMES\<Genre>\<Title>\` (game files + `README.ANS`), `C:\GAMES\MYMENU\<Genre>\<Title>\AUTORUN.BAT` (MyMenu entry). The legacy 2-VHD (DOS C: + games E:) layout is retired. TDL is retired — MyMenu is the only launcher.
- **LFN folder names by default.** Game directories on the VHD use the sanitised eXoDOS `<Title>`, not 8.3 short names. `DOSLFNM.COM` is loaded `INSTALLHIGH` in every CONFIG.SYS template. Escape hatch `misterUseLfnDirs=False` for falling back to 8.3 if needed.
- **Genre subfolders default TENTATIVE.** Layout target is `C:\GAMES\<Genre>\<Title>\`, gated on Phase A spike acceptance (A9 MyMenu navigation + A7 distribution no-skew + A9 README.ANS placement). If A9/A7 fail acceptance, fall back to flat layout for v1.
- **HIGH-memory loading discipline.** Every DOS template uses `DOS=HIGH,UMB` + `DOSDATA=UMB`. Drivers loaded via `DEVICEHIGH=`, installables via `INSTALLHIGH=`, AUTOEXEC TSRs via `LH` / `LOADHIGH`. Conventional memory is the precious resource.
- **DOS version auto-promote** to FAT32 (`pcdos71`) when ANY threshold trips: payload size > ~1.9 GiB, root-dir entries > ~480, any single dir > ~4000 entries, or path length > 64 chars from `C:\`. Default `msdos622`. CDs/floppies/bootdisks do NOT count toward this budget.
- **Sound init precedence** (highest → lowest): (1) per-game CSV override, (2) source eXoDOS dosbox config (`config -set "mididevice=..."`), (3) Playlist membership in the order `MT-32 > Sound Canvas > Gravis Ultrasound > SB`, (4) hard default. Video-platform playlists (`3dfx`, `PCjr`, `CGA Composite`, `REEL Magic`, `IBM Feature Card`) are recorded as flags only — never trigger bat rewrites.
- **Joystick init** (`@jchoice` / `JCHOICE.EXE`) only when source bat or override CSV explicitly requests. `<MaxPlayers>` and genre are review hints in the metadata report only — never auto-inject.
- **CDs, floppies, and bootdisks stay external** alongside the VHD (in sibling `cd/`, `floppy/`, `bootdisk/` folders). They are not embedded inside the VHD. MiSTer mounts them at runtime via `imgset ide10/ide11` (CDs), `imgset fdd0/fdd1` (floppies), `imgset ide00`/`ide01` (bootdisk), and `imgtry` for multi-disk fallback chains. Helper-name constants are abstracted so the Native PC + PicoIDE backend can swap in equivalents later.
- **Drive-letter rewrite.** Bat-rewrite normalises `e:` / `E:\GAMES\…` → `c:` / `C:\GAMES\…` (or drops redundant explicit drive switches since AUTORUN runs on C:). CD/floppy mount letters (`a:`, `d:`, `f:`, `g:`) are dynamic and left untouched.
- **Generated DOS artifacts** must always be CRLF line endings, cp437/latin-1 encoding, and DOS-style backslash paths inside file contents.
- **README.ANS sanitisation.** Strip ALL ASCII control characters except `\t\r\n` (no escape injection). Transliterate Unicode punctuation to ASCII. CP437-encode with `errors='replace'` and log replacements per game. Deterministic truncation with `[…]` marker. Output is byte-identical for identical input.
- **Checkpoints are non-negotiable.** Each phase of `plan.md` ends with a user-review pause. Do not skip ahead.

## Scope guardrails

In scope for the current plan:
- MiSTer ao486 export flow only.
- Portability work in ExoDOSConverter (Windows + Linux parity).
- Replacing the Linux-only `ao486vhd.py` builder with a cross-platform `dosforgevhd.py` that shells out to the dosforge CLI.
- A generic, rules-based bat-rewrite layer (`misterbatrules.py`) derived from analyzing Top300_updates patterns AND patterns baked into the original `J:\MiSTer Projects\top-300-final\` VHDs.
- A new stdlib-only README.ANS generator (`mistereadmeans.py`) that renders 80-col CP437 descriptions from eXoDOS `<Notes>` + supporting metadata for MyMenu's `DOINFOPOPUP` preview.
- Genre subfolder threading through `gamegenerator.__postConversionForMister__` consuming `MetadataHandler.buildGenre()` + `data/fixGenres-eXoDOS.csv` (logic already exists for other targets, just needs to be enabled for MiSTer).
- A metadata-validation precheck report (build-blocking / path-warning / feature-warning / ambiguous-hardware) per pack.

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
