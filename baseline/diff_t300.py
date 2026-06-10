"""
Phase F4 - three-way diff harness for Top 300 regression.

For each game in baseline/ground-truth/mapping.csv:
- Find converter output (D:\\ExoDosBuilds\\Top300Games-tdl\\games\\<on_disk_dir>\\)
- Find Top300_updates ground truth (baseline\\ground-truth\\top300_updates\\<top300_alias>\\)
- Diff key launcher bats (1_Start.bat, 3_Setup.bat, autorun.bat)
- Classify each diff line into one of:
    R-known          rule already captured (R1 imgset->imgtry, R2 pause->@jchoice, R4 @echo off, etc.)
    R-new            pattern seen in >=2 games but not yet a rule          <- CANDIDATES for new misterbatrules.py rules
    R-game-specific  truly per-game variation, seen in 1 game only         <- CANDIDATES for overrides.csv rows
    R-baseline-bug   converter has a pre-Phase-D bug (e.g. concatenated lines)
    R-cosmetic       whitespace, comment, ordering with no semantic effect
    R-comparison-noise  known layout-translation artifacts (Top300 E:\\ layout vs converter's games/ layout)

Outputs:
    <out>/report.md          aggregate report
    <out>/per-game/<dosname>.md   per-game detail (only games with non-trivial diffs)
    <out>/summary.csv        per-game counts (for F5 progress tracking)

Phase F5 success criterion: zero R-new and zero un-overridden R-game-specific
diffs across all games. R-cosmetic and R-comparison-noise are allowed.

Usage:
    python baseline/diff_t300.py
    python baseline/diff_t300.py --converter-out D:\\ExoDosBuilds\\Top300Games-tdl --out D:\\ExoDosBuilds\\t300-diff-001
"""

import argparse
import csv
import difflib
import os
import re
import sys
from collections import Counter, defaultdict

DEFAULT_REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))


def parse_args(argv):
    p = argparse.ArgumentParser(description='Phase F4 three-way diff harness.')
    p.add_argument('--mapping',
                   default=os.path.join(DEFAULT_REPO_ROOT, 'baseline', 'ground-truth', 'mapping.csv'))
    p.add_argument('--converter-out',
                   default=r'D:\ExoDosBuilds\Top300Games-tdl')
    p.add_argument('--top300',
                   default=os.path.join(DEFAULT_REPO_ROOT, 'baseline', 'ground-truth', 'top300_updates'))
    p.add_argument('--exodos-source',
                   default=os.path.join(DEFAULT_REPO_ROOT, 'baseline', 'ground-truth', 'exodos_source'))
    p.add_argument('--out',
                   default=r'D:\ExoDosBuilds\t300-diff-001')
    p.add_argument('--files', nargs='*',
                   default=['1_Start.bat', '3_Setup.bat', '4_Edit.bat', 'autorun.bat'],
                   help='Key files to diff per game (default: %(default)s)')
    return p.parse_args(argv)


# ---------------------------------------------------------------------------
# Classifier rules - ordered. First match wins for a given (minus, plus) pair.
# ---------------------------------------------------------------------------

# Categories (display order in report)
CATEGORIES = [
    'R-known',
    'R-comparison-noise',
    'R-cosmetic',
    'R-baseline-bug',
    'R-new',
    'R-game-specific',
]


