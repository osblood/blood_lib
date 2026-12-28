#!/usr/bin/env python3
"""Packs the fonts of lib/fonts/fonts.list into fonts.zst, and writes their names and sizes in files.blood.
Only after a change of the list: the pack is in git. Needs the program `zstd`."""
import hashlib, io, os, subprocess, tarfile, urllib.request

LIB = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "lib/fonts")
got, whole, rows = {}, b"", []
for line in open(f"{LIB}/fonts.list"):
    if line.startswith("#") or not line.strip(): continue
    want, path, url, *member = line.split()
    if url not in got: got[url] = urllib.request.urlopen(url).read()
    data = got[url]
    if hashlib.sha256(data).hexdigest() != want: raise SystemExit(f"{url} is not the file we know: its checksum differs")
    if member: data = tarfile.open(fileobj=io.BytesIO(data)).extractfile(member[0]).read()
    whole += data
    rows.append(f'    File {{ path: "{path}", size: {len(data)} }},\n')
# A window of 8 MB: more than that a reader may refuse.
small = subprocess.run(["zstd", "-q", "--ultra", "-22", "--zstd=wlog=23", "-c"], input=whole, capture_output=True, check=True).stdout
open(f"{LIB}/fonts.zst", "wb").write(small)
open(f"{LIB}/files.blood", "w").write(f"""/// Written by scripts/pack_fonts.py.
namespace fonts

/// Another one for other fonts, so an older folder is never used.
pub const VERSION: str = "{hashlib.sha256(whole).hexdigest()[:12]}"

/// All files together.
priv const WHOLE: u64 = {len(whole)}

/// The files, in the order in which they lie in the pack.
pub const FILES: [File; {len(rows)}] = [
{"".join(rows)}]
""")
print(f"{len(rows)} fonts, {len(whole)} bytes, packed {len(small)}")
