# Phase F4 - Three-Way Diff Report (v2)

- Converter output: `D:\ExoDosBuilds\Top300Games-tdl`
- Top300 ground truth: `C:\Projects\ExoDosToolkit\baseline\ground-truth\top300_updates`
- eXoDOS source: `C:\Projects\ExoDosToolkit\baseline\ground-truth\exodos_source`
- Files diffed per game: ALL `.bat`/`.cfg`/`.ini`/`.ba1` files found in either side (union of requested defaults ['1_Start.bat', '3_Setup.bat', '4_Edit.bat', 'autorun.bat', 'run.bat', 'network.bat'] + dynamic scan)
- Top300 ground-truth sources searched per game: `games/<alias>/`, `<DOSNAME>/`, `_C/<DOSNAME>/`

## Headline

| | Count |
|---|---|
| Total games in mapping | 294 |
| Skipped (no ground truth or no converter output) | 20 |
| Clean (zero diffs) | 0 |
| With non-trivial diffs | 274 |
| With multi-location Top300 ground truth | 2 |
| With `_C/` C-drive patches (2-VHD-era; obviation candidates) | 0 |

## Aggregate category counts (all games)

| Category | Diff lines | Notes |
|---|---|---|
| R-known | 329 | pattern already captured in plan.md (R1-R4 etc.); will close when Phase D rules engine emits the new shape |
| R-comparison-noise | 543 | E:->C: / layout-translation artifacts (Decision #9) + architectural diffs (@echo off, autorun wrapper); ignore |
| R-cosmetic | 144 | whitespace/case/blank-line only; ignore |
| R-baseline-bug | 0 | pre-Phase-D converter bug (e.g. concatenated call run.bat); fix in Phase B |
| R-new | 134 | NOT YET CLASSIFIED - candidate for new misterbatrules.py rule (>=2 games) or overrides.csv (1 game). Triage in F5. |
| R-game-specific | 219 | occurs in only one game; candidate for overrides.csv row |

**Total diff lines:** 1369  
**Non-cosmetic non-noise diff lines:** 682  
**F5 success criterion: R-new + un-overridden R-game-specific = 0** (currently 134 R-new diffs surfaced)

## Per-file category counts

| File | R-known | R-comparison-noise | R-cosmetic | R-baseline-bug | R-new | R-game-specific | Total |
|---|---|---|---|---|---|---|---|
| 1_Start.bat | 55 | 258 | 142 | 0 | 342 | 0 | 797 |
| 3_Setup.bat | 274 | 285 | 2 | 0 | 11 | 0 | 572 |

## Top R-new patterns (sorted by frequency)

Patterns appearing >=2 games are candidates for new misterbatrules.py rules. Patterns appearing in 1 game are candidates for overrides.csv.

| Frequency | Sample minus line | Sample plus line |
|---|---|---|
| 24 | `CALL imgtry ide10 D "/cd/dw2/pc-cd1.chd" "/cd/dw2/pc-cd1.iso"` | `CALL imgtry ide10 D "/cd/dw1/discwor.chd" "/cd/dw1/discwor.iso"` |
| 7 | `` | `keen1` |
| 5 | `CALL imgtry ide10 D "/cd/SWDForc/swdf104.chd" "/cd/SWDForc/swdf104.cue"` | `cd StarWars` |
| 5 | `@jchoice` | `starwars` |
| 5 | `` | `wiz1` |
| 4 | `CALL imgtry ide10 D "/cd/lemmings/az_2246.chd" "/cd/lemmings/az_2246.cue"` | `` |
| 4 | `@jchoice` | `` |
| 4 | `call run.bat` | `cd wizar1` |
| 3 | `` | `:menu` |
| 3 | `` | `echo off` |
| 3 | `` | `echo Press 3 to Quit` |
| 3 | `` | `jchoice /C:12345 /N Please Choose:` |
| 3 | `` | `if errorlevel = 3 goto quit` |
| 3 | `` | `if errorlevel = 2 goto doom` |
| 3 | `` | `if errorlevel = 1 goto fdoom` |
| 3 | `` | `:fdoom` |
| 3 | `` | `call fastrun` |
| 3 | `` | `:doom` |
| 3 | `` | `:quit` |
| 3 | `` | `e:` |
| 3 | `@jchoice` | `cd coktel` |
| 3 | `CALL imgtry ide10 D "/cd/KQ5/king'sq.chd" "/cd/KQ5/king'sq.cue"` | `cd KQ1` |
| 3 | `@jchoice` | `sierra` |
| 3 | `@jchoice` | `cd kyra1` |
| 3 | `` | `echo This game requires QEMM, please reboot, select QEMM and restart the game` |
| 3 | `` | `REM cwsdpmi` |
| 2 | `cd dw2` | `cd dw1` |
| 2 | `@jchoice` | `call run` |
| 2 | `` | `echo This game spans 4 CDs. Press Ctrl+F4 when prompted to switch to the next di` |
| 2 | `` | `echo This game needs to be slowed down.` |
| 2 | `` | `d:` |
| 2 | `CALL imgtry ide10 D "/cd/MicroMa2/mm2.chd" "/cd/MicroMa2/mm2.cue"` | `@echo off` |
| 2 | `cd MKTril` | `cd MK` |
| 2 | `` | `echo This game requires QEMM or it will crash. Reboot, select QEMM, and restart ` |
| 2 | `` | `run.bat` |
| 2 | `CALL imgtry ide10 D "/cd/Transpor/transpo.chd" "/cd/Transpor/transpo.iso"` | `cd Transpor` |
| 2 | `call run.bat` | `cd Ultima2` |
| 1 | `echo.` | `@echo off` |
| 1 | `` | `sysctl sys L1- L2-` |
| 1 | `call run` | `cd 4DPrince` |
| 1 | `` | `4D_PRIN` |
| 1 | `CALL imgtry ide10 D "/cd/AcesotP/acesoft.chd" "/cd/AcesotP/acesoft.cue"` | `cd AcesotP` |
| 1 | `@jchoice` | `cd AOTP` |
| 1 | `cd DYNAMIX\AOTP` | `` |
| 1 | `` | `echo This game requires EMM386` |
| 1 | `fakehma` | `cd ActionSo` |
| 1 | `` | `REM fakehma` |
| 1 | `IF EXIST install.com goto :install2` | `IF EXIST sinstall.com goto :install2` |
| 1 | `call install.com` | `call sinstall.com` |
| 1 | `CALL imgtry fdd0 A "/floppy/adark1/disk1.chd" "/floppy/adark1/disk1.ima"` | `cd adark1` |

## Skipped games

### no Top300_updates ground truth (games/<alias>/, <DOSNAME>/, _C/<DOSNAME>/ all empty) (19 games)

- `age2` - A.G.E. (1991)
- `dsun` - Dark Sun: Shattered Lands (1993)
- `deadline` - Deadline (1984) (1984)
- `Epic` - Epic (1992)
- `FIFAInte` - FIFA International Soccer (1994)
- `FIFA96` - FIFA Soccer 96 (1995)
- `FIFASocc` - FIFA Soccer 97 (1996)
- `Heretic` - Heretic (1994)
- `TheHorde` - The Horde (1994)
- `NetworkQ` - Network Q RAC Rally (1993)
- `PCBert` - PC*Bert (1997)
- `PGATour9` - PGA Tour 96 (1995)
- `samnmax` - Sam & Max Hit the Road (1993)
- `sidmp!` - Sid Meier's Pirates! (1987)
- `SMRailT` - Sid Meier's Railroad Tycoon (1990)
- `SMRailTD` - Sid Meier's Railroad Tycoon Deluxe (1993)
- `Trog!` - Trog! (1990)
- `Ugh!` - Ugh! (1992)
- `XCOMAp` - X-COM: Apocalypse (1997)

### no converter output (conversion failed) (1 games)

- `WC2DLX` - Wing Commander II: Deluxe Edition (1992)

## Per-game detail

See `per-game/<dosname>.md` for each game with diffs. Total: 274 files.
