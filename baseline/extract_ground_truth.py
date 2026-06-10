"""
Phase F3 — extract ground-truth bats for the regression diff harness.

Produces:
    baseline/ground-truth/
      top300_updates/<8.3-alias>/      <-- direct copy of Top300_updates/games/*
      exodos_source/<dosname>/         <-- per-game launcher bats + dosbox.conf from G:\\eXoDOS
      mapping.csv                      <-- exodos_dosname -> on_disk_title -> top300_updates_alias

NOTE: original_vhd extraction (per plan.md F3 third source) deferred.
A5/A6 mining already produced session-state/files/a5_a6_vhd_mining_report.md
showing the original VHD is 44%-identical to Top300_updates — so the marginal
signal of re-extracting it is low. Add as F3c if F4 surfaces ground-truth gaps.

Usage:
    python baseline/extract_ground_truth.py
    python baseline/extract_ground_truth.py --log <path> --converter-out <path>

Mapping algorithm (long-title -> Top300_updates 8.3 alias):
    Strip whitespace + parens + commas, take first 8 chars, uppercase.
    Verified against samples: "1830 - Railroads..." -> 1830-RAI,
                              "Brix 3 - Superlogic" -> BRIX3-SU,
                              "The 7th Guest (1993)" -> THE7THGU,
                              "Brix (1992)" -> BRIX1992.
"""

import argparse
import csv
import os
import re
import shutil
import sys

DEFAULT_REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))


def parse_args(argv):
    p = argparse.ArgumentParser(description='Phase F3 ground-truth extractor.')
    p.add_argument('--log',
                   default=None,
                   help='Path to F2 stdout log (auto-detect: latest D:\\ExoDosBuilds\\logs\\F2-*.stdout.log)')
    p.add_argument('--converter-out',
                   default=r'D:\ExoDosBuilds\Top300Games-tdl',
                   help='Path to F2 converter output root (default: %(default)s)')
    p.add_argument('--top300-updates',
                   default=os.path.join(DEFAULT_REPO_ROOT, 'Top300_updates'),
                   help='Path to Top300_updates repo root (default: %(default)s)')
    p.add_argument('--exodos',
                   default=r'G:\eXoDOS',
                   help='Path to eXoDOS collection root (default: %(default)s)')
    p.add_argument('--out',
                   default=os.path.join(DEFAULT_REPO_ROOT, 'baseline', 'ground-truth'),
                   help='Output directory (default: %(default)s)')
    return p.parse_args(argv)


def find_latest_log():
    log_dir = r'D:\ExoDosBuilds\logs'
    if not os.path.isdir(log_dir):
        return None
    candidates = [os.path.join(log_dir, f)
                  for f in os.listdir(log_dir)
                  if f.startswith('F2-') and f.endswith('.stdout.log')]
    if not candidates:
        return None
    return max(candidates, key=os.path.getmtime)


def parse_f2_log(log_path):
    """Returns list of (idx, dosname, title) tuples for each conversion attempt."""
    attempts = []
    cur = None
    with open(log_path, encoding='utf-8', errors='replace') as f:
        for line in f:
            m = re.match(r'^>>> (\d+)/\d+ >>> (\S+): starting conversion', line)
            if m:
                cur = [int(m.group(1)), m.group(2), None]
                attempts.append(cur)
                continue
            m = re.match(r'^  Metadata: (.+?), genres:', line)
            if m and cur is not None and cur[2] is None:
                cur[2] = m.group(1).strip()
    return attempts


def long_to_top300_alias(name):
    """Top300_updates 8.3 alias generator: strip non-alphanumeric (except `-`), upper, first 8 chars.

    Verified against multiple samples:
        "The 7th Guest (1993)"          -> THE7THGU
        "Brix (1992)" / "Brix (1993)"   -> BRIX1992 / BRIX1993
        "Brix 3 - Superlogic (1994)"    -> BRIX3-SU
        "1830 - Railroads ... (1995)"   -> 1830-RAI
        "Artman's Goplanes (1997)"      -> ARTMANSG
        "King's Quest V - Absence..."   -> KINGSQUE (note: KQ1-7 disambiguated A-G in actual data)
        "Ghosts 'N Goblins (1987)"      -> GHOSTSNG
        "Cosmo's Cosmic Adventure..."   -> COSMOSCO
        "Falcon 3.0 (1991)"             -> FALCON30
        "Torin's Passage (1995)"        -> TORINSPA
        "Fuzzy's World ..."             -> FUZZYSWO
        "Dark Sun II: Wake of ..."      -> DARKSUNI (after ':' -> ' -')

    Doesn't handle: per-game disambiguation (KQ1-7 all alias to KINGSQUE, but Top300 uses A-G suffixes).
    These ~6-8 series-games surface as unmatched and need manual override entries if needed.
    """
    # Strip whitespace, punctuation, apostrophes, periods, etc. Keep alphanumerics + hyphens.
    s = re.sub(r"[^A-Za-z0-9\-]", '', name)
    return s[:8].upper()


