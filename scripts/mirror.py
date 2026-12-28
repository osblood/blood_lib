#!/usr/bin/env python3
"""Makes folders the same as others: mirror.py [--read-only] [--keep NAME] FROM TO [FROM TO ...]
Only what differs is written, and keeps its time, so nothing is built again without a reason. NAME in TO
is left alone. (Not rsync: that of macOS knows other options.)"""
import filecmp, os, shutil, sys


def mirror(source, to, read_only=False, keep=()):
    if not os.path.isdir(source): sys.exit(f"{source} is not there")
    os.makedirs(to, exist_ok=True)
    here = {e.name: e for e in os.scandir(source) if e.name not in keep}
    for e in list(os.scandir(to)):
        if e.name in keep or e.name in here and e.is_dir(follow_symlinks=False) == here[e.name].is_dir(): continue
        shutil.rmtree(e.path) if e.is_dir(follow_symlinks=False) else os.remove(e.path)
    for name, e in here.items():
        b = os.path.join(to, name)
        if e.is_dir(): mirror(e.path, b, read_only); continue
        if not (os.path.exists(b) and filecmp.cmp(e.path, b, shallow=False)):
            if os.path.lexists(b): os.remove(b)
            shutil.copy2(e.path, b)
        mode = os.stat(e.path).st_mode & 0o777
        mode = mode & 0o555 if read_only else mode | 0o200
        if os.stat(b).st_mode & 0o777 != mode: os.chmod(b, mode)


if __name__ == "__main__":
    args, read_only, keep = sys.argv[1:], False, []
    while args and args[0].startswith("--"):
        if args.pop(0) == "--read-only": read_only = True
        else: keep.append(args.pop(0))
    if not args or len(args) % 2: sys.exit(__doc__)
    for a, b in zip(args[::2], args[1::2]): mirror(a, b, read_only, keep)
