#!/usr/bin/env python3
"""Packs the fonts, style sheets and scripts of ../hero_doc_generator_archive_2 into lib/docgen_assets/pack.bin, each file by itself
with zstd, and writes their names and places in lib/docgen_assets/files.blood. The pack is in git, so a build does not
need this: `make docgen-assets` is only for when those files change. Their licences are in lib/docgen_assets/licences."""
import hashlib, os, subprocess

HERE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib/docgen_assets")
FROM = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))), "hero_doc_generator_archive_2/crates/hero_doc_generator_lib")
found = []
for folder, to in (("assets", "web"), ("assets/ebook", "web"), ("fonts", "book_fonts"), ("svgfonts", "svg_fonts")):
    for at, dirs, names in os.walk(f"{FROM}/{folder}"):
        if folder == "assets": dirs.clear()
        for name in names:
            path = os.path.join(at, name)
            shown = os.path.join(to, os.path.relpath(path, f"{FROM}/{folder}"))
            if name.endswith((".txt", "LICENSE")):
                keep = f"{HERE}/licences/{shown.replace('/', '_').removesuffix('.txt')}.txt"
                os.makedirs(os.path.dirname(keep), exist_ok=True)
                open(keep, "wb").write(open(path, "rb").read())
            elif not name.endswith((".md", ".sublime-syntax")): found.append((shown, path))
RPC = os.path.join(os.path.dirname(FROM), "hero_doc_generator_server/src/rpc")
found += [("svg/brief_format.md", f"{RPC}/svg_prompts/brief_format.md"), ("slides/deck.html", f"{RPC}/slides_assets/deck.html")]
found += [(f"svg/themes/{n}", f"{RPC}/svg_prompts/themes/{n}") for n in os.listdir(f"{RPC}/svg_prompts/themes")]
pack, rows = b"", []
for shown, path in sorted(found):
    data = open(path, "rb").read()
    small = subprocess.run(["zstd", "-q", "-19", "-c"], input=data, capture_output=True, check=True).stdout
    rows.append((shown, len(pack), len(small), len(data)))
    pack += small
open(f"{HERE}/pack.bin", "wb").write(pack)
lines = "".join(f'    File {{ path: "{p}", at: {a}, packed: {s}, size: {n} }},\n' for p, a, s, n in rows)
open(f"{HERE}/files.blood", "w").write(f"""/// Written by scripts/pack_assets.py.
namespace assets

pub const VERSION: str = "{hashlib.sha256(pack).hexdigest()[:12]}"

/// The files, by name, with their place in the pack.
pub const FILES: [File; {len(rows)}] = [
{lines}]
""")
print(f"{len(rows)} files, {sum(r[3] for r in rows)} bytes, packed {len(pack)}")
