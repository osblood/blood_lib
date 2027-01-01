# docbook

A book as pages that a program can show: headings, text, tables, code, pictures. It knows nothing of windows.

| You have | Call |
|---|---|
| any path: a folder, a `.md` file or an ebook | `docbook.open(path, wishes)` |
| nothing yet: which books are there? | `docbook.sources(code, made)`, with the folder of the repos and the folders with ebooks. Books of Blood repos (`blood*`) are first, ebooks last |

`wishes` is `docgen.Wishes`, as for a build. From source all macros are done by `docgen`; what they ask of running services goes through `docgen.Elsewhere`, which `docgen_live.Services(name)` provides.

Then: `book.pages` with their `parts`, `book.find(words, most)` to search, `book.place(...)` for a link, and `book.pixels(...)` for a picture or drawing at the size and in the colours that you need.

An ebook is read from its HTML, so it must be made by `hdocs`. An HTML slide becomes its caption and its words.
