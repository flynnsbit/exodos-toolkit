# ExoDOS Toolkit — MiSTer Export Automation Plan (Rev 5)

> **Rev 5 deltas (2026-06-10):**
> 1. **Both launchers supported.** TDL is restored (Decision #6); both first-class via new `misterLauncher` knob (Decision #11). MyMenu remains shipping default once rules verified.
> 2. **TDL-only for all iterative rule-development and Phase F regression** — folder names match original Top 300 ground truth byte-for-byte → clean diff.
> 3. **Phase F (NEW)** — Top 300 regression loop using `Top300Games.lst` (296 games), three-way diff harness, generality re-proof via Top500.lst, GitHub issues as post-launch feedback policy.
> 4. **`TDLindexer.py` re-wired in Phase D** — currently orphaned in the converter (203 lines, written by Trixter); D8 wires `index()` into `__postConversionForMister__` gated on `misterLauncher=tdl`.
> 5. **Launcher payloads externalised** — `misterMyMenuPayload` + `misterTdlPayload` config knobs replace the hardcoded `data/mister/distro.zip`.
> 6. **Drive-letter rewrite (Decision #9) softened** — demoted from runtime conversion rule to Phase F diff-harness helper. eXoDOS source bats already use C:+D: matching the single-VHD layout; no rewrite needed at conversion time.
> 7. **Storage paths added** — `D:\ExoDosBuilds\` (working output), `E:\` (archived older devscratch builds, reference only). Pairs with existing `G:\eXoDOS\` (source).
> 8. **MyMenu view stubs clarified (Decision #2)** — only emitted in `misterLauncher=mymenu`; TDL bypasses entirely since `FILES.IDX` hash-keyed lookup doesn't need directory navigation.
> 9. **`(Manually Added Games).zip` + `(Utilities and System Files).zip`** reattributed from MyMenu payload to TDL payload (they were Top300-era TDL helpers).

Workspace: `C:\Projects\ExoDosToolkit\`
- `ExoDOSConverter\` — converter (this is the project we edit)
- `dosforge\` — cross-platform VHD/IMG utility (CLI we shell out to)
- `DOS_Shareware_MyMenu\` — MyMenu DOS front-end (reference; user supplies a versioned release payload at build time)
- `Top300_updates\` — 300 hand-fixed game bats (reference only — used to derive generic rules; nothing is shipped per-game)

External reference assets on user's drives (NOT in workspace):
- **`G:\eXoDOS`** — virgin eXoDOS v6 collection. Authoritative source for all per-game metadata.
  - `xml\all\MS-DOS.xml` (37 MB) — master per-game XML: Title, Notes (description), Developer, Publisher, ReleaseDate, Genre (`Action; Shooter` style, semicolon-separated), Series, MaxPlayers, PlayMode, Source (Commercial/Freeware), Rating, ApplicationPath, ManualPath
  - `xml\Playlists\*.xml` — 12 curated playlists (eXoDOS 3dfx Games, eXoDOS Games with MT-32, eXoDOS Games with Sound Canvas, eXoDOS Games with Gravis Ultrasound, eXoDOS REEL Magic Games, eXoDOS PCjr Games, eXoDOS Games with CGA Composite, eXoDOS Games with IBM Feature Card, eXoDOS Games with Printer Support, eXoDOS Remote Multiplayer, Installed eXoDOS Games, Quality Freeware)
  - `Manuals\MS-DOS\<Title>.pdf` — game manuals (already used by converter)
  - `Images\MS-DOS\` — box art, screenshots, marquees, clear logos
  - `eXo\eXoDOS\!dos\<dosname>\` — per-game install/run bats and source files
- `J:\MiSTer Projects\top-300-final\IDE 0-0 BOOT-DOS98.vhd` (100 MB) — original DOS C: drive with TDL launcher (legacy 2-VHD layout; superseded by single-VHD per Decision #3; TDL itself remains supported per Decision #6)
- `J:\MiSTer Projects\top-300-final\IDE 0-1 Top 300 DOS Games.vhd` (22 GB) — original games E: drive (legacy 2-VHD layout; superseded by single-VHD)
- `J:\MiSTer Projects\top-300-final\cd\` and `floppy\` — companion external media trees
- **`D:\ExoDosBuilds\`** — fastest local drive with most space; default working location for ExoDOSConverter outputs, CD staging, VHD builds, and Phase F regression baselines. ExoDOSConverter `outputDir` setting and `baseline/runner.py` `OUT_ROOT` both point here.
- **`E:\`** — archive of older devscratch builds and packs (reference only; not used as conversion input).

## Problem statement

ExoDOSConverter today can produce a MiSTer payload, but:
1. The VHD step (`ao486vhd.py`) is Linux-only (requires `qemu-img`, `mtools`, `sfdisk`, `fatresize`).
2. The per-game bats produced still need significant manual editing before a game "just runs" on real MiSTer ao486 hardware — sound init, CD/floppy/bootdisk mounts via `imgset`/`imgtry`, joystick init, MyMenu folder naming, path conventions, CONFIG.SYS/AUTOEXEC.BAT for the chosen DOS, drive-letter rewrites, etc.
3. Game-folder naming on the original Top 300 image was 8.3 (TDL constraint). Going forward we use **MyMenu + LFN**, so directories on the VHD are the eXoDOS title.
4. The original Top 300 used a 2-VHD layout (DOS on C:, games on E:). Going forward, **one single VHD** holds DOS + games together.
5. The MiSTer flow today **ignores most eXoDOS metadata** — no genre folders, no per-game README/description shown by MyMenu's preview, no use of Series/Source/MaxPlayers/PlayMode. The metadata is parsed (`MetadataHandler.parseXmlMetadata` already produces `DosGame(dosname, metadataname, name, genres, publisher, developer, year, frontPic, manual, desc)`) but only used for `gamelist.xml` on other targets.

The user has hand-fixed ~300 games (Top300_updates repo) to learn the patterns. **In addition**, an earlier wave of fixes was baked directly into the original BOOT-DOS98 + games VHDs and was never source-controlled — those fixes must be extracted from the mounted VHDs and folded into the same rules engine. We want to encode the union of those patterns as **generic rules** so any game exported from the eXoDOS v6 collection comes out runnable without per-game intervention.

### User-supplied historical context

- The original Top 300 image shipped with TDL (Total DOS Launcher) and 8.3 short-name game folders under `E:\GAMES\<DOSNAME>\` because TDL required 8.3.
- When TDL was replaced by MyMenu, a **parallel** `E:\GAMES\MYMENU\<Long Pretty Name>\` tree was added containing only `AUTORUN.BAT` (which `CD`'d into the real `E:\GAMES\<DOSNAME>\` folder and ran its launcher) and a numbered `README (N).ANS` referenced via a centralised `GAMEANSI\` directory.
- That `MYMENU\` indirection + `GAMEANSI\readme (N).ans` numbered scheme was a **migration retrofit** to keep the existing TDL game payloads intact, NOT a MyMenu architectural requirement.
- **For greenfield builds we do NOT replicate that retrofit.** New builds use LFN folder names from the start, with `AUTORUN.BAT` and `README.ANS` inline in each game folder — matching the canonical `DOS_Shareware_MyMenu` reference pack pattern.
- A6's mining of the original VHDs is still in scope, but we only mine for **rules/patterns** (sound init, CD mounts, drive-letter rewrites, etc.) — not for layout decisions.


## Goal (this plan, MiSTer only)

A single, repeatable, cross-platform build flow such that:

1. User points ExoDOSConverter at the installed eXoDOS v6 collection at `G:\eXoDOS` (or wherever).
2. User selects games (single, or a multi-game pack) and target = MiSTer.
3. The converter:
   - generates per-game bats with all sound/CD/floppy/bootdisk/joystick/path/drive-letter conventions baked in (rules-based, generalised from Top300_updates **and** the original BOOT-DOS98 / games VHDs),
   - stages a complete single C:\ tree (DOS system files via dosforge boot mode + MyMenu front-end payload supplied by the user + GAMES tree organised by genre with **LFN directory names** = eXoDOS title),
   - **uses eXoDOS metadata for every label, description, folder name, and supporting file** — genre folders, per-game `README.ANS`, MyMenu entry titles, are all derived from `MS-DOS.xml` Notes/Genre/Title/Developer/Publisher/Year fields. No invented labels, no hand-curated lists.
   - shells out to `dosforge create` to produce **one bootable VHD** that contains DOS + MyMenu + GAMES on a single FAT volume,
   - leaves CD, **floppy**, and bootdisk files in sibling `cd/`, `floppy/`, `bootdisk/` companion folders next to the VHD (NOT inside the VHD — MiSTer's `imgset`/`imgtry` helpers reference them externally; `imgset ide10/ide11` (CDs), `imgset fdd0/fdd1` (floppies), `imgset ide00`/`imgset ide01` (bootdisks) all work the same way; a game can ship with any combination side-by-side).
4. The resulting `ao486/<packname>/` folder is drop-in for MiSTer's ao486 core.

Native PC + PicoGUS + PicoIDE is **out of scope for this plan** (follow-up plan after MiSTer is solid). The work should leave a clean seam for the Native PC backend to slot into later (helper-name abstraction for `imgset` vs PicoIDE equivalent).

## Architectural decisions

These are decisions for this revision; treat as load-bearing for all phases below.

1. **Metadata-first rule (NEW).** Anywhere the toolkit needs a human-readable string, folder name, description, sort key, or supporting file, it pulls from eXoDOS metadata first. Specifically:
   - **Display labels** (MyMenu entry name, README header, gamelist) come from `<Title>` (or `<SortTitle>` for ordering when present).
   - **Path components** (game folder name on VHD, genre folder name) use a sanitised form of `<Title>` and `<Genre>` via a single `sanitisePathComponent()` helper that:
     - **maps specific illegal chars to readable substitutes** (USER-CHOSEN, A7 finding):
       - `:`  → ` - ` (space-dash-space, preserves readability)
       - `?` `*` `|` → drop (delete entirely)
       - `<` `>` `"` `/` `\` → drop (delete entirely)
       - control chars (0x00–0x1f) → drop
     - transliterates common Unicode punctuation to ASCII (smart quotes → `'`, em-dash → `-`, ellipsis → `...`, accented Latin → unaccented, NBSP → space) BEFORE the illegal-char step,
     - collapses runs of whitespace to a single space, strips leading/trailing whitespace and trailing dots,
     - enforces a max component length (64 chars),
     - rejects Windows reserved names (`CON`, `PRN`, `AUX`, `NUL`, `COM1-9`, `LPT1-9`) — falls back to `dosname`,
     - case-folds for collision detection (FAT is case-insensitive),
     - **falls back to `dosname` (the 8.3 eXoDOS shortname, always present in `ApplicationPath`)** when the sanitised title is empty, colliding, or invalid. This fallback is a technical identity, not invented metadata.
   - Per-game `README.ANS` — generated from `<Notes>` + `<Developer>` + `<Publisher>` + `<ReleaseDate>` + `<Genre>` + `<Series>` + `<MaxPlayers>` + `<PlayMode>`. Rendered as 80-column CP437 text. **README.ANS placement is a hard A9 deliverable** — inline vs centralised will be decided by spike, not assumed.
   - Per-game manual lookup uses `<ManualPath>` (already done).
   - **Hardware hints from playlists** for the bat-rewrite rules engine — but **only as a fill-in**, never as an override of the source dosbox config. Precedence (highest → lowest):
     1. Per-game CSV override (`data/mister/overrides.csv`),
     2. Source eXoDOS dosbox bat / `config -set "mididevice=..."` line,
     3. eXoDOS Playlist membership, using sound-priority order: `MT-32 > Sound Canvas > Gravis Ultrasound > SB/AdLib (implicit default)` — chosen for fidelity (MT-32 is highest-quality and rare; SC GM is broad; GUS is specialised; SB is universal default and needs no special init). **A7 finding: 419 games (5.5%) tagged in BOTH MT-32 AND SC playlists** — the user has confirmed MT-32 wins by default. Games where this is wrong should be addressed by per-game override (level 1) in `data/mister/overrides.csv`.
     4. Hard default (`SB` / no init).
   - Video-platform playlists (`3dfx`, `PCjr`, `CGA Composite`, `REEL Magic`, `IBM Feature Card`) are recorded as **flags** on the game (informational + gating future Native PC compatibility), not as bat-rewrite triggers.
   - **Metadata validation report (NEW).** A precheck phase produces a per-pack report bucketed:
     - BUILD-BLOCKING: missing `<ApplicationPath>`, missing/missing-on-disk source folder, duplicate `<Title>`+`<dosname>` collision → skip game and report.
     - PATH-WARNING: invalid/empty `<Title>` → fall back to `dosname`, report.
     - FEATURE-WARNING: empty `<Notes>` (no README.ANS), missing `<Manual>`, unmapped `<Genre>` → omit feature, report.
     - AMBIGUOUS-HARDWARE: multiple sound-playlist memberships → resolved by precedence above, reported.
   - **No invented metadata.** Where eXoDOS metadata is missing, the toolkit either falls back to a deterministic technical identifier (e.g. `dosname`) or omits the feature; it never fabricates a user-facing value.
2. **Multi-view stub indirection (NEW — corrects earlier "genre subfolder" model).** MyMenu reads any directory tree live, so the build emits **one payload tree + N view trees**:
   - **Payload tree (one copy, matches eXoDOS shape):** `C:\GAMES\<dosname>\<game files>` — copied verbatim from `G:\eXoDOS\eXo\eXoDOS\!dos\<dosname>\`. The `<dosname>` (8.3-style eXoDOS internal id) is preserved so eXoDOS-baked paths in the games' own CFG/INI files keep working. Game payloads do NOT contain AUTORUN.BAT or README.ANS at the payload root — those live only in the view stubs.
   - **View trees (parallel, lightweight stubs):** `C:\<view-root>\<bucket>\<Long Title>\AUTORUN.BAT` + `C:\<view-root>\<bucket>\<Long Title>\README.ANS`. Each stub AUTORUN.BAT is ~10 lines: `@echo off`, `cd \GAMES\<dosname>`, then the rewritten launch sequence (mount CD, run game launcher, etc.). README.ANS is the full A8-spec ANSI metadata file. **Stub cost:** ~4 KB per game per view → 5 simultaneous views over 7667 games ≈ 150 MB total (negligible on 22 GB FAT32).
   - **Default view set (LOCKED via Checkpoint A pre-decision):** two views ship by default:
     1. **A-Z** — `C:\A-Z\<letter>\<Long Title>\` with buckets `A`-`Z` plus `0-9` for digit-starting titles (37 buckets). 7667 games / 37 ≈ 207 per bucket average; heavy letters (S, T) will be 600+, lightest (Q, X, Z) will be <50. Fine for MyMenu paging.
     2. **All Games flat** — `C:\All Games\<Long Title>\` — single flat directory with all 7667 stub folders. **Requires FAT32** (FAT16 subdir limit is 65k entries, FAT32 handles 7667 easily; MyMenu's listing scrolls fine). This view forces the DOS-version auto-rule to promote to `pcdos71` (FAT32) for any pack with >~500 games regardless of payload size.
   - **Other view candidates (NOT default, available via pack-config opt-in):** By Year (`C:\Year\<YYYY>\<Long Title>\`), By Genre (`C:\Genre\<bucket>\<Long Title>\`), By Playlist (`C:\Playlist\<playlist>\<Long Title>\`), By Source (`C:\Source\<Commercial|Freeware>\<Long Title>\`), By Developer, By Publisher, By Series.
   - **No view is mandatory.** Users can disable any view or add custom ones via pack config.
   - **A7 distribution analysis still useful** — informs whether a single genre bucket is too large, but no longer blocks anything (multi-view makes the problem moot — users who don't like Genre-Puzzle's 1223 entries just navigate via By Year or A-Z).
   - **README.ANS lives in EACH view stub** because MyMenu's `ReadMe=README.ANS` is resolved relative to the currently-selected entry's directory. The generated content is byte-identical across views for the same game (deterministic A8 generator). At ~2 KB × 5 views × 7667 games ≈ 75 MB, the duplication is cheap.
   - **MyMenu visibility** — each view-root gets its own `DRV =` line in `MYMENU.INI` so it appears as a top-level drive in MyMenu's F2 drives menu.
   - **REV 5 clarification — view stubs are MyMenu-only.** View stubs exist because MyMenu's free-form directory navigation needs a way to present multiple categorizations (A-Z, All Games, Year, etc.) over the same payload. TDL resolves game launches via its binary `FILES.IDX` (hash-keyed lookup, generated by `TDLindexer.py`), not via directory navigation, so it doesn't need or use view stubs. When `misterLauncher=tdl`, the build emits payload at `C:\GAMES\<dosname>\` + the TDL runtime + indexes, and skips view-tree emission entirely. When `misterLauncher=mymenu`, payload + view stubs both staged. When `misterLauncher=none` (single_game_mode), neither — just `C:\GAMES\<dosname>\` and a direct AUTOEXEC.
3. **Single VHD.** One VHD, one FAT volume. Layout (UPDATED for multi-view stub model):
   - `C:\` (root): `AUTOEXEC.BAT`, `FDCONFIG.SYS` (or `CONFIG.SYS` per DOS chosen), `COMMAND.COM`-equivalent
   - `C:\FDOS\` or `C:\DOS\` (per DOS chosen by dosforge `--boot-mode`)
   - `C:\UTILS\` — MiSTer helper utilities: `IMGTRY.BAT`, `IMGRESET.BAT`, `JCHOICE.EXE`, `MT32-PI.EXE`, `MPUCTL.EXE`, `BLACKOUT\`, `4DOS\`, `DOSLFNM.COM`, etc. (sourced from user-supplied MyMenu payload + `Top300_updates/utils/` reference)
   - `C:\MYMENU\` — MyMenu binaries (`MYMENU.EXE`, `MYMENU.INI`, etc.)
   - `C:\GAMES\<dosname>\<game files>` — payload only (one copy per game, eXoDOS-shaped, no AUTORUN/README at payload root)
   - `C:\<view-root>\<bucket>\<Long Title>\AUTORUN.BAT` + `README.ANS` — view stubs (one set per enabled view; see Architectural Decision #2)
4. **LFN on by default.** `DOSLFNM.COM` loaded INSTALLHIGH in CONFIG.SYS so MyMenu and the generated bats can navigate full-name folders.
5. **High-memory loading discipline.** Every DOS template uses `DOS=HIGH,UMB`, `DOSDATA=UMB`, `DEVICEHIGH=` for drivers, `INSTALLHIGH=` for installables, and `LOADHIGH` (`LH`) for any TSR launched from AUTOEXEC.BAT or per-game bats. Conventional memory is the precious resource.
6. **TDL and MyMenu are both first-class launcher options (REV 5 — replaces "TDL is dead").** User selects at convert time via `misterLauncher` config (Decision #11). TDL uses 8.3 DOSNAME folders and a generated binary index (`FILES.IDX` + `TITLES.IDX` via `ExoDOSConverter/TDLindexer.py` — already in the converter, written by Trixter, currently orphaned and re-wired in Phase D8). MyMenu uses LFN folder names + view-stub indirection (Decision #2) + `README.ANS` preview. Same single `C:\GAMES\<dosname>\` payload satisfies both — they only differ in front-end binary + index/config files + AUTOEXEC.BAT auto-launch target. **Iterative rule-development and Phase F regression run in TDL mode exclusively** (folder names match original Top 300 ground truth byte-for-byte → clean diff). **Shipping default after Phase F clean: MyMenu** (TDL remains opt-in, verified path stays available).
7. **External media unchanged.** CDs/floppies/bootdisks remain external next to the VHD in `cd/`, `floppy/`, `bootdisk/` companions and mount via `imgset`/`imgtry`. They do NOT count toward VHD size budget.

7a. **Payload-tree output layout (NEW, 2026-06-03 user rule).** The converter writes a structured output directory the dosforge step then hydrates. Two strictly-separate sibling trees:
    ```
    out/<packname>/
      vhd-root/                   ← dosforge --hydrate-from=vhd-root/ → C:\
        AUTOEXEC.BAT
        CONFIG.SYS (or FDCONFIG.SYS)
        DOS/ or FDOS/             (per DOS chosen)
        UTILS/
        MYMENU/                   (mymenu_mode only)
        GAMES/<dosname>/...       (game payloads, eXoDOS-shaped)
        <view-root>/...           (mymenu_mode only)
      media/
        cd/<dosname>/<image>.{cue,chd,iso,img,bin}
        floppy/<dosname>/<image>.img
        bootdisk/<dosname>/<image>.img
    ```
    `vhd-root/` is the ONLY thing fed to dosforge. `media/` stays next to the VHD on MiSTer SD card; the generated AUTORUN.BAT lines reference `/cd/<dosname>/…`, `/floppy/<dosname>/…`, `/bootdisk/<dosname>/…` paths relative to the MiSTer external mount point. Nothing in `media/` ever enters the VHD image. The converter can produce this layout even when dosforge isn't installed yet — useful for inspection and incremental testing.
8. **DOS version auto-rule (TIGHTENED).** Default `msdos622` (or `freedos` if that's what the user-supplied dosassets contain); promote to `pcdos71` (FAT32) when ANY of the following thresholds are exceeded:
   - staged C:\ payload size > ~1.9 GiB, OR
   - estimated FAT16 root-directory entries > ~480 (LFN consumes ~1 slot per 13 chars + 1 for the 8.3 alias, and we cap root at 512 with safety margin), OR
   - any single directory > ~4000 entries (FAT16 performance cliff), OR
   - total path length anywhere > 64 chars from `C:\`.
   User can override per-pack. CDs/floppies/bootdisks do NOT count toward this budget.
9. **Drive letters in bats (REV 5 — softened).** Original Top 300's 2-VHD layout (OS on C:, games on E:, CDs on D:) caused all the `E:\GAMES\…` rewrite complexity. That layout is retired (Decision #3). eXoDOS source bats already use `C:\` (games) and `D:\` (CDs), which matches the new single-VHD layout natively. → **The bat-rewrite engine emits source drive letters unchanged at conversion time** (no rewrite, no remapping). The `E:\GAMES\…` → `C:\GAMES\…` normalisation rule survives only as a **comparison-normalisation helper** used by the Phase F diff harness when ingesting Top300_updates ground-truth bats (which were E:-shaped because Top300 ran on the retired 2-VHD layout). CD/floppy drive letters (typically `d:`, `f:`, `g:`, `a:`) are dynamic mount targets in both layouts — untouched.

11. **Launcher selection via `misterLauncher` config knob (REV 5 — replaces single-game-pack-skips-MyMenu rule).** User picks at convert time. Three values:
    - **`tdl`** — Stage TDL runtime payload + generated `FILES.IDX`/`TITLES.IDX`/`HANDLERS.INI` + AUTOEXEC.BAT auto-launches `TDLEXEC.BAT`. Folders are 8.3 DOSNAMEs (TDL constraint). View stubs skipped.
    - **`mymenu`** — Stage MyMenu runtime payload + per-game view stubs (Decision #2) + `README.ANS` files + AUTOEXEC.BAT auto-launches `MENU.BAT`. Folders are LFN sanitised titles in the view stubs (payload at `C:\GAMES\<dosname>\` is still 8.3-ish so eXoDOS-baked paths in the games' own CFG/INI files keep working).
    - **`none`** (single_game_mode) — Auto-selected when N==1 regardless of user choice; the single game lives at `C:\GAMES\<dosname>\` and AUTOEXEC.BAT calls the eXoDOS-style launcher bat directly (`<dosname>.bat` showing the sound-card selection menu). User experience matches eXoDOS verbatim: boot → sound-card menu → game.
    - **Default:** `mymenu` for shipping users. **During rule-development (Phases B/C/D/F) the iterative builds and Phase F regression run exclusively in `tdl` mode** so the converter's output folder names match the original Top 300 ground truth byte-for-byte → clean diff (see Decision #6 and Phase F).
    - **Detection of single_game_mode:** number of selected games == 1 at converter dispatch time; overrides the user's launcher choice.
    - **Implication for spec:** the rules engine (Phase D) emits three output modes — `tdl_mode`, `mymenu_mode`, `single_game_mode`. Same rule library + same payload tree; only the front-end binary + view-tree + AUTOEXEC.BAT tail vary.
    - **Multi-launcher staging:** out of scope for v1. One launcher per pack. Users wanting both TDL and MyMenu build two packs.

12. **MiSTer CPU ceiling = 486SX/66 MHz (NEW, 2026-06-03 user rule).** The AO486 core tops out at a 486SX-equivalent. Games requiring Pentium-class CPU are **excluded from MiSTer scope at game-selection time** (NOT at build time — they never get into a pack). This rule is **MiSTer-only**; the future Native-PC + PicoGUS + PicoIDE backend has no such limit.
    - **Auto-detection signals (from per-game `dosbox.conf`, scanned across full eXoDOS v6 on 2026-06-03):**
      - `cycles=max` (5.6% / 431 games) → EXCLUDE (Pentium-class throttle)
      - `cycles=<bare>` ≥ 25000 (13.3% / 1022 games) → EXCLUDE
      - `cputype=pentium`, `pentium_slow`, `pentium_mmx` (21 games) → EXCLUDE
      - `cycles=auto` (50.7% / 3886 games) → INCLUDE (DOSBox auto adapts; safe default for 486-era)
      - `cycles=<bare>` < 25000 (11.7% + 17.9% = 29.6% / 2266 games) → INCLUDE (XT/286/386/486-class)
      - `cycles=fixed <N>` (5 games) → INCLUDE if N<25000
      - `cputype=386*`, `486_slow`, `auto`, `normal`, empty (>99% of games) → INCLUDE
      - Missing `dosbox.conf` (0.7% / 55 games) → REVIEW (likely native-DOS or installer-broken)
    - **Net estimate: ~1450 / 7666 games (~19%) excluded from MiSTer scope; ~6216 / 7666 (~81%) eligible.**
    - **Manual override:** `data/mister/overrides.csv` column `__force_mister_include: true` lets a power-user opt a Pentium-class game in anyway (they accept the responsibility for slow performance / broken-ness).
    - **Manual exclusion:** `__force_mister_exclude: true` for games that pass auto-detection but are known broken on AO486 (the canonical `DOS_Shareware_MyMenu` reference pack has a `-Broken in AO486\` sort-prefix folder hinting prior art for such a list).
    - **Reporting:** the precheck phase emits `MISTER-CPU-EXCLUDE` lines per excluded game in the build report so the user sees what was filtered and why.
    - **Implementation site:** filter applied in the converter's game-list builder BEFORE staging starts, so excluded games never appear in the pack, never get view stubs, never count toward payload size.

10. **Hardcoded install-path games — log, don't pre-empt (NEW, user policy).** Some legacy DOS games (Sierra installers, WC3, T7G, TIECD, COKTEL, SCREAMER, etc.) write `C:\<GAME>\` into a CFG/INI/registry at install time and refuse to run if their working dir doesn't match. The original Top300 worked around this by installing those 11 games at the VHD root (`C:\ALBION\`, `C:\WC3\`, etc.) instead of under `GAMES\`. **Policy for the new converter:** trust eXoDOS — it has already pre-processed/patched these games to work from its standard `eXo\eXoDOS\!dos\<dosname>\` layout. Stage every game under `C:\GAMES\<Genre>\<Title>\` uniformly. We do NOT pre-emptively replicate the C:\ root-install pattern. Detection happens in two complementary places:
    - **Phase D pre-flight scan (automated, cheap).** Before staging a game's payload, grep its CFG/INI/CMD/PIF files for hardcoded `C:\` references. Anything matching `C:\<TOKEN>\` where `<TOKEN>` is not in the allowlist (`GAMES`, `UTILS`, `DOS`, `FDOS`, `MYMENU`, `WINDOWS`) emits a HARDPATH-WARNING line in the per-pack build report, naming the game and the offending file+line. The game still stages normally — the warning just tells the user to test it first.
    - **Phase E game-testing harness (manual on first run, persisted).** When a game fails on first launch (boot screen → error → exit), the user records it in `data/mister/overrides.csv` with a `__force_root_install: true` flag. The next build moves that game to `C:\<Title>\` and rewrites its AUTORUN.BAT to `cd \<Title>` instead of `cd \GAMES\<Genre>\<Title>`. Rare escape hatch; default is the uniform layout.
    - **Negative finding to record:** if zero games trigger HARDPATH-WARNING across a full eXoDOS v6 conversion, the override mechanism is documented for completeness but never used in practice.

## Approach (phased)

### Phase A — Analysis & baseline (REORDERED: blocking spikes first)

The order of A1-A10 below reflects dependency: spikes that gate later design decisions run first. A9 (MyMenu layout) and A7 (genre distribution) and A8 (README.ANS spec) are upstream blockers for the rest of the plan.

- **A9 (BLOCKER, runs first). MyMenu layout spike.** RESOLVED via inspection of the canonical `DOS_Shareware_MyMenu` reference pack + user-supplied historical context. Findings:
  - **README.ANS is inline.** `MYMENU.INI` line `ReadMe=README.ANS` (single global key). MyMenu looks for a file named `README.ANS` in the same directory as the entry being previewed. Verified by inspecting `GAMES\DOOM\README.ANS`, `GAMES\Commander Keen 1\README.ANS`, etc. — every game folder in the reference pack has its own inline file. **No central registry, no numbered files.**
  - **Two-level navigation works.** Verified by `GAMES\-Genre Examples\Action\Abuse\` and `GAMES\-Genre Examples\MIDI Games\Doom\` in the reference pack — MyMenu walks subdirectories naturally with `DOAUTOSELECT=F` (manual select) or `DOAUTOSELECT=T` (auto-run on entry).
  - **Sort-prefix trick.** Folders starting with `-` (e.g. `-Genre Examples`, `-Demo Scene`, `-Broken in AO486`, `-New Potential Adds`) sort to the top because of `DoAutoSort=T` (files-before-dirs + ASCII sort puts `-` before letters). We will not use this — our top-level is `GAMES\<Genre>\<Title>\` with no sort prefix needed.
  - **Why Top300 used `GAMEANSI\readme (N).ans` numbered scheme** — REVISED EXPLANATION. Originally I thought this was a TDL→MyMenu migration hack. The user later corrected this: **the MyMenu indirection pattern is in fact the correct way to use MyMenu** for arbitrary metadata-driven navigation — see Architectural Decision #2 (multi-view stub indirection). What Top300 did right: parallel view tree pointing back to actual game folders. What Top300 did suboptimally: a single centralised `GAMEANSI\readme (N).ans` numbered scheme instead of one inline `README.ANS` per stub. The new converter adopts the indirection pattern wholesale and puts `README.ANS` inline in each stub directory (matching the canonical `DOS_Shareware_MyMenu` reference pack).
  - **Stub layout used everywhere (LOCKED per Architectural Decision #2):**
    ```
    C:\GAMES\<dosname>\<game files>                              ← payload (one copy)
    C:\<view-root>\<bucket>\<Long Title>\AUTORUN.BAT             ← stub (per view)
    C:\<view-root>\<bucket>\<Long Title>\README.ANS              ← per-stub ANSI
    ```
    Stub AUTORUN.BAT pattern (~10 lines):
    ```
    @echo off
    cd \GAMES\<dosname>
    <CD/floppy mount lines via imgtry, per A6-R1>
    <launcher invocation, e.g. call run.bat>
    @jchoice
    ```
  - Output: A9 is closed without a build-and-stage spike. Findings recorded inline in this section + verified against `DOS_Shareware_MyMenu\MYMENU\MYMENU.INI` and the reference game folders. **A8 (README.ANS spec) is unblocked.**

- **A7 (BLOCKER). eXoDOS metadata + genre distribution analysis.** ✅ COMPLETE. Stream `G:\eXoDOS\xml\all\MS-DOS.xml` (37 MB) and produce a full distribution report. Analyser at `session-state/files/a7_metadata_report.py`; full report at `session-state/files/a7_metadata_report.txt`. Key findings on the full eXoDOS v6 collection (**7667 games**):
  - **Genre acceptance: PASS on both criteria.** Largest canonical bucket = `Puzzle` 1223 / 7667 = 15.95% (threshold ≤50%). `Unknown` bucket = 69 / 7667 = 0.90% (threshold <5%). Genre subfolder layout is APPROVED for v1.
  - **16 healthy buckets**, all >0.2%, smooth distribution: Puzzle 16%, Adventure-Visual 14%, Strategy-Management 10%, ShootEmUp 9%, Action-Adventure 8%, Platform 7%, Misc 7%, Simulation 6%, RPG 6%, Sports 6%, Racing 3%, BeatEmUp 3%, Gun-FPS 3%, Pinball 0.7%, Tools 0.2%, Unknown 0.9%.
  - **48 raw `<Genre>` values are unmapped** in `GENRE_MAPPER` (most are eXoDOS v6 schema drift: compound values like `Racing & Driving`, `Sports / Football`, `Board Game / Chess`, `Shooter / Scrolling shoot'em up`, `Paddle & Pong`, `Quiz`, `Education`, `Application / Screensaver`). The `startswith()` fallback + multi-genre rules catch most, so only 70 games actually land in `Unknown`. Phase D task: extend `GENRE_MAPPER` with these compound values (mechanical mapping — `Sports / *` → SPORTS, `Board Game / *` → PUZZLE, `Paddle & Pong` → ACTION_ADVENTURE, etc.). Will not block A-checkpoint.
  - **Title sanitisation hits 1214 games (15.8%)** — almost all triggered by a single `:` in titles like `The Bard's Tale: Tales of the Unknown`. **RESOLVED:** user chose readable substitution — `:` → ` - `, drop `?` / `*` / `|` / `<` / `>` / `"` / `/` / `\`. So `The Bard's Tale: Tales of the Unknown` → `The Bard's Tale - Tales of the Unknown`.
  - **Case-folded title collisions: 3 trivial groups** (Enigma86/96, Escape94/99, jeapnse/JeopSp88). All resolve cleanly via the `dosname` fallback in the sanitisation policy. No special action needed.
  - **Metadata field presence: excellent.** 0% missing `<ReleaseDate>`, 0.01% missing `<Genre>`/`<Developer>`, 0.05% missing `<Publisher>`, 0.21% missing `<Notes>`. The metadata-first rule is well-supported by the data.
  - **419 games (5.5%) belong to BOTH MT-32 AND Sound Canvas playlists** — this is the *real* ambiguous-hardware bucket. **RESOLVED:** user confirmed `MT-32 > Sound Canvas` default. Games that should differ must be addressed via per-game override in `data/mister/overrides.csv`.
  - **Playlist totals (for reference):** MT-32 = 890 games, Sound Canvas = 550, GUS = 70, IBM Feature Card = 16, 3DFX = 29, PCjr = 59, CGA Composite = 231, Printer Support = 9, REEL Magic = 8, Remote Multiplayer = 328.
  - **`<Source>` distribution:** Commercial 4355 / Freeware 3308 / (empty) 4. **`<MaxPlayers>` heavily skewed single-player** (5643 / 7667 = 73.6%) — confirms joystick auto-inject from `<MaxPlayers>` would mostly do nothing useful; restriction to source/override is correct.
  - **`<PlayMode>` distribution:** Single Player 5763, Multiplayer 914, Multiplayer; Single Player 455 — the README.ANS layout can show this verbatim.
  - **A7 open decisions for Checkpoint A:** ALL RESOLVED.
    1. ✅ Sound-precedence default `MT-32 > Sound Canvas` confirmed by user (per-game disagreements addressed via `data/mister/overrides.csv`).
    2. ✅ Sanitisation policy: `:` → ` - `, drop `?` / `*` / `|` / `<` / `>` / `"` / `/` / `\` (user-chosen).
    3. (Phase D, non-blocking) Extend `GENRE_MAPPER` to cover the 48 unmapped compound values.

- **A8 (BLOCKER, depends on A7 + A9). README.ANS specification.** ✅ DEFINED. A9 confirmed inline `README.ANS` placement; A7 confirmed metadata is comprehensive (99%+ field presence). **Concrete spec (locked):**
  - **Canvas:** 80 columns × ≤25 visible rows (default DOS text-mode size; MyMenu renders fullscreen on preview). One trailing newline. Always ends with `[0m` reset.
  - **Encoding:** CP437 with `errors='replace'`. Line endings = CRLF. No BOM. Output is byte-identical for identical input (no timestamps).
  - **Sanitisation pipeline (USER-CONFIRMED, in this exact order):**
    1. Strip ALL ASCII control characters except `\t` (0x09), `\n` (0x0A), `\r` (0x0D). No `ESC` (0x1B) — metadata cannot inject our own escapes.
    2. Transliterate Unicode punctuation to ASCII (smart quotes → `'`, em-dash/en-dash → `-`, ellipsis → `...`, NBSP → space, common accented Latin → unaccented).
    3. Collapse runs of whitespace within paragraphs; preserve blank-line paragraph separators.
    4. Word-wrap `<Notes>` to 76 cols (room for 2-char left margin inside the box).
    5. Hard-cap body to **18 wrapped lines** (~2.0 KB ASCII payload, fits well under the typical 2-4 KB hand-made README envelope). If truncated, append `[...]` marker on the next line.
    6. CP437-encode at the very end. Log any character that needed replacement, per game.
  - **Layout template (all box-drawing chars are CP437):**
    ```
    +-- row 1: top border (double-line, cols 1-80) ---+
    | row 2: Title (cyan bold), centred, max 76 chars |
    +-- row 3: separator (single-line) ----------------+
    | row 4: Year:<y>  Genre:<g>  Source:<s>          |
    | row 5: Developer: <developer>                    |
    | row 6: Publisher: <publisher>                    |
    | row 7: Players: <maxplayers>  Mode: <playmode>  |
    +-- row 8: separator (single-line) ----------------+
    | rows 9-26: Notes body, word-wrapped to 76 cols   |
    +-- row 27 (or wherever body ends): footer --------+
    | Series: <semicolon-list, truncated to 76 cols>   |
    +-- row N: bottom border (double-line) ------------+
    ```
  - **Colour scheme (ANSI 16-colour, safe palette):**
    - Background: black (`[40m`)
    - Borders: bright white (`[1;37m`)
    - Title: bright cyan (`[1;36m`)
    - Field labels (`Year:`, `Developer:` etc.): bright yellow (`[1;33m`)
    - Field values: white (`[0;37m`)
    - Body (Notes): white (`[0;37m`)
    - Footer (Series): grey/dim (`[0;37m`)
    - Always reset between cells; always `[0m` at end.
  - **Fallback rules (NEW from A7 metadata-presence findings):**
    - Missing `<Notes>`: omit the body section entirely; close box after the info block. (16 games / 0.21%.)
    - Missing `<Developer>`/`<Publisher>`/`<MaxPlayers>`/`<PlayMode>`: show `n/a` for that field, keep the row.
    - Missing `<Genre>`: show `(unclassified)` in the Genre slot. (1 game.)
    - Missing `<Source>`/`<Series>`: omit that field/footer row.
  - **Deterministic truncation marker:** `[...] (description truncated, see manual)` on the last line when body exceeds 18 lines.
  - **Sample renders (deliverable):** generate `README.ANS` for 4 games covering: (a) short Notes (Commander Keen 1-ish), (b) long Notes >2 KB (Ultima Underworld-ish), (c) Notes with Unicode punctuation (smart quotes), (d) empty Notes. Save to `session-state/files/sample_readmeans/`.
  - **Implementation note:** prototype lives at `session-state/files/mistereadmeans_proto.py` and is hand-runnable against `G:\eXoDOS\xml\all\MS-DOS.xml`; the production module `ExoDOSConverter/mistereadmeans.py` is built in Phase D3a.

- **A1.** ✅ COMPLETE. Inventoried existing MiSTer flow end-to-end: 9-stage pipeline from `main.py`/`exotui.py` entry → `ExoConverter.convertGames` (`exoconverter.py:41-100`) → `GameGenerator.convertGame` (`gamegenerator.py:67-76`) → `__postConversionForMister__` (`gamegenerator.py:267-320`) → `mister.batsAndMounts` (`mister.py:35-70`) + `convertImgMount`/`convertMount`/`convertBoot`/`handleRunBat`/`convertSoundConfig` → `mymenupacker.copySupportZips`+`extractFrontend` → `Ao486VhdBuilder.build` (`ao486vhd.py:34-140`). Hardcoded artefacts: `mister.removeUnusedCds` dict (mister.py:13-32), `mister.handleRunBat` dict (mister.py:80-90), `lists.gamesWithRunBatHandling`, `commandhandler.py:94` Carmaged exception, `gamegenerator.py:125-137` SWTieCD stub, `gamegenerator.py:94-121` needsFirstGame map. All captured as R21-R24 retirement targets in `ExoDOSConverter/AUTOMATION_RULES.md`.

- **A2.** ✅ COMPLETE. Cataloged 35 OS-coupling sites across the codebase. Key categories:
  - **Hardcoded user paths (3 sites):** `ao486vhd.py:300-304, 331-333` (`/home/shawn/exodos-build`, `/mnt`, `/media/$USER`, `/run/media/$USER`).
  - **Linux-only tool invocations (9 sites in ao486vhd.py):** `mdir`, `fatresize`, `qemu-img`, `sfdisk`, `mformat`, `mcopy`, `mattrib` — all retired in Phase C by `DosForgeVhdBuilder` replacement.
  - **Path-separator assumptions (9 sites):** `mister.py:188-200, 225-267`, `commandhandler.py:69-200`, `gamegenerator.py:60-61`, `metadatahandler.py:70-80`, `util.py:291`. Centralised via R25.
  - **Platform branches (7 sites):** `util.py:155-360`, `commandhandler.py:173-175`, `metadatahandler.py:139-144`, `exogui.py:43-44`. Consolidated via R28.
  - **Line endings (correct already in mister.py:37/77/281/339; needs fix in ao486vhd.py:211-236).** R29.
  - **Case-sensitivity (mister.py:57-59 game list lookup).** R30.
  - **Note:** No literal dual-partition `sfdisk` script found — current code writes single-partition (`ao486vhd.py:418-423, 474-479`); refactor target unchanged.

- **A3.** ✅ COMPLETE (with full-collection re-scan 2026-06-03). Initial mining of `session-state/files/autorun_dump.txt` (Top300_updates curated subset, 286 games) identified 12 pattern buckets; **full eXoDOS v6 mount-type scan** (7666 dosbox.conf files) refined the universe:
  - **CD-mount frequency (R1):** 1220/7666 games (15.9%) need CD mount across full collection — NOT the 45% the curated Top300 subset suggested. 6446 games (84.1%) have no CD at all. Image-count breakdown: 1132 single-CD / 53 two-CD / 35 three-to-nine-CD. **Two multi-disc patterns identified (R1a, R1b):** Pattern A = disc-swap on single drive letter (Ctrl-F4 style, ~85% of multi-disc) maps cleanly to imgtry; Pattern B = multi-drive expansion content (e.g. Links LS 1997 with 9 images across 7 drives) is constrained by AO486's 2-CD-slot limit and needs `__multi_drive_cd_swap` override + helper bat (see Phase D pre-flight task).
  - **Floppy frequency (R-Floppy):** 121/7666 games (1.6%) need floppy mount. Mechanical rule.
  - **Boot frequency (R-Boot):** 16/7666 games (0.2%) use boot cmd, 2 use hdd imgmount. P3 — most are Windows 3.1/95 titles outside AO486 scope.
  - **R2 @jchoice / R5 cd-chain-collapse / R4 @echo off** remain universal (P0) — apply to every stub regardless of CD presence.
  - **Subst (R15) / sysctl (R16) / custom helpers (R17) / DOS4GW (R18) / REM (R19)** all remain P2/P3 escape-hatch territory at <6% each.
  - All findings synthesised into `ExoDOSConverter/AUTOMATION_RULES.md` R1, R1a, R1b, R1c, R-Floppy, R-Boot.
- **A4. ✅ Checkpoint A spec READY (Rev 2 with full-collection numbers).** `ExoDOSConverter/AUTOMATION_RULES.md` (commit pending) committed and pushed. Awaiting user review per the 6-step checklist defined here.
- **A5. BOOT-DOS98 VHD inventory.** ✅ COMPLETE. Mounted via 7-Zip layered-archive reader (no admin needed). **Content: PC-DOS 7.10 installer leftover state only — no TDL, no `\UTILS\`, no helpers, no MyMenu, no game-launching artefacts.** Root has stock DOS files (`AUTOEXEC.BAT` 753 B SMARTDRV scaffold, `CONFIG.SYS` 160 B basic HIMEM+DOS=HIGH,UMB, `COMMAND.COM`, `IBMBIO.COM`, `IBMDOS.COM`, `SETVER.EXE`); `DOS\` has the kernel utilities (HIMEM.SYS, SMARTDRV, FORMAT, MEM, MSCDEX, etc.). **A5 implication:** the single-VHD architectural decision is validated — there's nothing to carry forward from BOOT-DOS98 beyond what dosforge's `--boot-mode pcdos71` already provides. All Top300 customisation lived on the games VHD; this VHD is just stock DOS. Full report at `session-state/files/a5_a6_vhd_mining_report.md`.

- **A6. Games VHD inventory.** ✅ COMPLETE. 22 GB FAT32 partition (label `TOP300`) extracted and diffed against `Top300_updates/`. Full report at `session-state/files/a5_a6_vhd_mining_report.md`. **Key findings:**
  - **Layout:** 11 root-installed game dirs (ALBION/, COKTEL/, INDY256/, SCREAMER/, SIERRA/, T7G/, TIECD/, TIM2/, WC3/, WINTER/, THEME.CD/) sit outside `games/` because they had **hardcoded install-path requirements** (CFG/INI/registry entries baked-in at install time pointing to `C:\<GAME>\`). User policy: trust eXoDOS pre-processing, stage all games uniformly under `C:\GAMES\<Genre>\<Title>\`, log any HARDPATH-WARNINGs from the Phase D pre-flight scan, escape-hatch via `__force_root_install` override on test failure (see Architectural Decision #10). `games/` holds the 302 TDL-managed games; `utils/` has the canonical helpers; `files/` is TDL metadata cache; `ADDOS/` is **AfterDOS screensaver** (.ADD modules — cosmetic, NOT a MyMenu retrofit, NOT migrated); root TDL artefacts (TDL.EXE, HANDLERS.INI, TDLEXEC.BAT, TDLRESET.BAT, RUNME.BAT, TDL.INI, TITLES.*) all retired.
  - **`utils/` helpers (migrate to new VHD's `C:\UTILS\`):** `imgset.exe` (THE mount helper), `SYSCTL.COM` (MiSTer L1/L2 cache toggle), `SBCTL.EXE` (Sound Blaster control), `IMG2DSK.COM`, `4F.COM` (file manager), `PICTVIEW/`, `WBAT/`, `LIST.COM`, `TV.EXE`, `CWSDPMI.EXE`, plus the Top300_updates `utils/` superset which adds `4dos/`, `blackout/`, `dn/` `dn2/` (DOS Navigator), `freebb12/`, `HXRT/`, `univbe/`, `UNIVBE51/`, `vc/` (Volkov Commander).
  - **TDL naming convention (300/300 games):** `1_Start.bat`, `3_Setup.bat`, `4_Edit.bat` per game, plus optional `run.bat` (203 games), `network.bat` (53), and per-game installer helpers.
  - **Source-control delta (SHA256, all 299 overlapping games):**

    | File         | Total | Same | Differ | OnlyVhd |
    |--------------|------:|-----:|-------:|--------:|
    | 1_Start.bat  |   299 |  132 |    167 |       3 |
    | 3_Setup.bat  |   299 |    0 |    299 |       0 |
    | 4_Edit.bat   |   299 |  299 |      0 |       0 |

    132/299 (44%) have IDENTICAL 1_Start.bat (so original VHD baseline IS canonical for these — no hidden rules). 4_Edit.bat is universally unchanged. 3_Setup.bat is universally different but for a **trivial mechanical reason** (R2 below).
  - **Patterns extracted for the rules engine:**
    - **R1 — Universal CD migration to CHD-fallback (rules-engine MUST emit).** Every CD game's `imgset ide10 "<iso>"` was rewritten to `CALL imgtry ide10 D "<chd>" "<iso>"`. Phase D bat emitter must produce `imgtry` not `imgset`, with source-priority chain `.chd > .cue > .iso > .img`. Apply identically to ide11, fdd0/fdd1, ide00/ide01.
    - **R2 — Universal `pause` → `@jchoice` substitution (rules-engine MUST emit).** This is the *only* difference in 3_Setup.bat for 300/300 games, and accounts for many 1_Start.bat diffs too. Phase D bat emitter MUST never emit bare `pause`; always emit `@jchoice` (joystick-friendly any-key prompt). Applies to ALL generated DOS bats.
    - **R3 — First-run-fix sentinel pattern (DESCENT1 et al.) — NOT migrated.** Some games had post-hoc payload-repair routines (`IF NOT EXIST FIXED.TXT GOTO FIXGAME` → xcopy missing files from CD → drop sentinel). These exist to repair broken Top300 payloads; new builds staged fresh from `G:\eXoDOS\eXo\eXoDOS\!dos\<dosname>\` don't need them. Recorded for context only.
    - **R4 — `@echo off` cosmetic.** Phase D bat emitter ALWAYS emits `@echo off` as the first line of every generated bat (already standard).
  - **Negative findings (useful for scoping):**
    - **No baked-in sound-init layer.** No Top300-injected sound rules in 1_Start.bat — sound init comes from per-game dosbox config + Playlist hints per Architectural Decision #1 precedence; the rules engine doesn't need to chase a hidden Top300 sound convention.
    - **No SYSCTL/L1-L2 toggles in per-game launchers** — those live in BOOT-DOS98 boot scripts, which we replace wholesale with dosforge templates.
    - **No JCHOICE.EXE joystick-init invocations in 1_Start.bat for any of the 300 games** — only `@jchoice` as a press-any-key (the same binary, different mode). Confirms the plan's restraint on auto-injecting joystick prompts.
  - **A6 top-line conclusion:** Top300_updates IS the canonical rule source. The 44%-identical baseline confirms there is NOT a hidden pool of VHD-baked rules outside source control — the only VHD-only patterns (R1 CHD migration, R2 pause→@jchoice) are mechanical and universal, and BOTH are now captured as Phase D rules. **No further VHD spelunking required**; A3's mining of `autorun_dump.txt` is the authoritative additional input for game-launcher patterns.
- **A10.** Synthesise A1+A2+A3+A4+A5+A6+A7+A8+A9 into `ExoDOSConverter/AUTOMATION_RULES.md` (in-repo so it ships with the code). Each rule has: trigger condition, input example, output example, citation back to source file.
- **Checkpoint A**: present the rules spec to the user before any code changes. ~15–30 min skim review on user side. **Concrete review checklist:**
  1. **A5+A6 VHD findings** (open `session-state/files/a5_a6_vhd_mining_report.md`): confirm 4 extracted rules (R1 imgset→imgtry, R2 pause→@jchoice, R3 FIXED.TXT not-migrated, R4 @echo off) match user's memory of hand-edits. Flag any 5th rule. Confirm 11 root-installed games can flatten under `games\` on new VHD. Confirm AfterDOS (`ADDOS\`) drop is fine.
  2. **A7 genre distribution** (open `session-state/files/a7_metadata_report.txt`): confirm 16 bucket sizes feel right. Spot-check 1–2 raw genre values in the Top 30 mapping. Confirm MT-32>SC default is acceptable.
  3. **A8 README.ANS samples** (open in `cmd.exe` with `type C:\Projects\ExoDosToolkit\samples\readmeans\*.ans`): verify box layout, truncation marker on DOOM, Unicode handling on Battle Insects, empty-Notes graceful on EGA-Solitaire.
  4. **A9 MyMenu layout**: confirm `C:\GAMES\<Genre>\<Title>\AUTORUN.BAT` + inline README.ANS is desired; confirm no TDL→MyMenu indirection retrofit needed for greenfield builds; confirm two-level genre nav (not flat, not three-level).
  5. **Architectural decisions** (yes/no per knob): single VHD, genre subfolders default-on, sound precedence chain, sanitisation map, joystick restraint, LFN+HIGH-memory mandatory.
  6. **AUTOMATION_RULES.md** (open `ExoDOSConverter/AUTOMATION_RULES.md` after A10): each rule has trigger/input/output/citation; spot-check 3 random rules against source.

  **Outcomes:** green light (proceed to Phase B) | adjustments (update plan + re-present) | architectural change (Rev 5 plan).

### Test-Build Loop — t1 baseline (COMPLETE 2026-06-03)

Run the EXISTING ExoDOSConverter against the locked 5-game pack to capture
the BEFORE shape we'll compare future builds against. Headless invocation via
`baseline/runner.py` (drives `ExoAppState` directly).

**Pack:** Prince89, CKeen4, DOOM, WC, 7thguest (see Architectural Decision #12 R-CPU — all confirmed 486-safe).
**Run time:** 19 seconds (zips already present locally; no downloads).
**Output location:** `C:\Projects\ExoDosToolkit\out\baseline-001\` (raw)
+ `out/baseline-001-reshaped/` (vhd-root + media split via `baseline/reshape.py`).

**Baseline layout produced by existing converter:**
```
out/baseline-001/
  games/<Long Title>/             ← 88.6 MB
    autorun.bat                   ← 2-line wrapper: @echo off + call 1_Start.bat
    1_Start.bat                   ← real launcher with imgset + cd + call run
    [game payload files]
  mymenu/                          ← 18.2 MB (MYMENU.EXE/INI + utils + scrsaver)
  manuals/                        ← 48.3 MB (5 PDFs)
  ao486/
    cd/<dosname>/                 ← 1154.9 MB (the actual CD images)
    [floppy/, bootdisk/ if needed]
```

**Reshape into dosforge-ready layout (per Architectural Decision #7a):**
```
out/baseline-001-reshaped/
  vhd-root/    155.1 MB  ← dosforge hydrates this into the VHD
    games/    88.6 MB
    manuals/  48.3 MB
    mymenu/   18.2 MB
  media/      1154.9 MB  ← stays external on MiSTer SD; NOT in VHD
    cd/       1154.9 MB (7thguest 1118 MB + WC 37 MB)
```

**Baseline-shape findings (what the existing converter does well + gaps):**
1. ✅ Long folder names: `games/Commander Keen 4 - Secret of the Oracle (1991)/` — matches our target shape.
2. ✅ `autorun.bat` 2-line wrapper convention is exactly what MyMenu expects.
3. ✅ `1_Start.bat` numbered launcher with `imgset ide10 "/cd/<dosname>/d"` unmount + remount + `pause` + `cd <subdir>` + `call run` — closely matches our planned R1 emission shape.
4. ✅ CD images live in `ao486/cd/<dosname>/` keyed by short dosname (NOT long title) — keeps short paths for the SD card.
5. ❌ **Pattern A multi-disc broken**: 7thguest `1_Start.bat` only mounts `t7g1.cue`, not `t7g2.cue`. The existing `imgset` helper doesn't accept multi-image; the planned `imgtry ide10 D "a.chd" "b.chd"` (R1a) fixes this.
6. ❌ **No `@jchoice` joystick prompt**: not added by the existing converter despite being universal in Top300_updates manual fixes (R2).
7. ❌ **No view stubs**: existing converter is single-view (just `games/<Long Title>/`). New design adds multi-view stub indirection (Architectural Decision #2) — payload at `C:\GAMES\<dosname>\` plus A-Z and All Games view trees pointing back.
8. ❌ **No DOS bootstrap files** (CONFIG.SYS / AUTOEXEC.BAT / DOS folder). dosforge will inject these during hydration. Note: AUTOEXEC.BAT to auto-launch MyMenu (or for single_game_mode, to call the game's launcher) must be emitted by the new converter, not relied on from dosforge defaults.
9. ❌ **MyMenu INI mismatch**: stock `MYMENU.INI` shipped points at `C:\GAMES\`, `C:\APPS\`, `C:\MUSIC\` — only `C:\GAMES\` matches our layout. Need to rewrite `DRV =` lines per pack.
10. ⚠️ **`(Manually Added Games).zip` and `(Utilities and System Files).zip` are dropped into `games/`** — these are Top300-era helpers; need to evaluate whether to keep, move to `utils/`, or drop.

**Per-game baseline `1_Start.bat` contents (captured for diffing):**
- `Prince89`: `prince` (one line — direct exe call)
- `CKeen4`: launcher inlined; no CD, no special handling
- `DOOM`: `call run` (delegates to eXoDOS-shipped run.bat)
- `WC`: `imgset ide10 "/cd/WC/d"` + `imgset ide10 "/cd/WC/wc.cue"` + `pause` + `call run`
- `7thguest`: `imgset ide10 "/cd/7thguest/d"` + `imgset ide10 "/cd/7thguest/t7g1.cue"` + `pause` + `cd t7g` + (echo block about Ctrl-F4) + `pause` + `call run.bat` — **MISSING the t7g2.cue mount**

**Sizing estimate for dosforge VHD (single_game_mode would shrink this):**
- vhd-root: 155 MB
- + DOS payload (msdos622): ~1.5 MB
- + save/scratch buffer (25%): ~39 MB
- → recommended VHD size: ~200-250 MB (MS-DOS 6.22 FAT16 fine)
- media/ external on SD: 1155 MB

### Test-Build Loop — dosforge hand-off VERIFIED (2026-06-03)

`dosforge create` consumes `vhd-root/` cleanly via `--custom-payload-path`. Invocation:
```
dosforge create --path baseline-001.vhd --media-type vhd --size 400M --format fat16 \
  --boot-mode msdos622 --dos-install-profile full --label EXODOS \
  --custom-payload-path .../baseline-001-reshaped/vhd-root --overwrite
```
Build time: ~7 minutes (no chatty stdout). Result: 400 MB VHD, 250 MB free after staging.

**VHD layout verified via `dosforge ls`:**
- `/` — IO.SYS / MSDOS.SYS / COMMAND.COM (MS-DOS 6.22 boot), AUTOEXEC.BAT, CONFIG.SYS, /DOS/, /GAMES/, /MYMENU/, /manuals/
- `/DOS/` — full util tree (ATTRIB, CHKDSK, DEBUG, FORMAT, MEM, etc.)
- `/GAMES/` — all 5 long-named folders preserved with 8.3 aliases (`COMMAN~1`, `THE7TH~1`, etc.)
- `/MYMENU/` — MYMENU.EXE/INI + GAMEANSI/ + scrsaver/ + utils/

**dosforge-emitted AUTOEXEC.BAT (minimal):**
```
@ECHO OFF
PATH C:\;C:\DOS
PROMPT $P$G
```
**dosforge-emitted CONFIG.SYS (minimal):**
```
FILES=30
BUFFERS=20
```

**Hand-off gaps (now Phase B/D todos t1b/t1c/t1d):**
1. **t1b** — AUTOEXEC.BAT lacks MyMenu auto-launch tail. New flow: after `dosforge create`, use `dosforge put` to overwrite AUTOEXEC.BAT with an augmented version that adds `call C:\MYMENU\MENU.BAT` (mymenu_mode) or `cd \GAMES\<dosname>` + `call <dosname>.bat` (single_game_mode).
2. **t1b** — CONFIG.SYS lacks HIMEM/UMB. Must augment per Architectural Decision #5 (high-memory loading discipline).
3. **t1c** — MENU.BAT (from MyMenu payload) expects `c:\utils\doslfnm.com` but DOSLFNM.COM lives at `/MYMENU/utils/`. Need to either copy to `/UTILS/` or rewrite MENU.BAT. Hits every build.
4. **t1d** — Bat-newline bug in existing converter: `call runcall run` (DOOM), `call run.batcall run.bat` (7thguest). Missing CRLF between concatenated lines. Phase B bug fix.
5. **R1a multi-disc gap (already tracked)** — 7thguest still only mounts t7g1.cue at the VHD level; t7g2.cue dropped.

**The hand-off is unblocked.** dosforge does exactly what the user wanted: hydrates an arbitrary payload tree into a bootable VHD with the chosen DOS. Next test-build cycle (t2) will integrate dosforge invocation into the converter and add the AUTOEXEC/CONFIG augmentation.

### Phase B — Portability cleanups (do not break existing Linux flow)
- **B1.** Remove hardcoded user paths (`/home/shawn/exodos-build`) and replace with documented env vars / config keys.
- **B2.** Audit all `os.path.join`/`ntpath`/`localOSPath` usage; verify Windows + Linux behave identically when generating DOS-style bats (CRLF + backslash inside generated content, OS-native separators on filesystem ops).
- **B3.** Audit subprocess usage: nothing should fail on Windows just because a *nix-only tool is missing on a code path that isn't being run.
- **B4.** Audit file `open()` calls for explicit `encoding=` + newline mode where DOS files are produced (cp437/latin-1, `newline='\r\n'`).
- **B5.** Address known smells (typos like `setupBat.write('gotto :END\n')` in `mister.createSetupBat`) only when on the path we're touching — no unrelated bug-fixes.
- **B6.** Add a `check-deps` style precheck to the converter UI/TUI for the MiSTer flow that reports missing external tools clearly (dosforge binary path, MyMenu payload path, eXoDOS metadata XML present, etc.) before starting.

### Phase C — Replace `ao486vhd.py` with single-VHD `dosforge`-driven builder
- **C1.** New module `ExoDOSConverter/dosforgevhd.py` (Linux + Windows). Old `ao486vhd.py` retained as deprecated fallback behind a config flag for one release while we validate the replacement.
- **C2.** Config additions in `conf/conf-exo.conf` (REV 5 — launcher payloads externalised):
  - `misterDosforgeExecutable` — absolute path to `dosforge` binary. Default: try `PATH`, then `../dosforge/dist/dosforge/dosforge.exe` (Windows) or `../dosforge/dosforge` (Linux).
  - `misterLauncher` — enum: `mymenu` (default, shipping), `tdl` (used for rule-development and Phase F regression), `none` (single_game_mode, auto-selected when N==1).
  - `misterMyMenuPayload` — absolute path to a folder containing a user-supplied MyMenu release tree (or .zip). Default: bundled reference copy in `data/mister/mymenu-runtime/` (extracted from current `distro.zip`). Required when `misterLauncher=mymenu` and bundled default isn't acceptable.
  - `misterTdlPayload` — absolute path to a folder containing a user-supplied TDL release tree. Default: bundled reference copy in `data/mister/tdl-runtime/` (containing `TDL.EXE`, `TDL.INI`, `TDL_DFLT.INI`, `HANDLERS.INI`, `TDLEXEC.BAT`, `TDLRESET.BAT`, `(Manually Added Games).zip`, `(Utilities and System Files).zip` — the Top300-era TDL helpers, reattributed from MyMenu payload in REV 5). Required when `misterLauncher=tdl` and bundled default isn't acceptable.
  - `misterOutputDir` — default `D:\ExoDosBuilds\` on shawn's Windows workstation, `~/exodos-builds/` on Linux. Configurable per-pack via existing `outputDir` ExoAppState key.
  - `misterDosVersion` — enum: `auto` (default), `msdos622`, `msdos71`, `pcdos71`, `freedos`. Auto = `msdos622` unless staged C:\ payload exceeds ~1.9 GiB → promote to `pcdos71` (FAT32). CDs/floppies/bootdisks do NOT count toward this budget.
  - `misterPackName` — required for multi-game packs; auto-derived from sole game for single-game runs.
  - `misterUseLfnDirs` — bool, default mirrors `misterLauncher` (`True` for `mymenu`, ignored for `tdl` which is 8.3-only by TDL constraint).
  - `misterUseGenreSubFolders` — bool, default `True`. Mirrors the existing `useGenreSubFolders` option for other targets.
  - `misterGenerateReadmeAns` — bool, default `True` for `mymenu` mode; ignored for `tdl` and `none` modes (TDL has no per-game ANSI preview).
- **C3. `DosforgeVhdBuilder` responsibilities** (single-VHD):
  1. Stage one C:\ tree in a temp directory:
     - `GAMES\<Genre>\<Title>\…` per game (genre folder skipped when `misterUseGenreSubFolders=False`)
     - `GAMES\<Genre>\<Title>\README.ANS` (skipped when `misterGenerateReadmeAns=False`)
     - `GAMES\MYMENU\<Genre>\<Title>\AUTORUN.BAT`
     - `MYMENU\…`, `UTILS\…` from user-supplied MyMenu payload + canonical helpers
     - `AUTOEXEC.BAT`, `FDCONFIG.SYS`/`CONFIG.SYS` from Phase D templates
  2. Compute payload size **AND** estimated FAT16 root-dir entries + max-per-dir entries + max path length, and pick FAT16 vs FAT32 by ANY exceeded threshold (see Architectural Decision #8). Log the deciding metric to the build report.
  3. Shell out to `dosforge create --media-type vhd --format <fat16|fat32> --size <N>M --boot-mode <mode> --boot-assets-path <path> --custom-payload-path <tempC> --path <out>.vhd --dos-install-profile full`.
  4. Verify build, log free space, leave `cd/`/`floppy/`/`bootdisk/` next to VHD (already done by `__prepareExternalMediaForBuild__`).
- **C4. DOS-system-files staging** — bundle a `data/mister/dosassets/` tree in ExoDOSConverter with placeholder + README telling the user where to drop boot images (matches the dosforge dosassets layout). Document in README.
- **Checkpoint C**: build a single-game test pack on both Windows and Linux. Both must produce a single VHD with DOS + MyMenu + GAMES (genre-foldered), identical companion folder layout, and identical relevant bat + README.ANS contents.

### Phase D — Generic bat-rewrite rules + DOS templates + README.ANS generator (the "no hardcoding" automation)
- **D1.** New module `ExoDOSConverter/misterbatrules.py` containing the generalised rules from Phase A. Rules consume the dosbox-source bats + collection metadata + selected DOS version + LFN flag + presence of CDs/floppies/bootdisks + Playlist membership (for hardware hints), and emit:
  - `GAMES\<Genre>\<Title>\AUTORUN.BAT` (LFN folder) **and** `GAMES\MYMENU\<Genre>\<Title>\AUTORUN.BAT` (MyMenu entry) — both forms or one form depending on MyMenu layout convention validated in Phase A.
  - Media mounts using the standard MiSTer helpers — `imgset ide10`/`ide11` (CDs), `imgset fdd0`/`fdd1` (floppies), `imgset ide00`/`ide01` (bootdisk), and `imgtry` for multi-source/multi-disk fallback chains. Helper names abstracted via a small constants module so Native PC backend can swap to PicoIDE equivalents later.
  - Sound init translated to MiSTer helpers — primary source is the source dosbox `config -set "mididevice=..."` lines; secondary source is eXoDOS Playlist membership (`eXoDOS Games with MT-32.xml` → emit `mt32-pi -m -v` even if source bat is ambiguous, `eXoDOS Games with Sound Canvas.xml` → `mt32-pi -g -v`, `eXoDOS Games with Gravis Ultrasound.xml` → GUS-specific init, etc.).
  - Joystick init (`@jchoice` / `JCHOICE.EXE`) injected **only when** the source dosbox bat or Top300-derived pattern explicitly calls for it OR a per-game CSV override requests it. Metadata (`<MaxPlayers>`, genre) is treated as a soft review hint only, surfaced in the metadata-validation report, never auto-injected — to protect conventional memory and avoid spurious prompts.
  - Drive-letter normalisation: rewrite `e:` / `E:\GAMES\…` → `c:` / `C:\GAMES\…` (or drop redundant explicit drive switches since AUTORUN runs on C:). Leave CD-mount letters (`d:`, `f:`, `g:`) alone — those are dynamic targets of `imgset`.
  - `CD` (chdir) targets rewritten to LFN folder names (with genre prefix) when `misterUseLfnDirs=True`.
- **D2. CONFIG.SYS + AUTOEXEC.BAT templates** in `data/mister/templates/`. Templates keyed on `<DOS version, FAT type, has-himem, has-emm386, has-cdrom-driver, has-lfn>`. All templates:
  - Set `DOS=HIGH,UMB` + `DOSDATA=UMB`.
  - Use `DEVICEHIGH=` for `HIMEMX.EXE`/`JEMM386.EXE`/`XCDROM.SYS`/`NANSI.SYS`.
  - Use `INSTALLHIGH=` for `DOSLFNM.COM`/`LBACACHE.COM`.
  - Use `LH` / `LOADHIGH` for any AUTOEXEC.BAT TSR (`CTMOUSE`, etc.).
  - **Always load `DOSLFNM.COM`** so LFN game folders resolve. Disabling LFN (`misterUseLfnDirs=False`) skips this line.
  - Include sound env (`SET BLASTER=A220 I5 D1 T4`, `SET MIDI=…`).
- **D3. README.ANS generator** — new module `ExoDOSConverter/mistereadmeans.py`. Pure-stdlib (no new deps). For each game, takes the `DosGame` metadata + Playlist membership + Series field, renders an 80-col CP437 ANSI document per the spec from A8, writes it as `README.ANS` into the staged `GAMES\<Genre>\<Title>\` folder with CP437 encoding and CRLF line endings. Skipped when `misterGenerateReadmeAns=False`. Logs a warning and skips per-game when `<Notes>` is empty.
- **D4. Genre folder integration.** Thread `genreSubFolder` through `gamegenerator.GameGenerator.__postConversionForMister__` so it consults `MetadataHandler.buildGenre()` (already present, already exercised on other targets) and uses the result as the parent folder under `GAMES\`. The `data/fixGenres-eXoDOS.csv` override file already exists for the data-driven genre-correction path.
- **D5.** Replace the hardcoded `mister.removeUnusedCds` dict and `mister.handleRunBat` dict with a **single data-driven overrides file** `ExoDOSConverter/data/mister/overrides.csv` consulted for the small minority of edge cases that genuinely cannot be generalised. CSV row = `dosname,override_type,payload`. New per-game corner cases are added by editing CSV, not Python.
- **D6.** Remove `lists.gamesWithRunBatHandling` and route those games through the same rules + overrides.csv path. Migrate `commandhandler.py:94` Carmaged exception and `gamegenerator.py:126` SWTieCD case to overrides.csv too.
- **D7. MyMenu entry generation** — emit one `GAMES\MYMENU\<Genre>\<Title>\AUTORUN.BAT` per game per the convention validated in Phase A. The AUTORUN.BAT does the path setup (`CD\GAMES\<Genre>\<Title>`), optional `imgset`/`imgtry` for CDs/floppies, then `call run`. Gated on `misterLauncher=mymenu`.
- **D8. Wire TDL output mode (REV 5 — newly in scope).** `ExoDOSConverter/TDLindexer.py` is already in the repo (203 lines, written by Trixter, generates `FILES.IDX` + `TITLES.IDX` via documented binary formats — MD5-hash-keyed title lookup) but is currently orphaned (no caller in the live pipeline; `exoconverter.py` imports `mymenupacker` but never `TDLindexer`). Wire `TDLindexer.index()` into `__postConversionForMister__` (gated on `misterLauncher=tdl`), parallel to how `mymenupacker.extractFrontend()` is invoked for MyMenu. Emit `AUTOEXEC.BAT` templated by `misterLauncher` value: `tdl` → `call \UTILS\TDL\TDLEXEC.BAT`; `mymenu` → `call \MYMENU\MENU.BAT`; `none` → `cd \GAMES\<dosname>` + `call <dosname>.bat`. Reattribute `(Manually Added Games).zip` + `(Utilities and System Files).zip` from MyMenu payload (current home: `data/mister/`) to TDL payload (new home: `data/mister/tdl-runtime/`) — these are Top300-era TDL helpers, not MyMenu helpers.
- **D9. Document TDL index format** in `ExoDOSConverter/TDLindexer.py` docstring + a new `ExoDOSConverter/docs/TDL_INDEX_FORMAT.md` (currently only referenced as "consult index_formats.txt" which doesn't exist in-tree). Small future-proofing investment — the format is Trixter's reverse engineering and is otherwise undocumented anywhere we control.
- **Checkpoint D**: build a 10-game test pack in `tdl` mode (per Decision #11) of titles you remember hand-fixing in Top300 — including at least one game from each of `MT-32`, `Sound Canvas`, `Gravis Ultrasound`, `3dfx`, and `PCjr` playlists to exercise the Playlist→hardware-hint rule. Diff produced bats against your hand-fixed bats. Iterate the rules until the diff is empty (or the only diffs are improvements). NOTE: full-scale validation happens in Phase F (296-game regression); Checkpoint D is the 10-game smoke-test gate before kicking off F.

### Phase F — Top 300 regression loop (NEW in REV 5; runs before Phase E hardware validation)

Premise: the existing converter (pre-Phase-D) plus the original Top 300 manual fixes (Top300_updates repo + original-VHD bake-ins) gives a 300-game ground-truth corpus. If the new rules engine + overrides system can produce TDL-mode output that diffs cleanly against that corpus across all 300 games **with no per-game intervention beyond `overrides.csv` rows**, automation is generic.

**Mode: TDL exclusively for all Phase F sub-tasks.** Folder names match original Top 300 byte-for-byte → diff signal is unambiguous. MyMenu mode is validated post-F via a small smoke sweep (because the rules engine is launcher-agnostic; MyMenu just substitutes a different front-end + view-tree emitter on top of the same conversion).

- **F1. Packlist plumbing.** ✅ COMPLETE (2026-06-10). Copied `Top300_updates/_mister/_Packlists/Top300Games.lst` (300 games — confirmed drop-in for `ExoAppState.loadCustomSelection()` at `exoappstate.py:218-234`) into `baseline/packlists/Top300Games.lst`. Generalised `baseline/runner.py` to accept `--packlist <path>`, `--launcher tdl|mymenu|none` (default `tdl`), `--out <dir>` (default `D:\ExoDosBuilds`), `--collection <path>` (default `G:\eXoDOS`), and optional `--name`. Removes the hardcoded 5-element `PICKS` list from the t1 era. Uses `loadCustomSelection()` for matching titles against `<Title>` values in `MS-DOS.xml`. The 15 games in `T300.txt` marked `[MISSING or REMOVED]` are kept IN the packlist (those markers are post-shipping attrition annotation, not exclusions) — the R-CPU exclusion step (Decision #12) catches most of them automatically.
- **F2. Baseline-only snapshot.** Run **pre-Phase-D converter** (no rules engine, no overrides, no rewrites) against `Top300Games.lst` in TDL mode → `D:\ExoDosBuilds\t300-baseline-001\`. This is the BEFORE shape. Build report records R-CPU exclusions (should overlap with the 15 `[MISSING or REMOVED]` entries — sanity check).
- **F3. Ground-truth extraction.** ✅ COMPLETE (2026-06-10). Three sources targeted; two completed, one deferred:
  - **F3a (Top300_updates) ✅** — vendored full snapshot at `baseline/ground-truth/top300_updates/` (302 dirs = 300 games + `-MANUALL` + `-UTILITI`; 3472 files; 12.3 MB). Immutable reference; doesn't track upstream Top300_updates changes by design.
  - **F3b (eXoDOS source bats) ✅** — extracted to `baseline/ground-truth/exodos_source/<dosname>/` for all 294 attempted dosnames (1225 files, 0.6 MB). Filtered to launcher artifacts only (`.bat`/`.conf`/`.cmd`/`.cfg`/`.ini`/`.txt`/`.md`) — raw `!dos\<dosname>\` dirs include PDFs/MP4s/JPG cover art totalling 24.8 GB which the converter never touches.
  - **F3c (original VHD) DEFERRED** — A5/A6 mining already showed the original VHD is 44%-identical to Top300_updates with only R1 (imgset→imgtry) and R2 (pause→@jchoice) as universal VHD-only patterns, both already captured as rules. Re-extracting all per-game bats from the VHD adds limited signal beyond Top300_updates. Will revisit if F4 surfaces ground-truth gaps.
  - **F3d (mapping.csv) ✅** — `baseline/ground-truth/mapping.csv` (~35 KB, 294 rows). Columns: `pack_idx, exodos_dosname, metadata_title, sanitized_title, on_disk_dir, top300_alias, top300_found, notes`. Auto-mapped 293/294 to on-disk converter output (WC2DLX failed conversion per `f5-wc2dlx-override`) and 275/294 (93.5%) to Top300_updates dirs. Of the 19 Top300 misses, ~13 are genuinely missing from Top300_updates (matching T300.txt's `[MISSING or REMOVED]` set — Deadline, all 3 FIFAs, The Horde, Network Q RAC, PGA Tour 96, Trog!, XCOM-Apocalypse, Dark Sun 1) and ~6 are series-disambiguation patterns (Sid Meier's trio aliases to `SIDMEIER` but Top300 uses different scheme, etc.) — both groups F4 handles gracefully (game just lacks a Top300 reference).
  - **Extractor:** `baseline/extract_ground_truth.py` — re-runnable; argparse with `--log`/`--converter-out`/`--top300-updates`/`--exodos`/`--out`; the 8.3 alias generator is `re.sub(r"[^A-Za-z0-9\-]", '', name)[:8].upper()` verified against THE7THGU, BRIX1992, 1830-RAI, ARTMANSG, GHOSTSNG, COSMOSCO, FALCON30, FUZZYSWO, TORINSPA samples.
- **F4. Three-way diff harness `baseline/diff_t300.py`.** ✅ COMPLETE through v2 (2026-06-10). 580 LoC Python; argparse with `--mapping`/`--converter-out`/`--top300`/`--exodos-source`/`--out`/`--files`. Per game:
  - **Multi-location ground-truth lookup** (v2): searches `<top300>/games/<alias>/`, `<top300>/<DOSNAME>/` (root-installed games per A6), and `<top300>/_C/<DOSNAME>/` (C-drive patches from 2-VHD era). Case-insensitive on Windows, deduplicated by `realpath`.
  - **File-asymmetry filter** (v2): files existing on only ONE side are tracked in `file_asymmetry` but NOT line-diffed (otherwise every line of a one-sided file shows as R-new — drowned v2 prototype with 11K+ spurious lines).
  - Reads converter + Top300 launcher bats (`1_Start.bat`, `3_Setup.bat`, `4_Edit.bat`, `autorun.bat`, `run.bat`, `network.bat`)
  - `difflib.SequenceMatcher` for diff blocks, paired positionally within each hunk
  - **Classifier v2** cascading rules into 6 categories: `R-known`, `R-comparison-noise`, `R-cosmetic`, `R-baseline-bug`, `R-new`, `R-game-specific`
    - v2 reclassifications: `-@echo off / nothing` → `R-comparison-noise` (R4 architectural: converter emits @echo off, Top300 omits because TDL inherits); `-call 1_Start.bat / nothing` → `R-comparison-noise` (TDL/MyMenu architectural); `call run` ↔ `call run.bat` → `R-cosmetic` (equivalent); unpaired imgset lines (no matching imgtry in same hunk position) → `R-known` "imgset awaiting imgtry rewrite"
  - Pattern signature normalisation (strings→`<STR>`, numbers→`<NUM>`, IDE/FDD slot indexes) to aggregate similar diffs across games
  - R-new patterns appearing in only 1 game post-aggregation auto-promote to R-game-specific (overrides.csv candidates)
  - **`_C/` C-drive-patch tracking** (v2): per user 2026-06-10, Top300's `_C/<DOSNAME>/` subdirs were patches that had to apply to the original 2-VHD OS-C: VHD. With Decision #3 single-VHD layout, most are expected to be obviated. v2 reports flag games with these patches for per-game verification in F5. (For the 294-game Top300 sample: 0 games hit a `_C/` patch path — the `_C/` subdirs in Top300_updates use Top300-internal identifiers like DIG/ICE/SYND/TIECD that don't match eXoDOS dosnames directly; a Top300→eXoDOS dosname alias table would be needed to surface these and is tracked separately if F5 needs it.)
  - Outputs: `<out>/report.md` (aggregate), `<out>/summary.csv` (per-game counts for F5 progress tracking), `<out>/per-game/<dosname>.md` per game with non-trivial diffs

  **v1 baseline run results** (`baseline/diff-reports/t300-baseline-v1-{report.md,summary.csv}`):
  | Metric | Count |
  |---|---|
  | Games in mapping | 294 |
  | Skipped (no Top300 ground truth or no converter output) | 20 |
  | With non-trivial diffs | 274 |
  | R-known | 551 |
  | R-comparison-noise | 468 |
  | R-cosmetic | 39 |
  | R-new | 870 (56 distinct patterns) |
  | R-game-specific | 222 (222 distinct) |

  **v2 baseline run results** (`baseline/diff-reports/t300-baseline-v2-{report.md,summary.csv}`):
  | Metric | v1 | v2 | Change |
  |---|---|---|---|
  | R-known | 551 | **581** | +30 (more imgset patterns caught) |
  | R-comparison-noise | 468 | 468 | (unchanged - existing rules still cover) |
  | R-cosmetic | 39 | 39 | unchanged |
  | **R-new** | **870** | **287** | **-583 (-67%)** -- classifier-v2 + file-asymmetry filter |
  | R-game-specific | 222 | 222 | unchanged |
  | R-new distinct patterns | 56 | **50** | tighter, less noise |

  **Top R-new patterns remaining in v2** (Phase D5 rule candidates):
  - 85 games: unpaired imgset lines (R1 patterns where the imgtry line is on a non-adjacent line in the diff hunk -- classifier-v3 could re-pair across blank-line gaps)
  - 22 games: `(nothing)` → `echo.` (blank-for-visual; minor R-cosmetic candidate)
  - 16 games: `imgset .../d` dummy unmount false-paired with `@echo off` (pairing-quality issue, not a real rule)
  - 12+11 games: `call run` ↔ `call run.bat` unpaired-within-hunk swaps (cosmetic-equivalent)
  - **5 games:** `:menu` + `jchoice /C:12345 /N Please Choose:` + `if errorlevel = N goto X` + `:fdoom` / `:doom` / `:quit` -- GENUINE R5 RULE CANDIDATE: multi-choice sound config picker pattern (e.g. Doom variants picking fast/standard/quit)
  - 4 games: `cd\` (return to root)
  - 4 games: Wizardry-pattern (`call run.bat` → `cd wizar1`)

  **F3 + F4 v2 togther fully restructured Top300_updates ground truth** to preserve `games/<alias>/` + `_C/` + 8 root-installed game dirs (ALBION, COKTEL, INDY256, SCREAMER, SDD, T7G, THEME.CD, TIM2) so the multi-location lookup works. Total ground-truth size: ~14 MB (vs 13 MB in F3 v1).

  **Classifier v3 todo** (`f4-classifier-v3`): re-pair imgset/imgtry across blank-line gaps within hunks (catches the 85 unpaired imgset lines); detect false `imgset .../d` ↔ `@echo off` pairings (16 lines). Expected impact: R-new drops from 287 → ~100 actual rule candidates.

  **`4_Edit.bat` confirmed 0 diffs across all 294 games** -- validates A6 finding that this file is universally unchanged.
- **F5. Iterate rules.** ✅ STARTED 2026-06-10 (in `flynnsbit/ExoDOSConverter` commit `daf4c5d`). Phase D's `misterbatrules.py` + `data/mister/overrides.csv` are extended driven by F4's R-new and R-game-specific buckets. Re-run F2+F4 after each rule batch. **Success criterion: zero R-new and zero un-overridden R-game-specific diffs across all 294 games.** R-cosmetic and R-comparison-noise allowed.

  **Initial rule batch (R1+R2) — `ExoDOSConverter/misterbatrules.py` 177 LoC stdlib-only:**
  - **R1 (imgset→imgtry CHD chain)** — transforms `imgset <device> "<path>"` to `CALL imgtry <device> <letter> "<chd-path>" "<original>"`. Drops dummy `/cd/<game>/d` directory-unmount lines (redundant with imgtry's atomic mount). Device-drive-letter map: ide10/ide11=D, fdd0=A, fdd1=B, ide00=C. Verified against Top300 ground-truth samples.
    - **R1 multi-dot fix (`ExoDOSConverter` commit `3f78fbc`):** strip trailing `.<digit-only>` segments from CHD basename. `wake_1.0.cue` -> `wake_1.chd` (was `wake_1.0.chd`, wrong). `moo2v1.0.cue` -> `moo2v1.chd`. Verified against the 2 ground-truth multi-dot samples.
  - **R2 (pause→@jchoice)** — bare `pause` (case-insensitive, leading whitespace preserved) becomes `@jchoice`. Universal per plan.md A6 finding (300/300 games in 3_Setup.bat).
  - Both rules wired into `mister.batsAndMounts()` via `apply_rules_to_file()` post-pass; applied to `1_Start.bat` and (when handleRunBat is triggered) `run.bat`.

  **Classifier v3 (`baseline/diff_t300.py` ab83851 + follow-up):** reclassify common Top300 stylistic additions as `R-comparison-noise` instead of `R-new`:
  - `(nothing) -> echo.` / `echo. -> (nothing)` (symmetric)  -- Top300 blank-echo visual separator
  - `(nothing) -> cls`  -- Top300 stylistic screen-clear before launcher
  - `(nothing) -> echo Don't forget...`  -- Top300 user-facing notices
  - `(nothing) -> cd\`  -- Top300 navigation back to root
  - `@jchoice -> (nothing)`  -- R2 over-fire where Top300 dropped pause entirely (style choice)
  - `call run` / `call run.bat` unpaired in hunk  -- cosmetic-equivalent

  **F4 v3 -> v4 progression** (`baseline/diff-reports/`):
  | Metric | v2 (no rules) | v3 (R1+R2) | v4 (R1-multidot + classifier-v3) | Total Δ |
  |---|---|---|---|---|
  | R-known | 581 | 329 | 329 | -252 |
  | R-comparison-noise | 468 | 467 | **543** | +75 (classifier reclassifications) |
  | R-cosmetic | 39 | 122 | 144 | +105 |
  | R-baseline-bug | 0 | 0 | 0 | unchanged |
  | **R-new** | **287** | 232 | **134** | **-153 (-53%)** |
  | R-game-specific | 222 | 220 | 219 | -3 |
  | R-new distinct patterns | 50 | 45 | **37** | -13 |
  | Non-cosmetic non-noise | 509 | 452 | **353** | -156 |

  **Top remaining R-new candidates** (Phase D iteration targets, mostly the prior-game-payload dependency cluster which needs the overrides.csv mechanism):
  - **24 games: DiscWorld2 -> DiscWorld1 prior-game CD mount** (Top300 mounts dw1's CD instead of dw2's). Same pattern as WC2DLX -- needs overrides.csv `mount_other_game_cd` entry.
  - 5 games: Star Wars Dark Forces specific (CHD basename + `cd StarWars` navigation)
  - 4 games: Lemmings ALL CD removed (game-specific override)
  - 4 games: Wizardry pattern (`call run.bat` -> `cd wizar1` navigation)
  - 3 games each: KQ5 -> KQ1, Sierra, Kyrandia, Coktel prior-game dependencies
  - 7 games: `(nothing) -> keen1` Top300 inline launcher (`cd CKeen1` + `keen1` exe) vs converter's `call run` delegation -- structurally different launcher strategy
  - **3 games:** R5 multi-choice picker pattern (`:menu` + `jchoice /C:12345 /N` + `if errorlevel = N goto X`) -- GENUINE NEW RULE for Phase D
  - Long tail of game-specific patterns -> overrides.csv work

  **Strategy for next milestone (F5 milestone 2):** build the `data/mister/overrides.csv` mechanism per plan.md D5/D6. The `mount_other_game_cd` override would close ~50 R-new lines across DW2 / WC2DLX / SWDForc / KQ5 / Wizardry / Kyrandia / Coktel families in one pass.
- **F6. Generality re-proof on Top500.** Same engine, no Phase-D-or-F changes, against `Top300_updates/_mister/_Packlists/Top500.lst` → `D:\ExoDosBuilds\t500-pack-001\`. **Zero per-game intervention allowed.** Any conversion failure here gets either a new rule (if generalisable, ≥2 games could benefit) or an overrides.csv row (truly per-game). The number of overrides added during F6 is the **non-generality count** — should be <5% of pack size to declare automation generic.
- **F7. MyMenu mode smoke validation.** Re-run F2 on a 20-game subset of `Top300Games.lst` in MyMenu mode → `D:\ExoDosBuilds\t300-mymenu-smoke-001\`. Verify view stubs render correctly, `README.ANS` previews in MyMenu, LFN folder names display. NOT a regression diff — just confirmation that the launcher-agnostic rules engine produces working MyMenu output too.
- **F8. CI regression target.** Wire `baseline/runner.py --packlist Top300Games.lst --launcher tdl --diff-against ground-truth` into a local make-target / shell script (`./regression_t300.sh`) so subsequent code changes can't silently break the 300. Add slower nightly target for Top500. NOT a github-actions CI (no CI infrastructure budget); just a local target anyone can run on demand.
- **F9. GitHub-issues post-launch policy.** Add `ExoDOSConverter/CONTRIBUTING.md` documenting: every "game X broken on MiSTer" issue gets triaged into either (a) NEW rule in `misterbatrules.py` if generalisable (≥2 games would benefit) or (b) new row in `data/mister/overrides.csv` if truly per-game. **No Python edits per-game.** Regression target (F8) prevents fix-one-break-another.
- **Checkpoint F**: user reviews the F4 diff report (must show only R-known + R-cosmetic + R-comparison-noise) AND the F6 Top500 build report (must show <5% pack-size in new overrides). Green light moves to Phase E (real-hardware validation packs).

### Phase E — Validation packs + docs
- **E0. Golden pack (NEW from critique).** Before E1, build a 3-game micro-pack to debug layout/README/LFN/encoding **in isolation** from bat-rule complexity:
  - one trivially simple no-media game (e.g. Commander Keen),
  - one game with a long-title + non-ASCII characters (e.g. one with accented publisher/title) to exercise sanitisation,
  - one game with very long `<Notes>` (>2 KB) to exercise README.ANS truncation.
  Validate on real hardware (or document for user) that genre folders navigate in MyMenu, README.ANS previews cleanly, LFN folder names render, and no encoding artefacts appear.
- **E1. Pack 1**: 5–10 small DOS games (FAT16, MS-DOS 6.22), including at least one floppy-only game and one bootdisk game to exercise the non-CD media paths. Validate LFN+genre folder names render correctly in MyMenu, `CD\GAMES\<Genre>\<LFN Title>` works, and README.ANS displays cleanly in MyMenu preview.
- **E2. Pack 2**: 10–20 mid-size games with CDs (forces FAT32 PC-DOS 7.1), including at least one game that needs CD + floppy together. Confirm both companion folders co-populate and the generated bat issues both `imgset ide10` and `imgset fdd0` lines. Confirm high-memory loading by checking `MEM /C` output captured to log on first boot.
- **E3.** Run each on a MiSTer (or document the exact files for the user to test). Diff produced output against the curated Top300_updates equivalents AND against the deltas found in A6 (original-VHD baked fixes).
- **E4.** Update `README.md`, `CODEBASE_REFERENCE.md`, add `AUTOMATION_RULES.md`, add `MISTER_BUILD_GUIDE.md` (user-facing). User-facing guide covers: pointing at `G:\eXoDOS` (or equivalent), pack selection, what genre folders look like, what README.ANS looks like in MyMenu, troubleshooting missing metadata.
- **Checkpoint E**: user validates both packs on real MiSTer hardware before we close the plan.

## Out-of-scope (deferred to follow-up plans)
- Native PC + PicoGUS + PicoIDE backend (Phase A of next plan will leverage the helper-name abstraction added in Phase D).
- Easymount integration (Linux VHD post-edit UX).
- All other ExoConverter targets (Batocera, Retropie, Recalbox, etc.) — left untouched.
- C64Dreams / AppleIIGS / ScummVM converters — untouched.
- Auto-download of eXoDOS v6 collection itself.
- Multi-launcher staging (both TDL and MyMenu in the same VHD with a boot-time menu). Users wanting both build two packs.
- Analysis of `Top300FINAL.zip.001-017` — the two `.vhd` files at `J:\MiSTer Projects\top-300-final\` are the canonical baseline.
- Auto-building pack lists from eXoDOS Playlists XMLs (e.g. "build me the MT-32 pack" as a one-click). Hardware hints from playlists ARE in scope; auto-pack-generation from them is a nice follow-up.
- Per-game `<Screenshot>` / box-art rendering as ANSI for MyMenu splash. README.ANS only for now.

## Working principles
- Slow and thorough. Each phase ends with a checkpoint where the user reviews before moving on. No shortcuts.
- **No new development technology / no new packages.** Every change uses Python stdlib + the libraries already in `requirements.txt` (`Pillow`, `requests`, `chardet`, urllib/idna/certifi/charset-normalizer, `tk`, `textual`). No new test framework, no new linter, no new build system, no new packaging tool. Anything else needs an explicit conversation first.
  - The CSV overrides file uses stdlib `csv`.
  - The dosforge CLI is shelled out to as an external binary supplied by the user (path is configured); ExoDOSConverter does not import dosforge as a Python package and does not inherit any of dosforge's runtime dependencies into its own environment.
  - The cross-platform precheck uses stdlib `shutil.which` and `subprocess`.
  - VHD mount inspection in Phase A uses Windows built-in `Mount-DiskImage` (PowerShell) — read-only, no new tool.
  - README.ANS generation uses stdlib `textwrap` for word-wrapping and hand-written CP437/ANSI escape sequences — no new ANSI library.
  - New modules (`dosforgevhd.py`, `misterbatrules.py`, `mistereadmeans.py`) and new docs (`AUTOMATION_RULES.md`, `MISTER_BUILD_GUIDE.md`) are pure additions inside the existing ExoDOSConverter project — no project structure change, no new build target.
- **Metadata-first.** Any user-visible label, folder name, sort key, description, or supporting file comes from eXoDOS metadata. The toolkit never invents these. Missing metadata → warning + skip that feature for that game, never fabricate.
- **One VHD, not two.** The dual-VHD (DOS C: + games E:) layout from the original Top 300 is retired. Single VHD with DOS + MyMenu + GAMES on one FAT volume.
- **LFN + genre folders by default in MyMenu mode.** Game directories use sanitised eXoDOS titles under genre parents in the MyMenu view stubs. TDL mode is 8.3 DOSNAMEs by TDL constraint. The payload tree itself is `C:\GAMES\<dosname>\` (8.3-ish, satisfies both launchers); LFN folders are MyMenu view stubs pointing back at the 8.3 payload.
- **Memory-conscious DOS templates.** Every DEVICE/INSTALL/TSR loads HIGH wherever possible.
- No per-game Python hardcoding. Edge cases go in CSV overrides (`data/mister/overrides.csv`) or genre fixes (`data/fixGenres-<version>.csv`).
- Do not break the existing Linux `ao486vhd.py` path while building its replacement.
- All changes must work on both Windows and Linux from day one.
- Generated DOS artifacts are always CRLF + cp437/latin-1 + DOS-style backslash paths.
- Run `./pre_commit_cleanup.sh` before commits per repo convention.

---

## Session 2026-06-21 — eXoDOS v6 verification + Top 300 base rebuild

**Goal:** (1) verify ExoDOSConverter works against eXoDOS v6 for MiSTer; (2) build a new Top 300 base directory (all games + CD companion) and verify.

**v6 verification — DONE.** The converter already targets v6 (`EXODOS='eXoDOS v6'`, `getCollectionMetadataDir` -> `xml/all/MS-DOS.xml`, dedicated `ConfConverter.processV6`). Smoke-tested non-CD (CKeen4, Ppersia) and CD (Abuse) single-game conversions: metadata parse (7666), zip extract from `eXo/eXoDOS/<Title>.zip`, dosbox.conf conversion, bat rewrite, `cd/<dosname>/` companion + `CALL imgtry` rewrite all correct. Only the Linux-only ao486 VHD step fails on Windows (expected; Phase C / dosforge scope).

**v6 issues found & fixed (`flynnsbit/ExoDOSConverter` commit `8bc567f`):**
1. **Packlist title drift.** 6/300 Top300 titles renamed in v6 — the `VGA` remakes became `SCI` (KQ1/PQ1/QFG1/SQ1), `Cthulu`->`Cthulhu`, Red Alert `1997`->`1996`. New v6 packlist `baseline/packlists/Top300Games-v6.lst` (300/300 match, BOM-free).
2. **comconra (C&C Red Alert) crash.** run.bat imgmount lines bypass the conf converter's path rewrite, keeping raw `.\eXoDOS\comconra\cd\...` which the extractor flattens away -> `FileNotFoundError` aborted the game. Fix: `locateMountedFiles` strips the flattened `eXoDOS\<dosname>\` prefix; `convertCD` guards a missing source dir. Now converts cleanly (4 discs staged, run.bat -> `CALL imgtry ide10 D`).
3. **WC2DLX crash.** `removeUnusedCds` v5-era `..\WC\cd` path missing in v6 -> crash. Fix: guard missing cleanup dir.
4. **Headless Windows logging crash.** `Logger` `print` raised `UnicodeEncodeError` on non-ASCII titles under cp1252. Fix: encoding-safe `__safePrint__`.

**Top 300 base build.** `D:\ExoDosBuilds\Top300-v6\` via `baseline/runner.py --packlist Top300Games-v6.lst --launcher tdl` (MyMenu-flavoured output; TDL index wiring is Phase D8, still pending). Output shape: `games/<Long Title>/` (1_Start.bat, 3_Setup.bat, autorun.bat, .exo) + `ao486/cd/<dosname>/` + `ao486/floppy/` companions + `manuals/` + `mymenu/`. Pre-fix run: 298/300 + 2 errors; post-fix expected 300/300.
