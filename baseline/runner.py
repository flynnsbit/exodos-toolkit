"""
Headless runner for the existing ExoDOSConverter MiSTer flow (Phase F regression).

Usage examples:
    python runner.py --packlist packlists/Top300Games.lst                     # TDL mode, default out
    python runner.py --packlist packlists/Top300Games.lst --launcher mymenu   # MyMenu mode
    python runner.py --packlist packlists/Top500.lst --launcher tdl --name t500-pack-001

Defaults match the locked storage layout (plan.md "External reference assets"):
    --out         D:\\ExoDosBuilds
    --collection  G:\\eXoDOS
    --launcher    tdl  (Phase F rule-development regression mode; see plan.md Decision #11)

Phase F notes:
- The pre-Phase-D converter doesn't yet honor --launcher (it always emits the
  current MyMenu-flavoured output). --launcher is plumbed through as
  forward-compat metadata + build-name suffix so baseline snapshots are clearly
  labeled. Will be honored once Phase D8 wires TDLindexer.index() into the
  pipeline.
- Skips the Linux-only ao486 VHD build step at the end on Windows (qemu-img /
  mtools / sfdisk / fatresize unavailable). The converter logs an ERROR for
  that but continues; all earlier staging artefacts are preserved. The new
  cross-platform dosforge driver lands in Phase C.

Historical (t1 baseline 2026-06-03): runner.py drove a hardcoded 5-element
PICKS list (Prince89, CKeen4, DOOM, WC, 7thguest) against
C:\\Projects\\ExoDosToolkit\\out. Phase F1 generalises this to take arbitrary
packlist files and writes to D:\\ExoDosBuilds.
"""

import argparse
import os
import sys
import time

CONVERTER_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                             '..', 'ExoDOSConverter')
CONVERTER_DIR = os.path.abspath(CONVERTER_DIR)
sys.path.insert(0, CONVERTER_DIR)

from exoappstate import ExoAppState  # noqa: E402
from logger import Logger  # noqa: E402


DEFAULT_OUT_ROOT = r'D:\ExoDosBuilds'
DEFAULT_COLLECTION = r'G:\eXoDOS'


def parse_args(argv):
    p = argparse.ArgumentParser(
        description='ExoDOSConverter headless regression runner (Phase F).',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog='See plan.md Phase F for context. baseline/packlists/ holds curated packlist files.')
    p.add_argument('--packlist', required=True,
                   help='Path to a packlist .lst/.txt file (one game display name per line, '
                        'matching <Title> values in eXoDOS MS-DOS.xml; format consumed by '
                        'ExoAppState.loadCustomSelection())')
    p.add_argument('--launcher', choices=['tdl', 'mymenu', 'none'], default='tdl',
                   help='MiSTer launcher mode for the produced pack '
                        '(default: tdl, the Phase F regression mode). Forward-compat: '
                        'honored once Phase D8 lands; currently logged + used as build-name suffix only.')
    p.add_argument('--out', default=DEFAULT_OUT_ROOT,
                   help='Root directory for build output (default: %s)' % DEFAULT_OUT_ROOT)
    p.add_argument('--collection', default=DEFAULT_COLLECTION,
                   help='Path to the eXoDOS v6 collection root (default: %s)' % DEFAULT_COLLECTION)
    p.add_argument('--name', default=None,
                   help='Build-output name (default: derived from packlist stem + --launcher, '
                        'e.g. "Top300Games-tdl")')
    return p.parse_args(argv)


def main(argv=None):
    args = parse_args(argv if argv is not None else sys.argv[1:])

    packlist = os.path.abspath(args.packlist)
    if not os.path.isfile(packlist):
        print('ERROR: packlist not found: %s' % packlist, file=sys.stderr)
        return 2

    build_name = args.name or '%s-%s' % (
        os.path.splitext(os.path.basename(packlist))[0], args.launcher)

    out_root = os.path.abspath(args.out)
    os.makedirs(out_root, exist_ok=True)

    logger = Logger()
    state = ExoAppState(CONVERTER_DIR, logger)

    state.setValue('collectionDir', args.collection)
    state.setValue('outputDir', out_root)
    state.setValue('conversionType', 'MiSTer')
    state.setValue('downloadOnDemand', '1')
    state.setValue('genreSubFolders', '0')
    state.setValue('longGameFolder', '1')
    state.setValue('debugMode', '1')
    state.setValue('selectionPath', packlist)
    # Forward-compat: misterLauncher not yet honored by pre-Phase-D converter.
    # Stored for traceability; Phase D8 wires this in.
    state.setValue('misterLauncher', args.launcher)

    print('--- Phase F1 regression runner ---')
    print('  packlist:    %s' % packlist)
    print('  launcher:    %s  (forward-compat; honored once Phase D8 lands)' % args.launcher)
    print('  out:         %s' % out_root)
    print('  collection:  %s' % args.collection)
    print('  build name:  %s' % build_name)

    print('--- refreshing collection ---')
    if not state.refreshCollection(buildCache=False):
        print('Collection refresh failed.', file=sys.stderr)
        return 1

    print('Loaded %i games in collection metadata' % len(state.fullnameToGameDir))

    state.loadCustomSelection()
    selected = state.selectedGames
    if not selected:
        print('ERROR: packlist produced 0 selected games. Check that titles match '
              'eXoDOS <Title> values in MS-DOS.xml.', file=sys.stderr)
        return 1

    print('Selected for conversion: %i games' % len(selected))
    if len(selected) <= 10:
        for s in selected:
            print('  -', s)
    else:
        for s in selected[:5]:
            print('  -', s)
        print('  ... (%i more) ...' % (len(selected) - 10))
        for s in selected[-5:]:
            print('  -', s)

    state.setBuildOutputName(build_name)

    start = time.time()
    ok = state.runConversion()
    elapsed = time.time() - start
    print('--- conversion result: %s (%.1fs) ---' % (ok, elapsed))
    return 0 if ok else 2


if __name__ == '__main__':
    sys.exit(main())
