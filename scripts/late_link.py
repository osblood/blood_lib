#!/usr/bin/env python3
"""The C compiler for `build_window.py --late`: the program starts without the window libraries.

The loader of Linux wants every library that a program is linked to before its first line runs. So a program with a window
did not even answer `--version` on a server without them. This stands in for the linker step. It leaves those libraries out, and puts
in the program, for each function it uses of them, a few bytes that open the library at the first call. Where one is missing then, the
program says which, and ends.

Anything that is not that link step goes to the real compiler as it is. UI_CLANG and UI_LIBS say where that and the libraries are.
"""
import os, struct, subprocess, sys
from pathlib import Path

LATE = ["wayland-client", "xkbcommon", "xcb", "xcb-randr", "harfbuzz", "fontconfig", "freetype", "dbus-1"]
FUNC, OBJECT = 2, 1


def elf(path):
    """Its symbols as (name, type, is it defined here, size), and its soname. Of a library the ones it gives, of an object all."""
    b = Path(path).read_bytes()
    if b[:5] != b"\x7fELF\x02": return [], ""
    at, size, n = struct.unpack_from("<Q", b, 40)[0], *struct.unpack_from("<HH", b, 58)
    parts = [struct.unpack_from("<IIQQQQIIQQ", b, at + i * size) for i in range(n)]
    shared = struct.unpack_from("<H", b, 16)[0] == 3
    text = lambda table, o: b[table[4] + o:b.index(b"\0", table[4] + o)].decode()
    out, soname = [], ""
    for p in parts:
        if p[1] == (11 if shared else 2):
            for o in range(p[4], p[4] + p[5], 24):
                name, info, other, where, _, big = struct.unpack_from("<IBBHQQ", b, o)
                if name and info >> 4: out.append((text(parts[p[6]], name), info & 15, where != 0, big))
        if p[1] == 6:
            for o in range(p[4], p[4] + p[5], 16):
                tag, value = struct.unpack_from("<qQ", b, o)
                if tag == 14: soname = text(parts[p[6]], value)
    return out, soname


def stand_ins(libraries, wanted):
    """The C source: `libraries` is [(soname, {name: (type, size)})], `wanted` what the objects ask for."""
    used = [(so, name, *of[name]) for so, of in libraries for name in sorted(wanted & of.keys())]
    calls = [(so, name) for so, name, kind, _ in used if kind != OBJECT]
    things = [(so, name, big) for so, name, kind, big in used if kind == OBJECT]
    names = [so for so, _ in libraries]
    c = ["#define _GNU_SOURCE", "#include <dlfcn.h>", "#include <stdio.h>", "#include <string.h>", "#include <unistd.h>"]
    # The tables of a library: room for them here, filled when it is opened. Before that nobody reads them.
    for _, name, big in things: c.append(f'__attribute__((aligned(16))) char late_{len(c)}[{big}] __asm__("{name}");')
    c += [f'extern char late_at_{i}[] __asm__("{name}");' for i, (_, name, _) in enumerate(things)]
    c.append("static const char *const libs[] = {%s};" % ", ".join(f'"{n}"' for n in names))
    c.append("static void *open_[%d];" % len(names))
    c.append("static const struct { int lib; const char *name; } calls[] = {%s};" % ", ".join(f'{{{names.index(s)}, "{n}"}}' for s, n in calls))
    c.append("static const struct { int lib; const char *name; char *to; unsigned long size; } things[] = {%s{-1, 0, 0, 0}};" % "".join(f'{{{names.index(s)}, "{n}", late_at_{i}, {big}}}, ' for i, (s, n, big) in enumerate(things)))
    c.append("extern void *late_slots[] __attribute__((visibility(\"hidden\")));")
    c.append(r'''
static void gone(const char *why) {
    fprintf(stderr, "a window needs a library that is not on this computer: %s\n"
        "on Ubuntu or Debian: apt install libwayland-client0 libxkbcommon0 libxcb1 libxcb-randr0 libharfbuzz0b libfontconfig1 libfreetype6\n", why ? why : "?");
    _exit(1);
}
static void *opened(int lib) {
    void *h = __atomic_load_n(&open_[lib], __ATOMIC_ACQUIRE);
    if (h) return h;
    if (!(h = dlopen(libs[lib], RTLD_NOW | RTLD_GLOBAL))) gone(dlerror());
    for (int i = 0; things[i].name; i++) if (things[i].lib == lib) {
        void *from = dlsym(h, things[i].name);
        if (!from) gone(dlerror());
        memcpy(things[i].to, from, things[i].size);
    }
    __atomic_store_n(&open_[lib], h, __ATOMIC_RELEASE);
    return h;
}
__attribute__((used, visibility("hidden"))) void *late_find(unsigned long i) {
    void *f = dlsym(opened(calls[i].lib), calls[i].name);
    if (!f) gone(dlerror());
    __atomic_store_n(&late_slots[i], f, __ATOMIC_RELEASE);
    return f;
}''')
    regs = "rax rdi rsi rdx rcx r8 r9 r10".split()
    asm = [".text", "late_common:", *(f"pushq %{r}" for r in regs), "subq $128, %rsp", *(f"movups %xmm{i}, {i * 16}(%rsp)" for i in range(8)),
           "movq 192(%rsp), %rdi", "call late_find", "movq %rax, %r11", *(f"movups {i * 16}(%rsp), %xmm{i}" for i in range(8)), "addq $128, %rsp",
           *(f"popq %{r}" for r in reversed(regs)), "addq $8, %rsp", "jmp *%r11"]
    for i, (_, name) in enumerate(calls):
        asm += [f".globl {name}", f".type {name}, @function", f"{name}: jmp *late_slots+{i * 8}(%rip)", f"late_{i}: pushq ${i}", "jmp late_common"]
    asm += [".data", ".balign 8", ".globl late_slots", ".hidden late_slots", "late_slots:", *(f".quad late_{i}" for i in range(len(calls))), ".text"]
    c.append("__asm__(\n%s);" % "\n".join(f'"{line}\\n"' for line in asm))
    return "\n".join(c) + "\n", len(calls)


def main(args):
    cc = os.environ["UI_CLANG"]
    late = [a for a in args if a[:2] == "-l" and a[2:] in LATE]
    if "-c" in args or not late or os.uname().machine != "x86_64": os.execv(cc, [cc, *args])
    given = []
    for a in args: given += Path(a[1:]).read_text().split() if a[0] == "@" else [a]
    objects = [a.strip('"') for a in given if a.strip('"').endswith(".o")]
    wanted, here = set(), set()
    for o in objects:
        for name, _, defined, _ in elf(o)[0]: (here if defined else wanted).add(name)
    libraries = []
    for a in late:
        file = next((f for d in os.environ["UI_LIBS"].split(":") if (f := Path(d) / f"lib{a[2:]}.so").exists()), None)
        if not file: sys.exit(f"late_link: {a[2:]} is not in {os.environ['UI_LIBS']}")
        symbols, soname = elf(file)
        libraries.append((soname, {n: (kind, big) for n, kind, defined, big in symbols if defined}))
    source, n = stand_ins(libraries, wanted - here)
    out = Path(args[args.index("-o") + 1])
    c, o = out.with_name("late.c"), out.with_name("late.o")
    c.write_text(source)
    made = subprocess.run([cc, "-c", "-O1", "-fPIC", "-Wno-unused-command-line-argument", str(c), "-o", str(o)]).returncode
    if made: sys.exit(made)
    sys.exit(subprocess.run([cc, *[a for a in args if a not in late], str(o), "-ldl"]).returncode)


if __name__ == "__main__": main(sys.argv[1:])
