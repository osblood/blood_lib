# RPC, the Store and the Macros

You seldom write against these by hand. The generator `oschema` makes the types and the wiring from a schema, and that code uses `rpcbin` and `store`. The tutorial *From OSchema to Server* in `blood_planner` goes through it step by step.

## The macros

A macro in Blood is a `@derive` on a type or a service. The compiler then writes the code from the declaration.

| Macro | On | What it makes |
|---|---|---|
| `@derive(rpcbin.Wire)` | a type that travels | its packed form, the same bytes as in Rust, and its shape for the method id |
| `@derive(rpcbin.Api)` with `@rpcbin.Api(domain: "notes")` | a service | `T.Rpc.methods`, `T.Rpc.dispatch` and `T.Rpc.follow` for the server, and the layer `T.Remote(peer)` for a client |
| `@rpcbin.Op(auth: "trusted")` | one method | who may call it, and whether it only reads |
| `@derive(store.Obin)` | a type that is kept | its form in a row, the same bytes as in Rust |

**The name and the shape of a method are its id.** Another field, type or service name gives another id, and older callers then hear that there is no such method.

## Call another service

```blood
let peer = command_line.connect("blood_notes")?
defer { command_line.disconnect(peer) ?? () }
for n in (provide { notes.NotesRows.Remote(peer) } { notes.NotesRows.note_list_full()? }) { command_line.say(n.text) }
```

`connect` asks hero_router for a session. Without one, a method that is not public refuses.

## Serve

`rpcbin.serve_until_told(server, bus, watch)` serves until SIGTERM, and then ends in good order. **Call `rpcbin.stop_signals()` before anything that starts a thread**, a window too. Otherwise the signal ends the program at once, and its socket stays behind.

## What a service carries

`rpcbin/meta.blood` packs and reads `services/<name>/` inside a program, in the form of `herolib_rpc::meta`. Give `carried()` from `gen/carried.blood` to `rpcbin.Server { carried }`, and the service answers hero_router's question `META`: its hash, its methods and its files. `oschema meta` in `blood_oschema` writes that file. `ask_meta(path, part)` asks another service.

## The store

`store.get`, `store.all`, `store.having`, `store.set` and `store.delete` work on a stored type; the generated code calls them. A call that writes is one transaction. After `kill -9` nothing that was answered is lost; after a loss of power at most the last second.

It needs these lines in `workspace.blood`:

```blood
grants: [
    Grant { via: ["sql.sqlite", "bsqlite"], caps: [.Clock, .Fs, .Stdio] },
]
```
