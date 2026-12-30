# docgen

Makes books from folders of Markdown: HTML, ebook, EPUB, Markdown, Word and PDF, with all macros and drawings. It is the engine of `hdocs2`, and Hero Navigator uses it too.

```blood
let wishes = docgen.Wishes {}
let book = provide { docgen.Elsewhere.Nobody } { docgen.open_book("/path/to/my_book", wishes)? }
let made = docgen.pdf_book(book)          // made.all: names and bytes; made.lost: what was not found
```

- **It asks nothing of a service by itself.** What macros need from others goes through the layer `Elsewhere`. `Elsewhere.Nobody` has nothing to offer; `docgen_live.Services(name)` asks hero_reflex, hero_forge_api and hero_system_sal.
- **It never changes a source**, except `fix_names`, which is there for that.
- **A new macro** goes in `macros.blood`, with a test in `macros_tests.blood`.

How to write books, all macros and all settings: the manual in `blood_doc_generator/docs/blood_doc_generator_manual`.
