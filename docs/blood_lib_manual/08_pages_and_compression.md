# Pages, Fonts and Compression

## webrpc: web pages from a Blood program

A program with `webrpc` answers web requests without opening a port. They come in over binary RPC, from hero_proxy or another caller. The program says which folders it shows, or answers itself:

```blood
webrpc.files([webrpc.Mount { at: "/", folder: "/srv/site", listing: true }], ask)
```

The library does paths, listings, etags, forms with files, large bodies in parts of 1 MiB, live events and a login with name and password. **Paths that leave the folder, and hidden files, are never served.** `webrpc.through_a_door(ask)` tells a visitor of a proxy from the Hero itself.

There are no byte ranges and no WebSockets. An upload through the proxy was not tried yet.

The contract is in `lib/webrpc/oschemas/http`. A service that uses it joins these methods to its own, and shows the same schema in its `services/<name>/oschemas/http`. `blood_publisher` is the example.

## fonts: the same text on every machine

Carlito, Liberation Sans, Serif and Mono, and Caladea: 20 files with the letter widths of Calibri, Arial, Times New Roman, Courier New and Cambria. So lines and pages break where Word breaks them, and there is nothing to install. They make a program 2.6 MB bigger.

```blood
provide { fonts.Inside } { let folder = fonts.unpack()? }
```

Blood cannot put a file in a program, and `ui` only takes fonts from files. So the pack goes in through a little C, and `unpack` writes the fonts to `~/hero/var/blood_fonts` at the first start.

**Chinese, Japanese and Korean are not in it:** the system must have such a font. On Linux: `sudo apt-get install fonts-noto-cjk`. Without one you see boxes. They would add 12 MB.

Another font: change `lib/fonts/fonts.list`, and run `scripts/pack_fonts.py`.

## zstd

Blood has its own zstd, which reads every frame but has no levels. This library is the C one, for **output that is the same to the byte as in Rust**. Use it only when that matters, as in the Foundry.

```blood
provide { zstd.Zstd } { zstd.compress(data, 3) }
```

**Many blocks after each other?** Call `zstd.keep()` before them and `zstd.let_go()` after. The working memory is then used again, which takes less processor time; the output is the same. Up to four contexts are kept: about 27 MB each after blocks of up to 256 KiB, about 90 MB each after larger ones. `let_go()` gives them back.

Only `main` or a test can provide it. The symbols are called `foundry_zstd_*`, which keeps them apart from another libzstd in the same program.
