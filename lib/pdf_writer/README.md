# pdf_writer

Makes a PDF in memory. Places are in points from the top left of a page.

```blood
let d = pdf_writer.Pdf.new()
let font = d.font(pdf_writer.Font.open(ttf_bytes) ?? ...)
d.page(595.0, 842.0)
d.text("Hello", font, 12.0, 72.0, 90.0, pdf_writer.Ink {}, [])
let bytes = d.to_bytes()
```

Only the letters that are used go in the file. `Font` also gives how wide a letter is, and its outline.

`font.web(chars)` gives a WOFF2 file with only these characters, for `@font-face` in a page or an SVG; `Font.from_web` reads it back.

It began as `pdf.blood` and `sfnt.blood` of `blood_office/engine`, which still has its own copy.
Links, the outline, title and author were added here.