def list_disk_titles(converter_out):
    games_dir = os.path.join(converter_out, 'games')
    if not os.path.isdir(games_dir):
        return []
    return sorted(d for d in os.listdir(games_dir)
                  if os.path.isdir(os.path.join(games_dir, d)))


def copytree_safe(src, dst, log):
    """Copy src -> dst. Handles dst already existing by removing first."""
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.copytree(src, dst)
    log(f'  copied {src} -> {dst}')


def extract_top300_updates(top300_root, out_dir, log):
    """F3a: copy ground-truth subtrees from Top300_updates -> out_dir/top300_updates/.

    Preserves the original tree layout so multi-location lookup (games/<alias>/,
    <DOSNAME>/, _C/<DOSNAME>/) works correctly in the F4 diff harness.

    Copies only the per-game ground-truth subtrees; skips utility/system trees
    (PLAYERS/, utils/, scrsaver/, GAMEANSI/, MYMENU/, _mister/) and root-level
    TDL infrastructure files (TDL.EXE, HANDLERS.INI, TDLEXEC.BAT, etc.).
    """
    target = os.path.join(out_dir, 'top300_updates')
    log(f'F3a: copying Top300_updates ground-truth subtrees -> {target}')
    if not os.path.isdir(top300_root):
        log(f'  ERROR: source not found: {top300_root}')
        return 0

    if os.path.exists(target):
        shutil.rmtree(target)
    os.makedirs(target)

    # Per A6 inventory + 2026-06-10 verification: these are the root-installed game
    # dirs in Top300_updates root that the original 2-VHD layout put outside games/
    # (because of hardcoded C:\<GAME>\ install paths). Per Decision #10 these are
    # expected to flatten under games/ on the new single-VHD; the ground-truth still
    # documents what fixes Top300 applied.
    ROOT_INSTALLED_DIRS = {'ALBION', 'COKTEL', 'INDY256', 'SCREAMER', 'SDD',
                            'T7G', 'THEME.CD', 'TIM2'}

    copied = 0

    # 1. games/ subtree (the bulk; per-game TDL launcher bats)
    games_src = os.path.join(top300_root, 'games')
    if os.path.isdir(games_src):
        games_dst = os.path.join(target, 'games')
        shutil.copytree(games_src, games_dst)
        n = len([d for d in os.listdir(games_dst)
                 if os.path.isdir(os.path.join(games_dst, d))])
        log(f'  copied games/ ({n} game/helper dirs)')
        copied += n

    # 2. _C/ subtree (C-drive patches from 2-VHD era; per user 2026-06-10 expected
    #    to be obviated by single-VHD layout but still relevant ground truth)
    c_src = os.path.join(top300_root, '_C')
    if os.path.isdir(c_src):
        c_dst = os.path.join(target, '_C')
        shutil.copytree(c_src, c_dst)
        n = len([d for d in os.listdir(c_dst)
                 if os.path.isdir(os.path.join(c_dst, d))])
        log(f'  copied _C/ ({n} subdirs)')

    # 3. Root-installed game dirs (8 visible at Top300_updates root per A6)
    n_root = 0
    for name in os.listdir(top300_root):
        if name not in ROOT_INSTALLED_DIRS:
            continue
        src = os.path.join(top300_root, name)
        if not os.path.isdir(src):
            continue
        shutil.copytree(src, os.path.join(target, name))
        n_root += 1
    log(f'  copied {n_root} root-installed game dirs '
        f'(ALBION, COKTEL, INDY256, SCREAMER, SDD, T7G, THEME.CD, TIM2 subset)')

    return copied + n_root


def extract_exodos_source(attempts, exodos_root, out_dir, log):
    """F3b: copy launcher artifacts (bats + configs) from G:\\eXoDOS\\eXo\\eXoDOS\\!dos\\<dosname>\\.

    Filters to launcher-relevant extensions only. eXoDOS's !dos dirs include
    PDFs (manuals), MP4 intros, JPG cover art, music files — none of which the
    converter touches and which would balloon ground-truth to ~25 GB.
    """
    target_root = os.path.join(out_dir, 'exodos_source')
    src_root = os.path.join(exodos_root, 'eXo', 'eXoDOS', '!dos')
    log(f'F3b: copying eXoDOS source bats -> {target_root}')
    if not os.path.isdir(src_root):
        log(f'  ERROR: source not found: {src_root}')
        return 0, 0
    if os.path.exists(target_root):
        shutil.rmtree(target_root)
    os.makedirs(target_root)

    # Extensions to preserve. Lowercase comparison; case-insensitive.
    KEEP_EXT = {'.bat', '.conf', '.cmd', '.cfg', '.ini', '.txt', '.md'}

    src_dirs = {d.lower(): d for d in os.listdir(src_root)
                if os.path.isdir(os.path.join(src_root, d))}

    copied_dirs = 0
    copied_files = 0
    missing = 0
    for _, dosname, _ in attempts:
        real_dir = src_dirs.get(dosname.lower())
        if real_dir is None:
            log(f'  missing: !dos\\{dosname}')
            missing += 1
            continue
        src = os.path.join(src_root, real_dir)
        dst = os.path.join(target_root, dosname)
        os.makedirs(dst, exist_ok=True)
        # Walk and copy only matching extensions; preserve relative dir structure
        for root, _dirs, files in os.walk(src):
            for fn in files:
                ext = os.path.splitext(fn)[1].lower()
                if ext not in KEEP_EXT:
                    continue
                rel = os.path.relpath(root, src)
                dst_dir = dst if rel == '.' else os.path.join(dst, rel)
                os.makedirs(dst_dir, exist_ok=True)
                shutil.copy2(os.path.join(root, fn), os.path.join(dst_dir, fn))
                copied_files += 1
        copied_dirs += 1
    log(f'  -> {copied_dirs} dosnames staged ({copied_files} files, {missing} missing)')
    return copied_dirs, missing


