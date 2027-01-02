# files

One library for every Hero app to open, save, list, and follow files by address — without ever asking whether a file is on this computer, in Foundry, on the Forge, or on another Hero.

```blood
let doc = files.open("berlin/hfoundry/notes/plan.md")?
let saved = files.save(mut doc, std.bytes.of_str("updated"))?
```

- **Optimistic concurrency**: `save` sends the `etag` that was opened; if somebody else changed the file, it fails with `.Conflict` and overwrites nothing.
- **Work kept when offline**: if `hfinder` is unreachable during `save`, the unsaved bytes are kept in `doc.pending_bytes` and `files.flush(mut doc)` writes them when the line is back.
- **Works without a Hero**: for local paths (`~/...` or `/...`), if no `hfinder` / `hero_router` is running, `open` and `save` fall back to direct atomic disk I/O.
