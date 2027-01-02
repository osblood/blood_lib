#!/usr/bin/env python3
"""Builds a program with a window, on Linux and macOS.

    build_window.py PACKAGE.main target/NAME        in the folder of the repo
    build_window.py --late PACKAGE.main target/NAME     it also starts where the window libraries are not, until it opens a window

On macOS this is `blood build`. On Linux it builds a copy in target/window-VERSION: the package and the
packages it needs from this repo, with `ui` and the libraries that install_ui.sh put in ~/.local/blood-ui.
BLOOD_UI_HOME says that these are somewhere else.
"""
import os, platform, re, shutil, subprocess, sys
from pathlib import Path

from mirror import mirror

OF_UI = "abi color gpu motion svg zip xml verify image ui ui/authority ui/desktop ui/doc ui/handoff ui/render_plan ui/tokens".split()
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


def from_blood(libraries, stage, manifests):
    """The other packages of Blood that these manifests take, and what those need. The copy has no package.lock, and
    Blood refuses a package from outside without one: so they become members, like those of `ui`."""
    out, todo = [], [d for m in manifests for d in re.findall(r'Dep\s*\{\s*name:\s*"([^"]+)"[^\n]*source:\s*\.Blood', m)]
    while todo:
        name = todo.pop()
        folder = name.replace(".", "/")
        if name in NAMES or folder in out: continue
        from_ = libraries / "blood/pkg" / folder
        if not from_.is_dir(): sys.exit(f"{from_} is not there: run `make setup`")
        out.append(folder)
        if not (stage / "pkg" / folder / "package.blood").exists():
            top = folder.split("/")[0]
            mirror(str(libraries / "blood/pkg" / top), str(stage / "pkg" / top))
        todo += re.findall(r'Dep\s*\{\s*name:\s*"([^"]+)"', (from_ / "package.blood").read_text())
    return sorted(out)


