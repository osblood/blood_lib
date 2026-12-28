#!/usr/bin/env python3
"""Builds a program with a window on a Linux machine without the UI libraries in the system.

    build_window.py PACKAGE.main target/NAME        in the folder of the repo

It builds a copy in target/window-VERSION: the package and the packages it needs from this repo, `ui` from
the Blood checkout at the version in workspace.blood, and the libraries in ~/.local/blood-ui.
BLOOD_SRC and BLOOD_UI_HOME say that these two are somewhere else.
"""
import os, re, shutil, subprocess, sys
from pathlib import Path

OF_UI = "abi color gpu motion zip xml verify image ui ui/authority ui/doc ui/handoff ui/render_plan ui/tokens".split()
NAMES = {p.replace("/", ".") for p in OF_UI}


def packages(repo):
    """The packages of the workspace: name -> (folder, manifest)."""
    text = (repo / "workspace.blood").read_text()
    out = {}
    for m in re.findall(r'"([^"]+)"', re.search(r"members:\s*\[(.*?)\]", text, re.S)[1]):
        for d in sorted(repo.glob(m)):
            if (d / "package.blood").is_file():
                manifest = (d / "package.blood").read_text()
                out[re.search(r'name:\s*"([^"]+)"', manifest)[1]] = (d.relative_to(repo), manifest)
    return out, re.search(r'toolchain:\s*"([^"]+)"', text)[1]


def main(entry, out):
    repo, home = Path.cwd(), Path.home()
    source = Path(os.environ.get("BLOOD_SRC", home / "hero/code/blood"))
    libraries = Path(os.environ.get("BLOOD_UI_HOME", home / ".local/blood-ui"))
    if not (libraries / "bin/ui-clang").exists(): sys.exit(f"{libraries} is not there: see the manual of blood_lib, A Window That Can Be Tested")
    all_, version = packages(repo)
    stage = repo / f"target/window-{version}"
    if not (stage / "ready").exists():
        stage.mkdir(parents=True, exist_ok=True)
        tar = subprocess.Popen(["git", "-C", source, "archive", f"v{version}", *(f"pkg/{p}" for p in OF_UI if "/" not in p)], stdout=subprocess.PIPE)
        subprocess.run(["tar", "-x", "-C", stage], stdin=tar.stdout, check=True)
        if tar.wait(): sys.exit(f"{source} has no v{version}")
        (stage / "ready").touch()
    need, todo = [], [max((n for n in all_ if entry.startswith(n + ".")), key=len, default=None)]
    if todo == [None]: sys.exit(f"no package in workspace.blood has {entry}")
    while todo:
        name = todo.pop()
        if name in need: continue
        need.append(name)
        todo += [d for d in re.findall(r'Dep\s*\{\s*name:\s*"([^"]+)"', all_[name][1]) if d in all_]
    for name in need:
        folder, manifest = all_[name]
        (stage / folder).mkdir(parents=True, exist_ok=True)
        subprocess.run(["rsync", "-rlpt", "--delete", "--chmod=Fu+w", "--exclude=/package.blood", f"{repo / folder}/", f"{stage / folder}/"], check=True)
        # `ui` and what it needs come from the copy; other packages of Blood stay as they are.
        lines = []
        for line in manifest.splitlines(True):
            dep = re.search(r'Dep\s*\{\s*name:\s*"([^"]+)"', line)
            if dep and dep[1] in NAMES: line = re.sub(r",\s*allow_callbacks:\s*\[[^\]]*\]", "", re.sub(r",\s*source:\s*\.Blood", "", line))
            lines.append(line)
        new = "".join(lines)
        at = stage / folder / "package.blood"
        if not at.exists() or at.read_text() != new: at.write_text(new)
    members = ", ".join(f'"{m}"' for m in [*(str(all_[n][0]) for n in need), *(f"pkg/{p}" for p in OF_UI)])
    (stage / "workspace.blood").write_text(f'Workspace {{ toolchain: "{version}", members: [{members}] }}\n')
    blood = shutil.which("blood") or home / ".local/blood/blood"
    (repo / out).parent.mkdir(parents=True, exist_ok=True)
    sys.exit(subprocess.run([blood, "build", entry, "-o", repo / out], cwd=stage, env={**os.environ, "BLOOD_CC": str(libraries / "bin/ui-clang")}).returncode)


if __name__ == "__main__":
    if len(sys.argv) != 3: sys.exit(__doc__)
    main(*sys.argv[1:])
