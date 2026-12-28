# Pages and Compression

## webrpc: web pages from a Blood program

A program with `webrpc` answers web requests without opening a port. They come in over binary RPC, from hero_proxy or another caller. The program says which folders it shows, or answers itself:

```blood
webrpc.files([webrpc.Mount { at: "/", folder: "/srv/site", listing: true }], ask)
```

The library does paths, listings, etags, forms with files, large bodies in parts of 1 MiB, live events and a login with name and password. **Paths that leave the folder, and hidden files, are never served.** `webrpc.through_a_door(ask)` tells a visitor of a proxy from the Hero itself.

There are no byte ranges and no WebSockets. An upload through the proxy was not tried yet.

The contract is in `lib/webrpc/oschemas/http`. A service that uses it joins these methods to its own, and shows the same schema in its `services/<name>/oschemas/http`. `blood_publisher` is the example.

## zstd

Blood has its own zstd, which reads every frame but has no levels. This library is the C one, for **output that is the same to the byte as in Rust**. Use it only when that matters, as in the Foundry.

```blood
provide { zstd.Zstd } { zstd.compress(data, 3) }
```

Only `main` or a test can provide it. The symbols are called `foundry_zstd_*`, which keeps them apart from another libzstd in the same program.
