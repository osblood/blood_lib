# drive

Folders of this disk as a drive that other programs read and change: what the domain `vfs` needs, without the domain.

```blood
let at = drive.Spot { root: "/home/me/code/x", path: "docs/a.txt" }
let (items, next) = drive.list(drive.Spot { root: at.root.clone(), path: "docs" }, "")?   // 1000 at a time
let i = drive.item(at)?                                                                   // with its version, `etag`
let bytes = drive.read(at, i.etag, 0, 1_000_000)?                                         // .Changed when it is another version now
let moved = drive.carry(.Move, at, to, false, drive.Check {}, id)?
```

- **A file is written beside its place and put there in one step** (`begin`, `write_part`, `finish`), so nobody sees half a file.
- **Nothing leads out.** `..` is refused, and links are neither followed nor shown.
- **`.git` can be read, not changed**: git starts programs from it.
- `Desk` keeps the uploads and the locks. It has no clock and no disk of its own: you say what time it is.

It does the same as `DirVfs` of the crate `herolib_vfs` (hero_lib_osis), with the `.git` rule added.