def classify_pair(minus, plus):
    """Classify a (-line, +line) diff pair OR a (-line, None) / (None, +line).

    Returns (category, label) tuple.
    """
    m = (minus or '').strip()
    p = (plus or '').strip()
    m_lower = m.lower()
    p_lower = p.lower()

    # ---- R-known rules ----

    # R1: imgset -> CALL imgtry (with CHD fallback chain)
    if re.match(r'^imgset\s+(ide\d+|fdd\d+)\s+', m_lower) and \
       re.match(r'^call\s+imgtry\s+(ide\d+|fdd\d+)\s+', p_lower):
        return ('R-known', 'R1 imgset->imgtry CHD chain')

    # R1 also: standalone "imgset ide10 "/cd/X/d"" dummy unmounts that disappear
    # in imgtry world (paired with nothing or with the imgtry line that follows)
    if re.match(r'^imgset\s+ide\d+\s+"[^"]*[/\\]d"\s*$', m_lower) and plus is None:
        return ('R-known', 'R1 imgset dummy-unmount dropped (imgtry handles inline)')

    # R2: pause -> @jchoice
    if m_lower == 'pause' and p_lower == '@jchoice':
        return ('R-known', 'R2 pause->@jchoice')

    # R2 also: -pause / +nothing if the line gets removed (some games drop it entirely)
    if m_lower == 'pause' and plus is None:
        return ('R-known', 'R2 pause removed')

    # R2 also: nothing -> @jchoice (injection)
    if minus is None and p_lower == '@jchoice':
        return ('R-known', 'R2 @jchoice injected')

    # R4: @echo off injection
    if minus is None and p_lower == '@echo off':
        return ('R-known', 'R4 @echo off injected')

    # ---- R-comparison-noise ----

    # Top300's "cd <dosname>" before the in-game cd (Top300 launches from E:\GAMES\,
    # needs to navigate into game dir first; converter launches from games/<title>/ already)
    if minus is None and re.match(r'^cd\s+\S+$', p_lower) and \
       len(p_lower.split()) == 2 and not p_lower.startswith('cd\\') and not p_lower.startswith('cd c:'):
        return ('R-comparison-noise', 'Top300 inserted cd <dosname> for E:\\GAMES\\ layout')

    # E:\GAMES\... vs C:\GAMES\... path swap (per Decision #9)
    if minus and plus:
        m_norm = m.replace('E:\\', 'C:\\').replace('e:\\', 'C:\\').replace('E:/', 'C:/').replace('e:/', 'C:/')
        if m_norm.lower() == p.lower():
            return ('R-comparison-noise', 'E:\\GAMES\\ -> C:\\GAMES\\ drive-letter swap')

    # Blank-line difference
    if (minus is None and p == '') or (plus is None and m == ''):
        return ('R-cosmetic', 'blank line added/removed')

    # ---- R-cosmetic ----

    if minus and plus and m.lower() == p.lower() and m != p:
        return ('R-cosmetic', 'case-only change')

    if minus and plus:
        # Whitespace-only difference
        if re.sub(r'\s+', ' ', m).strip() == re.sub(r'\s+', ' ', p).strip():
            return ('R-cosmetic', 'whitespace-only change')

    # ---- R-baseline-bug ----

    # Concatenated newline-missing bug observed in t1: "call runcall run"
    if minus and re.search(r'(call\s+run(?:\.bat)?)\s*\1', m_lower):
        return ('R-baseline-bug', 'concatenated call run.bat (missing CRLF)')

    # ---- Default: R-new (unique vs game-specific decided later by aggregation) ----

    return ('R-new', 'unclassified diff')


def normalize_line(line):
    """Strip trailing whitespace and CR. Preserve content."""
    return line.rstrip('\r\n').rstrip()


def read_bat(path):
    """Read a bat file with multiple encoding fallbacks. Returns list of normalized lines."""
    if not os.path.isfile(path):
        return None
    for enc in ('cp437', 'latin-1', 'utf-8'):
        try:
            with open(path, 'r', encoding=enc) as f:
                return [normalize_line(l) for l in f.readlines()]
        except UnicodeDecodeError:
            continue
    # Final fallback - binary read with replacement
    with open(path, 'rb') as f:
        text = f.read().decode('latin-1', errors='replace')
    return [normalize_line(l) for l in text.split('\n')]


def diff_files(converter_lines, top300_lines):
    """Return list of (minus, plus, category, label) tuples for non-equal lines.

    Pairs adjacent -/+ lines from unified diff output.
    """
    if converter_lines is None and top300_lines is None:
        return []
    if converter_lines is None:
        return [(None, l, *classify_pair(None, l)) for l in top300_lines]
    if top300_lines is None:
        return [(l, None, *classify_pair(l, None)) for l in converter_lines]

    # Use ndiff for line-by-line comparison with pairing-friendly output
    result = []
    pending_minus = []
    sm = difflib.SequenceMatcher(a=converter_lines, b=top300_lines, autojunk=False)
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal':
            continue
        minus_block = converter_lines[i1:i2]
        plus_block = top300_lines[j1:j2]
        # Pair lines positionally; extras get None
        max_len = max(len(minus_block), len(plus_block))
        for k in range(max_len):
            m = minus_block[k] if k < len(minus_block) else None
            p = plus_block[k] if k < len(plus_block) else None
            cat, label = classify_pair(m, p)
            result.append((m, p, cat, label))
    return result