def from_git(repo, stage, all_):
    """The packages that a manifest takes with `source: .Git`, and what those need: name -> (folder, manifest), added to
    `all_`. The copy in the stage cannot have a package.lock, because its `ui` is a member and not a dependency. So they
    become members too, of the tag that the manifest names and the commit that the package.lock of the repo has."""
    lock = (repo / "package.lock").read_text() if (repo / "package.lock").exists() else ""
    todo = [m for _, m in all_.values()]
    while todo:
        for name, url, tag, path in re.findall(r'Dep\s*\{\s*name:\s*"([^"]+)",\s*source:\s*\.Git\s*\{\s*url:\s*"([^"]+)",\s*tag:\s*"([^"]+)",\s*path:\s*"([^"]+)"', todo.pop()):
            if name in all_: continue
            commit = re.search(r'name: "%s"\n(?:(?!LockedDep).*\n)*?\s*commit: "([0-9a-f]{40})"' % re.escape(name), lock)
            if not commit: sys.exit(f"package.lock has no commit for {name}: run `blood pkg lock`")
            clone = Path("git") / f"{Path(url).stem}-{commit[1][:12]}"
            if not (stage / clone / ".git").exists():
                subprocess.run(["git", "-c", "advice.detachedHead=false", "clone", "-q", "--depth", "1", "-b", tag, url, stage / clone], check=True)
            has = subprocess.run(["git", "-C", stage / clone, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
            if has != commit[1]: sys.exit(f"{url} {tag} is {has}, and package.lock says {commit[1]}")
            # A sister package is named without a source: it lies in the same repo.
            for f in sorted((stage / clone).glob("*/*/package.blood")):
                manifest = f.with_name("package.blood.orig").read_text() if f.with_name("package.blood.orig").exists() else f.read_text()
                called = re.search(r'name:\s*"([^"]+)"', manifest)[1]
                if called not in all_: all_[called] = (f.parent.relative_to(stage), manifest)
            if name not in all_: sys.exit(f"{url} has no package {name}")


def compiler(libraries, late):
    """`late`: see late_link.py."""
    clang = str(libraries / "bin/ui-clang")
    lib_path = ":".join([str(libraries / "wgpu/inside"), str(libraries / "wgpu/lib"), str(libraries / "root/usr/lib/x86_64-linux-gnu")])
    prev = os.environ.get("LIBRARY_PATH", "")
    full_lib = f"{lib_path}:{prev}" if prev else lib_path
    # Where lld is installed, Blood calls it itself and not the compiler. Then the paths in ui-clang are not in the program,
    # and it does not find its libraries when it starts.
    direct = {"BLOOD_DIRECT_LD": "0"}
    if not late: return {**direct, "BLOOD_CC": clang, "LIBRARY_PATH": full_lib}
    return {**direct, "BLOOD_CC": str(Path(__file__).resolve().parent / "late_link.py"), "UI_CLANG": clang, "LIBRARY_PATH": full_lib,
            "UI_LIBS": ":".join([str(libraries / "root/usr/lib/x86_64-linux-gnu"), "/usr/lib/x86_64-linux-gnu"])}


def main(entry, out, late=False):
    repo, home = Path.cwd(), Path.home()
    blood = shutil.which("blood") or home / ".local/blood/blood"
    (repo / out).parent.mkdir(parents=True, exist_ok=True)
    if platform.system() == "Darwin": sys.exit(subprocess.run([blood, "build", entry, "-o", repo / out]).returncode)
    all_, version = packages(repo)
    # Each Blood has its own: the same rule as ui_home in versions.sh.
    plain = home / ".local/blood-ui"
    here = (plain / "VERSION").exists() and f" blood-{version} " in (plain / "VERSION").read_text()
    libraries = Path(os.environ.get("BLOOD_UI_HOME") or (plain if here or not plain.exists() else f"{plain}-{version}"))
    if not (libraries / "VERSION").exists(): sys.exit(f"{libraries} is not there: run `make setup`")
    stage = repo / f"target/window-{version}"
    if not (stage / "ready").exists():
        stage.mkdir(parents=True, exist_ok=True)
        if version not in (libraries / "VERSION").read_text(): sys.exit(f"{libraries} is not for Blood {version}: run `make setup`")
        for p in OF_UI:
            if "/" not in p: mirror(str(libraries / "blood/pkg" / p), str(stage / "pkg" / p))
        (stage / "ready").touch()
    # One that an older build did not know yet.
    for p in OF_UI:
        if not (stage / "pkg" / p).exists(): mirror(str(libraries / "blood/pkg" / p), str(stage / "pkg" / p))
    from_git(repo, stage, all_)
    need, todo = [], [max((n for n in all_ if entry.startswith(n + ".")), key=len, default=None)]
    if todo == [None]: sys.exit(f"no package in workspace.blood has {entry}")
    while todo:
        name = todo.pop()
        if name in need: continue
        need.append(name)
        todo += [d for d in re.findall(r'Dep\s*\{\s*name:\s*"([^"]+)"', all_[name][1]) if d in all_]
    others = from_blood(libraries, stage, [all_[n][1] for n in need])
    for name in need:
        folder, manifest = all_[name]
        ours = folder.parts[0] != "git"
        if ours: mirror(str(repo / folder), str(stage / folder), keep=("package.blood",))
        # All packages of Blood come from the copy.
        lines, skip_depth = [], 0
        for line in manifest.splitlines(True):
            if skip_depth > 0:
                skip_depth += line.count("[") - line.count("]")
                continue
            if line.strip().startswith("test_deps:"):
                skip_depth = line.count("[") - line.count("]")
                continue
            dep = re.search(r'Dep\s*\{\s*name:\s*"([^"]+)"', line)
            if dep and (dep[1] in NAMES or dep[1].replace(".", "/") in others): line = re.sub(r",\s*allow_callbacks:\s*\[[^\]]*\]", "", re.sub(r",\s*source:\s*\.Blood", "", line))
            # Packages from Git are members here, and their tests are not run.
            line = re.sub(r",\s*source:\s*\.Git\s*\{[^}]*\}", "", line)
            lines.append(line)
        new = "".join(lines)
        at = stage / folder / "package.blood"
        if not ours and not at.with_name("package.blood.orig").exists(): at.with_name("package.blood.orig").write_text(manifest)
        if not at.exists() or at.read_text() != new: at.write_text(new)
    members = ", ".join(f'"{m}"' for m in [*(str(all_[n][0]) for n in need), *(f"pkg/{p}" for p in [*OF_UI, *others])])
    ws_text = (repo / "workspace.blood").read_text()
    grants = ""
    gm = re.search(r"grants:\s*\[", ws_text)
    if gm:
        depth, i = 0, gm.end() - 1
        while i < len(ws_text):
            if ws_text[i] == "[": depth += 1
            elif ws_text[i] == "]":
                depth -= 1
                if depth == 0:
                    grants = ", " + ws_text[gm.start():i + 1]
                    break
            i += 1
    (stage / "workspace.blood").write_text(f'Workspace {{ toolchain: "{version}", members: [{members}]{grants} }}\n')
    sys.exit(subprocess.run([blood, "build", entry, "-o", repo / out], cwd=stage, env={**os.environ, **compiler(libraries, late)}).returncode)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a != "--late"]
    if len(args) != 2: sys.exit(__doc__)
    main(*args, late="--late" in sys.argv)
