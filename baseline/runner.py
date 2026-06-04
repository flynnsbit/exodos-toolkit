"""
Headless runner for the existing ExoDOSConverter MiSTer flow.

Purpose: produce the t1 baseline build for the 5-game pack
(Prince89, CKeen4, DOOM, WC, 7thguest) using whatever the current
converter code produces today, so we have an apples-to-apples
"before" snapshot to compare against the new flow.

Skips the Linux-only ao486 VHD build step at the end (Windows lacks
mformat/mcopy/qemu-img). The converter logs an ERROR for that but
continues; all earlier staging artefacts are preserved.
"""

import os
import sys
import time

CONVERTER_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                             '..', 'ExoDOSConverter')
CONVERTER_DIR = os.path.abspath(CONVERTER_DIR)
sys.path.insert(0, CONVERTER_DIR)

from exoappstate import ExoAppState
from logger import Logger


OUT_ROOT = r'C:\Projects\ExoDosToolkit\out'
BUILD_NAME = 'baseline-001'
COLLECTION_DIR = r'G:\eXoDOS'
PICKS = ['Prince89', 'CKeen4', 'DOOM', 'WC', '7thguest']


def main():
    os.makedirs(OUT_ROOT, exist_ok=True)
    logger = Logger()
    state = ExoAppState(CONVERTER_DIR, logger)

    state.setValue('collectionDir', COLLECTION_DIR)
    state.setValue('outputDir', OUT_ROOT)
    state.setValue('conversionType', 'MiSTer')
    state.setValue('downloadOnDemand', '1')
    state.setValue('genreSubFolders', '0')
    state.setValue('longGameFolder', '1')
    state.setValue('debugMode', '1')

    print('--- refreshing collection ---')
    if not state.refreshCollection(buildCache=False):
        print('Collection refresh failed.')
        return 1

    print('Loaded %i games in collection metadata' % len(state.fullnameToGameDir))

    reverse = {v.lower(): k for k, v in state.fullnameToGameDir.items()}
    selected, missing = [], []
    for pick in PICKS:
        full = reverse.get(pick.lower())
        if full:
            selected.append(full)
        else:
            missing.append(pick)

    if missing:
        print('MISSING in collection:', missing)
        return 1

    state.selectedGames = sorted(selected)
    state.setBuildOutputName(BUILD_NAME)

    print('Selected for conversion (%i):' % len(selected))
    for s in state.selectedGames:
        print('  -', s, '->', state.fullnameToGameDir[s])

    start = time.time()
    ok = state.runConversion()
    elapsed = time.time() - start
    print('--- conversion result: %s (%.1fs) ---' % (ok, elapsed))
    return 0 if ok else 2


if __name__ == '__main__':
    sys.exit(main())
