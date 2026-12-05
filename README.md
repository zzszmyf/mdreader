# MDReader

A deliberately small macOS Markdown reader.

- Opens a folder and shows every `.md` / `.markdown` file in a recursive sidebar tree.
- Native SwiftUI rendering through [LiYanan's MarkdownView](https://github.com/LiYanan2004/MarkdownView):
  GFM tables, code blocks, inline/block LaTeX via SwiftMath.
- Code blocks use a small plain monospaced style (no JavaScript highlighter), keeping
  the app's memory footprint down.
- Local images, inline or reference-style, including SVG, are loaded with `NSImage`;
  no WKWebView is created for normal documents.
- Long documents are split into chunks and rendered in a `LazyVStack`, so opening a
  multi-megabyte file does not freeze the main thread.
- Raw HTML blocks are shown as `html` code blocks instead of being executed by WebKit.
- Remote images are converted to links. The reader stays offline by default.

## Requirements

- macOS 14+
- Xcode 26+ / Swift 6.2 toolchain (MarkdownView's package manifest requires 6.2)

## Build and run

```sh
make app
open MDReader.app
```

Or build and launch in one step:

```sh
make run
```

To open a folder directly from the terminal:

```sh
./bin/mdreader                 # current directory
./bin/mdreader ~/notes         # a folder
./bin/mdreader notes/today.md  # a file's folder, with the file selected
```

Install the command into `~/.local/bin` so it works from anywhere:

```sh
make install-cli
# make sure ~/.local/bin is on PATH
mdreader
```

`make install-cli` pins the installed wrapper to this checkout's
`MDReader.app`; rerun it if you move the project. Uninstall with
`make uninstall-cli`.

The last opened folder and file are remembered in `UserDefaults`.

## Tests

```sh
make test
```

The core target has tests for folder scanning, Markdown chunking, image path
rewriting, and HTML-block sanitization.

## Roadmap

See [TODO.md](TODO.md) for the prioritized backlog and known follow-up work.

## Layout

```
Sources/MDReaderCore/   Foundation-only scanning/chunking/preprocessing
Sources/MDReader/       SwiftUI app, model, and native image renderer
bin/mdreader            terminal launcher
Tests/                  Core unit tests
Support/Info.plist      App bundle metadata
```

## Memory

Measured on macOS 26 / Apple Silicon with `footprint` (the number Activity Monitor
roughly reports as "Memory"):

- A normal document with tables, code, math, a PNG, an SVG, and nested folders:
  about **50–75 MB** steady, **~95 MB** peak during the first render.
- A 2 MB document with ~2,400 headings: window appears in about 3 seconds, about
  **60 MB** steady, **~105 MB** peak. The previous naive whole-document renderer
  failed to show a window for more than 10 seconds on the same file.
- A table-heavy 29 KB document: about **75 MB** steady, **~77 MB** peak.
- No `com.apple.WebKit.WebContent` child process is created for these documents,
  including the SVG and raw-HTML cases.

A bare SwiftUI window on the same machine is around 26 MB footprint, so the reader
itself adds roughly 25–40 MB depending on images and document size.

## Behavior and limits

- Symlinks are skipped to avoid cycles and reads outside the chosen library root.
- Hidden entries, `.git`, `node_modules`, `.build`, `Pods`, virtualenvs, and similar
  directories are pruned.
- Only `.md` and `.markdown` files are listed.
- Raw HTML blocks that start at a line boundary are shown as code. Inline HTML is
  left to the SwiftUI renderer.
- Code blocks are plain monospaced text; there is no syntax highlighting yet. This is
  deliberate for the first version, since Highlightr brings a JavaScriptCore context.
- No editing, search, tabs, or PDF export in this MVP.

## Dependencies

- `MarkdownView`, pinned to commit `bc8f5fbcb068426b7029da51522ff0124b66ac89`, MIT.
