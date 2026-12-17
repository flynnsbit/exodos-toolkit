#!/usr/bin/env python3
"""Bundle and relocate non-system Mach-O dylibs into a self-contained runtime/lib."""

from __future__ import annotations

import os
import shutil
import stat
import subprocess
import sys
from collections import deque
from pathlib import Path

SYSTEM_PREFIXES = ("/usr/lib/", "/System/Library/")


def otool_deps(binary: Path) -> list[str]:
    out = subprocess.check_output(["otool", "-L", str(binary)], text=True)
    deps: list[str] = []
    for line in out.splitlines()[1:]:
        line = line.strip()
        if not line:
            continue
        dep = line.split(" (", 1)[0].strip()
        if dep:
            deps.append(dep)
    return deps


def otool_rpaths(binary: Path) -> list[str]:
    out = subprocess.check_output(["otool", "-l", str(binary)], text=True)
    rpaths: list[str] = []
    lines = out.splitlines()
    for i, line in enumerate(lines):
        if "cmd LC_RPATH" in line:
            for j in range(i + 1, min(i + 6, len(lines))):
                s = lines[j].strip()
                if s.startswith("path "):
                    rpaths.append(s[5:].split(" (offset", 1)[0].strip())
                    break
    return rpaths


def is_macho(path: Path) -> bool:
    if not path.is_file() or path.is_symlink():
        return False
    try:
        with path.open("rb") as fh:
            magic = fh.read(4)
        return magic in (
            b"\xcf\xfa\xed\xfe",  # MH_MAGIC_64
            b"\xce\xfa\xed\xfe",  # MH_MAGIC
            b"\xca\xfe\xba\xbe",  # FAT_MAGIC
            b"\xbe\xba\xfe\xca",  # FAT_CIGAM
        )
    except OSError:
        return False


def resolve_dep(dep: str, owner_orig: Path, rpaths: list[str]) -> Path | None:
    if dep.startswith(SYSTEM_PREFIXES):
        return None
    if dep.startswith("/"):
        p = Path(dep)
        return p.resolve() if p.exists() else None
    if dep.startswith("@loader_path/"):
        rel = dep[len("@loader_path/") :]
        p = (owner_orig.parent / rel).resolve()
        return p if p.exists() else None
    if dep.startswith("@executable_path/"):
        rel = dep[len("@executable_path/") :]
        p = (owner_orig.parent / rel).resolve()
        return p if p.exists() else None
    if dep.startswith("@rpath/"):
        rel = dep[len("@rpath/") :]
        search_dirs: list[Path] = []
        for rp in rpaths:
            if rp.startswith("@loader_path"):
                sub = rp[len("@loader_path") :].lstrip("/")
                search_dirs.append((owner_orig.parent / sub).resolve())
            elif rp.startswith("@executable_path"):
                sub = rp[len("@executable_path") :].lstrip("/")
                search_dirs.append((owner_orig.parent / sub).resolve())
            elif rp.startswith("/"):
                search_dirs.append(Path(rp))
        search_dirs.extend(
            [
                owner_orig.parent,
                Path("/opt/homebrew/lib"),
                Path("/usr/local/lib"),
            ]
        )
        for base in search_dirs:
            cand = base / rel
            if cand.exists():
                return cand.resolve()
    return None


def make_writable(path: Path) -> None:
    mode = path.stat().st_mode
    os.chmod(path, mode | stat.S_IWUSR)


def relocate(bin_dir: Path, lib_dir: Path, orig_bin_map: dict[str, Path]) -> int:
    lib_dir.mkdir(parents=True, exist_ok=True)
    # Map copied filename -> original resolved path (so nested @loader_path resolves cleanly)
    copied_libs: dict[str, Path] = {}
    queue: deque[tuple[Path, Path, bool]] = deque()

    for entry in sorted(bin_dir.iterdir()):
        if is_macho(entry):
            orig = orig_bin_map.get(entry.name, entry)
            queue.append((entry, orig, False))

    while queue:
        target, orig_path, is_lib = queue.popleft()
        make_writable(target)
        deps = otool_deps(target)
        rpaths = otool_rpaths(orig_path)

        if is_lib:
            subprocess.check_call(
                ["install_name_tool", "-id", f"@loader_path/{target.name}", str(target)]
            )

        for dep in deps:
            if dep.startswith(SYSTEM_PREFIXES):
                continue
            # Skip self-ID line if present in otool -L output for dylibs
            if is_lib and os.path.basename(dep) == target.name:
                continue

            resolved = resolve_dep(dep, orig_path, rpaths)
            if resolved is None:
                if dep.startswith("@loader_path/"):
                    continue
                print(f"WARNING: could not resolve {dep} for {target}", file=sys.stderr)
                continue

            # Keep the referenced basename (e.g. libglib-2.0.0.dylib) so soname matches
            dest_name = os.path.basename(dep)
            dest_path = lib_dir / dest_name
            if dest_name not in copied_libs:
                if not dest_path.exists():
                    shutil.copy2(resolved, dest_path)
                copied_libs[dest_name] = resolved
                queue.append((dest_path, resolved, True))

            new_ref = f"@loader_path/{dest_name}" if is_lib else f"@loader_path/../lib/{dest_name}"
            if dep != new_ref:
                subprocess.check_call(
                    ["install_name_tool", "-change", dep, new_ref, str(target)]
                )

    # Verify no /opt/homebrew or /usr/local references remain
    leaks: list[str] = []
    for folder in (bin_dir, lib_dir):
        for entry in sorted(folder.iterdir()):
            if not is_macho(entry):
                continue
            for dep in otool_deps(entry):
                if dep.startswith(("/opt/homebrew/", "/usr/local/")):
                    leaks.append(f"{entry.name} -> {dep}")
    if leaks:
        print("ERROR: unrelocated dylib references remain:", file=sys.stderr)
        for leak in leaks:
            print("  ", leak, file=sys.stderr)
        return 1

    print(f"Relocated {len(copied_libs)} dylib(s) into {lib_dir}")
    return 0


def main() -> int:
    if len(sys.argv) < 3:
        print("Usage: relocate_dylibs.py <runtime_bin_dir> <runtime_lib_dir> [name=orig_path ...]")
        return 2
    bin_dir = Path(sys.argv[1]).resolve()
    lib_dir = Path(sys.argv[2]).resolve()
    orig_map: dict[str, Path] = {}
    for arg in sys.argv[3:]:
        if "=" in arg:
            k, v = arg.split("=", 1)
            orig_map[k] = Path(v).resolve()
    return relocate(bin_dir, lib_dir, orig_map)


if __name__ == "__main__":
    raise SystemExit(main())
