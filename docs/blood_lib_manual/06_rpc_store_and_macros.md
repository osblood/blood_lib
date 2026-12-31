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

`rpcbin.serve_until_told(server, bus, watch)` serves until SIGTERM, and then ends in good order. **Call `rpcbin.stop_signals()` before anything that starts a thread**, a window too. Otherwise the signal ends the app at once, and its socket stays behind. It needs `std.os.Libc`: provide it in `main`, in a package with `ffi`.

## What a service carries

`rpcbin/meta.blood` packs and reads `services/<name>/` inside an app, in the form of `herolib_rpc::meta`. Give `carried()` from `gen/carried.blood` to `rpcbin.Server { carried }`, and the service answers hero_router's question `META`: its hash, its methods and its files. `oschema meta` in `blood_oschema` writes that file. `ask_meta(path, part)` asks another service.

## The store

`store.get`, `store.all`, `store.having`, `store.set` and `store.delete` work on a stored type; the generated code calls them. A call that writes is one transaction. After `kill -9` nothing that was answered is lost; after a loss of power at most the last second.

It needs these lines in `workspace.blood`:

```blood
grants: [
    Grant { via: ["sql.sqlite", "bsqlite"], caps: [.Clock, .Fs, .Stdio] },
]
```

## Rows in Foundry, and vaults

`foundry_rows` keeps the rows of a service in a Foundry repository, laid out as the Rust library does: one file of readable text for each row. SQLite stays the copy that the service works in, so a call never waits for Foundry.

| What happens | How soon |
|---|---|
| a row is written here | its file is in Foundry about a second later |
| Foundry is away | the row waits in the same SQLite file, and goes later |
| somebody changes, adds or removes a file in the repository | the row follows within about six seconds |
| a row was changed at both ends | what this Hero wrote stays; the other text is in the history of the repository |
| the SQLite file is lost | the first start fills it from Foundry, with the same rows and the same numbers |
| the repository is lost, or new and empty | it is made, and all rows go there again. Nothing is removed here |

**Where.** The rows of the Hero itself, vault 0, are in the repository `default`, in `_osis/<category>/system`. The communicator has `hero_communicator`. For another vault the router says it: `vault_osis`. A write in such a vault asks the router each time, so it never goes to a place the vault has left; a read can be two seconds behind. The router itself keeps its vaults in its own SQLite, because it runs before Foundry does.

**Not in Foundry:** keys outside `osis:<service>:`, such as the secret of the communicator. Those are only in SQLite, so keep a backup of that file.

In `server/main.blood` of a service:

1. After `open_all()`: `foundry_rows.prepare()?`.
2. In `App.run`, before the transaction: `foundry_rows.enter(who.vid, method.reads)?`, and then the call inside `provide { store.Place.Is(CONTRACT, who.vid) }`.
3. Beside the server: `fork { foundry_rows.keep() }`, with a layer for `foundry_rows.Told` that tells open screens to read again.
4. The layers: `Forms.All` (made by `oschema`), `foundry_rows.Main.At(repo, path)`, `Turn.On`, `Shelf.Live`, `Vaults.Live`. An empty `repo` turns all of it off: what a server in a test does.

Two Heroes that write in one repository could give the same number to two rows. So a vault whose place is in a repository of another Hero is refused, with -32004.
