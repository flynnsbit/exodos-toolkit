"""
Reshape the baseline ExoDOSConverter output into the dosforge-friendly
layout the user asked for:

  out/baseline-001-reshaped/
    vhd-root/                ← dosforge will hydrate this onto C:\
      games/<Long Title>/    (game payloads + autorun.bat + launchers)
      mymenu/                (MyMenu binaries + INI)
      manuals/               (PDF manuals; small enough to live on VHD)
    media/                   ← stays external on MiSTer SD; not in VHD
      cd/<dosname>/...
      floppy/<dosname>/...
      bootdisk/<dosname>/...

The reshape is non-destructive: copies (not moves) so the original
baseline-001/ tree is preserved for comparison.
"""

import os
import shutil
import sys


SRC = r'C:\Projects\ExoDosToolkit\out\baseline-001'
DST = r'C:\Projects\ExoDosToolkit\out\baseline-001-reshaped'


def copytree_safe(src, dst):
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.copytree(src, dst)


def main():
    if not os.path.isdir(SRC):
        print('Missing baseline source:', SRC)
        return 1

    if os.path.exists(DST):
        print('Removing existing reshape target:', DST)
        shutil.rmtree(DST)

    os.makedirs(os.path.join(DST, 'vhd-root'), exist_ok=True)
    os.makedirs(os.path.join(DST, 'media'), exist_ok=True)

    # --- vhd-root contents ---
    for folder in ('games', 'mymenu', 'manuals'):
        srcDir = os.path.join(SRC, folder)
        if os.path.isdir(srcDir):
            dstDir = os.path.join(DST, 'vhd-root', folder)
            print('  copy  %s/  ->  vhd-root/%s/' % (folder, folder))
            copytree_safe(srcDir, dstDir)

    # --- media contents (under SRC/ao486/) ---
    ao486 = os.path.join(SRC, 'ao486')
    if os.path.isdir(ao486):
        for media in ('cd', 'floppy', 'bootdisk'):
            srcDir = os.path.join(ao486, media)
            if os.path.isdir(srcDir):
                dstDir = os.path.join(DST, 'media', media)
                print('  copy  ao486/%s/  ->  media/%s/' % (media, media))
                copytree_safe(srcDir, dstDir)

    # --- size report ---
    def folderSize(p):
        total = 0
        for root, _, files in os.walk(p):
            for f in files:
                try:
                    total += os.path.getsize(os.path.join(root, f))
                except OSError:
                    pass
        return total

    print()
    print('=== reshape complete ===')
    print('output root: %s' % DST)
    print()
    for top in ('vhd-root', 'media'):
        topPath = os.path.join(DST, top)
        if not os.path.isdir(topPath):
            continue
        topSize = folderSize(topPath)
        print('  %-12s  %8.1f MB' % (top + '/', topSize / 1024 / 1024))
        for entry in sorted(os.listdir(topPath)):
            entryPath = os.path.join(topPath, entry)
            if os.path.isdir(entryPath):
                sz = folderSize(entryPath)
                print('    %-20s  %8.1f MB' % (entry + '/', sz / 1024 / 1024))

    return 0


if __name__ == '__main__':
    sys.exit(main())