def build_mapping_csv(attempts, disk_titles, top300_dir, out_dir, log):
    """F3d: build mapping.csv linking exodos_dosname -> on_disk_title -> top300_alias."""
    csv_path = os.path.join(out_dir, 'mapping.csv')
    log(f'F3d: generating {csv_path}')

    # Index top300_updates dir names (case-insensitive) from games/ subdir.
    # Multi-location lookup (root-installed dirs, _C/) is handled by the F4 diff harness;
    # mapping.csv just tracks the games/<alias>/ match status.
    top300_set = set()
    top300_games_path = os.path.join(out_dir, 'top300_updates', 'games')
    if os.path.isdir(top300_games_path):
        top300_set = {d.upper() for d in os.listdir(top300_games_path)
                      if os.path.isdir(os.path.join(top300_games_path, d))}

    # Build long-title -> on-disk-dir lookup
    # Sanitization the converter applies: ":" -> " -", "!" -> drop, "*" -> "_", "/" -> "-"
    def san(t):
        t = t.replace(':', ' -')
        t = t.replace('!', '')
        t = t.replace('*', '_')
        t = t.replace('/', '-')
        t = t.replace('\\', '')
        for c in '?<>"|':
            t = t.replace(c, '')
        while '  ' in t:
            t = t.replace('  ', ' ')
        return t.strip()

    disk_set = set(disk_titles)

    rows = []
    matched_top300 = 0
    matched_disk = 0
    for idx, dosname, title in attempts:
        sanitized = san(title) if title else ''
        on_disk = sanitized if sanitized in disk_set else ''
        if on_disk:
            matched_disk += 1
        alias = long_to_top300_alias(on_disk or title or '')
        top300_found = alias in top300_set
        if top300_found:
            matched_top300 += 1
        notes = []
        if not on_disk:
            notes.append('no on-disk dir (conversion failed or sanitization mismatch)')
        if not top300_found:
            notes.append('no Top300_updates entry')
        rows.append({
            'pack_idx': idx,
            'exodos_dosname': dosname,
            'metadata_title': title or '',
            'sanitized_title': sanitized,
            'on_disk_dir': on_disk,
            'top300_alias': alias,
            'top300_found': str(top300_found).lower(),
            'notes': '; '.join(notes),
        })

    with open(csv_path, 'w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()) if rows else
                           ['pack_idx', 'exodos_dosname', 'metadata_title',
                            'sanitized_title', 'on_disk_dir', 'top300_alias',
                            'top300_found', 'notes'])
        w.writeheader()
        w.writerows(rows)

    log(f'  -> {len(rows)} rows, {matched_disk} with on-disk dir, '
        f'{matched_top300} with Top300_updates match')
    return len(rows), matched_disk, matched_top300


def main(argv=None):
    args = parse_args(argv if argv is not None else sys.argv[1:])

    log_path = args.log or find_latest_log()
    if not log_path or not os.path.isfile(log_path):
        print(f'ERROR: F2 log not found (--log to specify): {log_path}', file=sys.stderr)
        return 2
    print(f'F2 log: {log_path}')

    os.makedirs(args.out, exist_ok=True)

    def log(msg):
        print(msg)

    attempts = parse_f2_log(log_path)
    print(f'Parsed {len(attempts)} conversion attempts from log')

    disk_titles = list_disk_titles(args.converter_out)
    print(f'On-disk game dirs in {args.converter_out}\\games\\: {len(disk_titles)}')

    print('\n=== F3a: Top300_updates ground truth ===')
    t300_count = extract_top300_updates(args.top300_updates, args.out, log)

    print('\n=== F3b: eXoDOS source bats ===')
    exo_copied, exo_missing = extract_exodos_source(attempts, args.exodos, args.out, log)

    print('\n=== F3d: mapping.csv ===')
    n_rows, n_disk, n_top300 = build_mapping_csv(
        attempts, disk_titles, args.top300_updates, args.out, log)

    print('\n=== F3 summary ===')
    print(f'  Top300_updates dirs staged:  {t300_count}')
    print(f'  eXoDOS source dirs staged:   {exo_copied} (missing: {exo_missing})')
    print(f'  mapping.csv rows:            {n_rows}')
    print(f'  mapping with on-disk match:  {n_disk}/{n_rows}')
    print(f'  mapping with Top300 match:   {n_top300}/{n_rows}')

    return 0


if __name__ == '__main__':
    sys.exit(main())