def diff_game(row, args):
    """Diff one game's key files. Returns dict with per-file diffs + summary."""
    dosname = row['exodos_dosname']
    on_disk = row['on_disk_dir']
    top300_alias = row['top300_alias']
    top300_found = row['top300_found'] == 'true'

    out = {
        'dosname': dosname,
        'title': row['metadata_title'],
        'on_disk': on_disk,
        'top300_alias': top300_alias,
        'top300_found': top300_found,
        'skipped': None,
        'per_file': {},  # filename -> list of (m, p, cat, label)
        'category_counts': Counter(),
    }

    if not on_disk:
        out['skipped'] = 'no converter output (conversion failed)'
        return out
    if not top300_found:
        out['skipped'] = 'no Top300_updates ground truth'
        return out

    conv_dir = os.path.join(args.converter_out, 'games', on_disk)
    t300_dir = os.path.join(args.top300, top300_alias)

    if not os.path.isdir(conv_dir):
        out['skipped'] = f'converter dir missing: {conv_dir}'
        return out
    if not os.path.isdir(t300_dir):
        out['skipped'] = f'Top300 dir missing: {t300_dir}'
        return out

    for fn in args.files:
        conv_lines = read_bat(os.path.join(conv_dir, fn))
        t300_lines = read_bat(os.path.join(t300_dir, fn))
        if conv_lines is None and t300_lines is None:
            continue
        diffs = diff_files(conv_lines, t300_lines)
        if not diffs:
            continue
        out['per_file'][fn] = diffs
        for _, _, cat, _ in diffs:
            out['category_counts'][cat] += 1

    return out


def fmt_line(line):
    if line is None:
        return ''
    return line if line.strip() else '(blank)'


def write_per_game_report(out_path, game):
    with open(out_path, 'w', encoding='utf-8') as f:
        f.write(f'# {game["dosname"]} - {game["title"]}\n\n')
        f.write(f'- on_disk_dir: `{game["on_disk"]}`\n')
        f.write(f'- top300_alias: `{game["top300_alias"]}`\n\n')

        for fn, diffs in game['per_file'].items():
            f.write(f'## {fn}\n\n')
            # Group by category for readability
            by_cat = defaultdict(list)
            for d in diffs:
                by_cat[d[2]].append(d)
            for cat in CATEGORIES:
                if cat not in by_cat:
                    continue
                f.write(f'### {cat} ({len(by_cat[cat])})\n\n')
                for m, p, _, label in by_cat[cat]:
                    f.write(f'- _{label}_\n')
                    if m is not None:
                        f.write(f'  - converter: `{fmt_line(m)}`\n')
                    if p is not None:
                        f.write(f'  - top300:    `{fmt_line(p)}`\n')
                f.write('\n')


