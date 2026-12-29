#!/usr/bin/env python3
"""Writes only the calls that a program makes to a service, and the types they need, from what `oschema` makes of its schemas.
  calls.py OUT NAMESPACE SCHEMAS SERVICE DOMAIN:CALL,CALL ...
OUT is the file. SCHEMAS is a folder below ~/hero/code, such as hero_reflex/services/hero_reflex/oschemas. A call or a type
that is gone stops it."""
import re, shutil, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
CODE = HERE.parent
OSCHEMA = CODE / "blood_oschema/target/bin/oschema"


def main():
    if len(sys.argv) < 6: sys.exit(__doc__)
    out_file, package, schemas, service = sys.argv[1:5]
    domains = {d: c.split(",") for d, c in (a.split(":") for a in sys.argv[5:])}
    made = HERE / "target/clients" / package
    shutil.rmtree(made, ignore_errors=True)
    made.mkdir(parents=True)
    subprocess.run([OSCHEMA, "gen", CODE / schemas, service, made, package], check=True, stdout=subprocess.DEVNULL)
    text = {f.name[:-len("_api.blood")]: f.read_text() for f in (made / "gen").glob("*_api.blood")}
    known = {(d, m[3]): m[0] for d, t in text.items()
             for m in re.finditer(r"((?:^///.*\n|^@.*\n)*)^pub (struct|enum) (\w+) \{\n(?:.*\n)*?^\}\n", t, re.M)}
    types, traits, ids = {}, [], []
    for domain, calls in domains.items():
        body = text[domain][text[domain].index("pub service "):]
        lines, asked = [], []
        for call in calls:
            m = re.search(rf"(    @rpcbin\.Op\(.*\n)?    fn {call}\(.*\n", body)
            if not m: sys.exit(f"clients: {service}.{domain} has no {call} any more")
            lines.append(m[0])
            asked.append((domain, m[0].split(f"fn {call}")[1]))
            ids.append((domain, call, re.search(rf"^// ([0-9a-f]+) {call}$", text[domain], re.M)[1]))
        while asked:
            d, said = asked.pop()
            for other, name in re.findall(rf"(?:{package}\.(\w+)\.)?\b([A-Z]\w+)", re.sub(r"^\s*///.*$", "", said, flags=re.M)):
                key = (other or d, name)
                if key in known and key not in types:
                    types[key] = known[key]
                    asked.append((key[0], known[key]))
        traits.append(f'@derive(rpcbin.Api)\n@rpcbin.Api(domain: "{domain}")\npub shareable service {domain.capitalize()}Calls {{\n{"".join(lines)}}}\n')
    names = [n for _, n in types]
    twice = {n for n in names if names.count(n) > 1}
    if twice: sys.exit(f"clients: two domains of {service} have a type {twice}")
    out = [f"/// The calls to {service} that we make. Written by `blood_lib/scripts/calls.py`. Do not edit: it is written again.", f"namespace {package}", ""]
    for key in sorted(types):
        t = re.sub(rf"\b{package}\.\w+\.(?=[A-Z])", "", types[key])
        # They are only sent, never stored.
        t = re.sub(r"store\.Obin, |, store\.Obin\b", "", re.sub(r"@store\.Obin\([^)]*\) ?", "", t))
        out.append(t)
    out += [re.sub(rf"\b{package}\.\w+\.(?=[A-Z])", "", t) for t in traits]
    out.append(f"/// What each call is known by at a service named `{service}`: a test holds ours against it.")
    out.append(f"pub const IDS: [(str, str, str); {len(ids)}] = [" + ", ".join(f'("{a}", "{b}", "{c}")' for a, b, c in ids) + "]")
    Path(out_file).write_text("\n".join(out) + "\n")
    print(f"{out_file}: {len(ids)} calls, {len(types)} types")


main()