def write_aggregate_report(out_path, games, args, totals, file_totals,
                           pattern_counts, skipped_by_reason):
    n_total = len(games)
    n_with_diffs = sum(1 for g in games if g['per_file'])
    n_skipped = sum(1 for g in games if g['skipped'])
    n_clean = n_total - n_skipped - n_with_diffs

    with open(out_path, 'w', encoding='utf-8') as f:
        f.write('# Phase F4 - Three-Way Diff Report\n\n')
        f.write(f'- Converter output: `{args.converter_out}`\n')
        f.write(f'- Top300 ground truth: `{args.top300}`\n')
        f.write(f'- eXoDOS source: `{args.exodos_source}`\n')
        f.write(f'- Files diffed per game: {", ".join(args.files)}\n\n')

        f.write('## Headline\n\n')
        f.write(f'| | Count |\n|---|---|\n')
        f.write(f'| Total games in mapping | {n_total} |\n')
        f.write(f'| Skipped (no Top300 or no converter output) | {n_skipped} |\n')
        f.write(f'| Clean (zero diffs) | {n_clean} |\n')
        f.write(f'| With non-trivial diffs | {n_with_diffs} |\n')
        f.write('\n')

        f.write('## Aggregate category counts (all games)\n\n')
        f.write('| Category | Diff lines | Notes |\n|---|---|---|\n')
        cat_notes = {
            'R-known': 'pattern already captured in plan.md (R1-R4 etc.); will close when Phase D rules engine emits the new shape',
            'R-comparison-noise': 'known E:->C: / layout-translation artifacts (Decision #9); ignore',
            'R-cosmetic': 'whitespace/case/blank-line only; ignore',
            'R-baseline-bug': 'pre-Phase-D converter bug (e.g. concatenated call run.bat); fix in Phase B',
            'R-new': 'NOT YET CLASSIFIED - candidate for new misterbatrules.py rule (>=2 games) or overrides.csv (1 game). Triage in F5.',
            'R-game-specific': 'occurs in only one game; candidate for overrides.csv row',
        }
        for cat in CATEGORIES:
            f.write(f'| {cat} | {totals[cat]} | {cat_notes.get(cat, "")} |\n')
        f.write('\n')
        total_diff_lines = sum(totals.values())
        non_noise = sum(totals[c] for c in CATEGORIES
                        if c not in ('R-comparison-noise', 'R-cosmetic'))
        f.write(f'**Total diff lines:** {total_diff_lines}  \n')
        f.write(f'**Non-cosmetic non-noise diff lines:** {non_noise}  \n')
        f.write(f'**F5 success criterion: R-new + un-overridden R-game-specific = 0** '
                f'(currently {totals["R-new"]} R-new diffs surfaced)\n\n')

        f.write('## Per-file category counts\n\n')
        f.write('| File | ' + ' | '.join(CATEGORIES) + ' | Total |\n')
        f.write('|' + '---|' * (len(CATEGORIES) + 2) + '\n')
        for fn in args.files:
            row = file_totals.get(fn, Counter())
            cells = [fn] + [str(row[c]) for c in CATEGORIES] + [str(sum(row.values()))]
            f.write('| ' + ' | '.join(cells) + ' |\n')
        f.write('\n')

        f.write('## Top R-new patterns (sorted by frequency)\n\n')
        f.write('Patterns appearing >=2 games are candidates for new misterbatrules.py rules. '
                'Patterns appearing in 1 game are candidates for overrides.csv.\n\n')
        f.write('| Frequency | Sample minus line | Sample plus line |\n|---|---|---|\n')
        sorted_patterns = sorted(pattern_counts.items(), key=lambda x: -x[1]['count'])
        for sig, info in sorted_patterns[:50]:
            count = info['count']
            m = (info['sample_minus'] or '').replace('|', '\\|')[:80]
            p = (info['sample_plus'] or '').replace('|', '\\|')[:80]
            f.write(f'| {count} | `{m}` | `{p}` |\n')
        f.write('\n')

        f.write('## Skipped games\n\n')
        for reason, lst in sorted(skipped_by_reason.items(), key=lambda x: -len(x[1])):
            f.write(f'### {reason} ({len(lst)} games)\n\n')
            for g in lst:
                f.write(f'- `{g["dosname"]}` - {g["title"]}\n')
            f.write('\n')

        f.write('## Per-game detail\n\n')
        f.write(f'See `per-game/<dosname>.md` for each game with diffs. Total: {n_with_diffs} files.\n')


def write_summary_csv(out_path, games):
    with open(out_path, 'w', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(['dosname', 'title', 'on_disk', 'top300_alias', 'skipped'] + CATEGORIES + ['total'])
        for g in games:
            counts = g['category_counts']
            total = sum(counts.values())
            w.writerow([g['dosname'], g['title'], g['on_disk'], g['top300_alias'],
                        g['skipped'] or ''] +
                       [counts[c] for c in CATEGORIES] +
                       [total])


def signature(m, p):
    """Make a hashable signature for an R-new diff pair, normalizing common variations."""
    def norm(s):
        if s is None:
            return ''
        # Replace concrete values with placeholders so similar patterns aggregate
        s = re.sub(r'"[^"]*"', '"<STR>"', s)
        s = re.sub(r'\b\d+\b', '<NUM>', s)
        s = re.sub(r'\bide\d+\b', 'ide<N>', s, flags=re.IGNORECASE)
        s = re.sub(r'\bfdd\d+\b', 'fdd<N>', s, flags=re.IGNORECASE)
        s = re.sub(r'\s+', ' ', s).strip().lower()
        return s
    return (norm(m), norm(p))


def main(argv=None):
    args = parse_args(argv if argv is not None else sys.argv[1:])

    if not os.path.isfile(args.mapping):
        print(f'ERROR: mapping CSV not found: {args.mapping}', file=sys.stderr)
        return 2

    os.makedirs(args.out, exist_ok=True)
    per_game_dir = os.path.join(args.out, 'per-game')
    os.makedirs(per_game_dir, exist_ok=True)

    with open(args.mapping, encoding='utf-8') as f:
        rows = list(csv.DictReader(f))

    print(f'Mapping rows: {len(rows)}')
    print(f'Converter out: {args.converter_out}')
    print(f'Top300 dir:    {args.top300}')
    print(f'Output:        {args.out}')
    print()

    games = []
    totals = Counter()
    file_totals = defaultdict(Counter)
    pattern_counts = defaultdict(lambda: {'count': 0, 'sample_minus': None, 'sample_plus': None})
    skipped_by_reason = defaultdict(list)

    for row in rows:
        game = diff_game(row, args)
        games.append(game)

        if game['skipped']:
            skipped_by_reason[game['skipped']].append(game)
            continue

        # Aggregate counters
        for cat, n in game['category_counts'].items():
            totals[cat] += n
        for fn, diffs in game['per_file'].items():
            for _, _, cat, _ in diffs:
                file_totals[fn][cat] += 1
            # Track R-new patterns for the candidate-rule report
            for m, p, cat, _ in diffs:
                if cat == 'R-new':
                    sig = signature(m, p)
                    info = pattern_counts[sig]
                    info['count'] += 1
                    if info['sample_minus'] is None:
                        info['sample_minus'] = m
                        info['sample_plus'] = p

        # Write per-game report for non-trivial diffs
        if game['per_file']:
            write_per_game_report(
                os.path.join(per_game_dir, f'{game["dosname"]}.md'), game)

    # Promote R-new diffs that occur in only 1 game to R-game-specific (post-aggregation)
    # Walk through, find the signatures with count=1, and reclassify in totals/file_totals.
    # (per-game reports keep R-new label; that's fine for triage.)
    single_pattern_count = sum(1 for info in pattern_counts.values() if info['count'] == 1)
    multi_pattern_count = sum(1 for info in pattern_counts.values() if info['count'] > 1)
    single_diff_lines = sum(info['count'] for info in pattern_counts.values() if info['count'] == 1)
    multi_diff_lines = sum(info['count'] for info in pattern_counts.values() if info['count'] > 1)

    # Move single-occurrence R-new -> R-game-specific in totals
    totals['R-game-specific'] = single_diff_lines
    totals['R-new'] = multi_diff_lines
    # Don't touch file_totals - leave as initial classification

    print('--- writing reports ---')
    write_aggregate_report(os.path.join(args.out, 'report.md'),
                            games, args, totals, file_totals, pattern_counts, skipped_by_reason)
    write_summary_csv(os.path.join(args.out, 'summary.csv'), games)

    print(f'Aggregate counts:')
    for cat in CATEGORIES:
        print(f'  {cat:22s}  {totals[cat]}')
    print(f'\nR-new distinct patterns: {multi_pattern_count} (seen in >=2 games)')
    print(f'R-game-specific distinct patterns: {single_pattern_count} (1 game)')

    n_skipped = sum(1 for g in games if g['skipped'])
    n_with_diffs = sum(1 for g in games if g['per_file'])
    n_clean = len(games) - n_skipped - n_with_diffs
    print(f'\nGames clean (zero diffs):       {n_clean}')
    print(f'Games with non-trivial diffs:   {n_with_diffs}')
    print(f'Games skipped:                  {n_skipped}')
    print(f'\nReports: {args.out}\\report.md, summary.csv, per-game/*.md')

    return 0


if __name__ == '__main__':
    sys.exit(main())
