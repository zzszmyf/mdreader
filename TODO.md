# TODO / Roadmap

Guiding constraint: **native macOS only, no WKWebView for normal documents, and a
small memory footprint.** A feature that requires a browser engine or a JavaScript
runtime should be opt-in and off by default.

## Done in the MVP

- [x] Recursive `.md` / `.markdown` folder tree with empty-folder pruning
- [x] Skip hidden directories, dependency/build directories, and symlinks
- [x] Native SwiftUI reading pane
- [x] GFM tables, code blocks, inline/block LaTeX
- [x] Local PNG/JPEG/GIF/SVG images, including reference-style images
- [x] Raw HTML shown as a safe code block instead of executed by WebKit
- [x] Remote images blocked by default (links / offline placeholders)
- [x] Chunked, lazy rendering for large documents
- [x] Recent folder/file persistence and command-line folder opening
- [x] `mdreader [path]` terminal launcher and `make install-cli`
- [x] Core unit tests for scanning, chunking, preprocessing, and images
- [x] App icon and ad-hoc-signed app bundle

## P0 — Reading workflow

- [ ] **Full-text search**
  - Search titles and paths first, then indexed content.
  - Keep the index outside the UI process if it grows beyond a few MB.
  - Show match context and keyboard navigation.
- [ ] **Document outline**
  - Collect headings from the parsed document.
  - Click to scroll to a heading; highlight the current section.
- [ ] **Quick open** (`⌘P`) for jumping to a file by name.
- [ ] **Local link handling**
  - Open relative `.md` links inside the reader.
  - Back/forward history for link navigation.
  - Open external links in the system browser.
- [ ] **Reload on file change**
  - Watch the current file and the selected folder.
  - Preserve scroll position when reloading.

## P1 — Reading quality

- [ ] **Optional syntax highlighting**
  - Off by default to keep JavaScriptCore out of the process.
  - Only highlight visible code blocks; cap block size.
  - Consider a small native lexer instead of Highlightr.
- [ ] **Image viewer**
  - Click to zoom/pan; copy and "Open in Preview".
  - Keep downsampling and the bounded image cache.
- [ ] **Table improvements**
  - Custom lightweight table style (the GitHub style in MarkdownView is
    disproportionately expensive).
  - Horizontal scrolling for wide tables; sticky header option.
- [ ] **Raw HTML policy**
  - Keep the safe code-block fallback as the default.
  - Optional sanitized HTML rendering without scripts, if it can avoid WebKit.
- [ ] **Typography settings**
  - Font family/size, line height, content width, reading theme.
  - Persist per app, not per document.

## P2 — App polish

- [ ] Tabs for multiple open documents.
- [ ] Single-instance handoff via an `mdreader://` URL scheme so repeated CLI calls
  reuse the running app instead of opening a new instance.
- [ ] Persist expanded folders and per-document scroll position.
- [ ] Multi-window support and "Open in New Window".
- [ ] Recent folders menu and folder bookmarks.
- [ ] Keyboard shortcuts help sheet.
- [ ] English/Chinese UI strings.
- [ ] Accessibility pass (VoiceOver labels, focus order, high contrast).
- [ ] App Sandbox + security-scoped bookmarks for folder access.
- [ ] Universal binary, Developer ID signing, notarization.
- [ ] Homebrew cask / GitHub Releases workflow.

## Engineering / quality

- [ ] Performance harness with a fixed Markdown corpus
  - Idle footprint, peak footprint, time to first visible content, scroll hitch rate.
  - Track the 2 MB synthetic document and a table-heavy real document.
- [ ] Snapshot or UI tests for the reading pane.
- [ ] Fuzz/preprocessing tests for malformed Markdown.
- [ ] CI: `swift test` and `swift build -c release` on macOS.
- [ ] Dependency update policy: pin commits, test memory before upgrading
  MarkdownView.
- [ ] Evaluate a custom AppKit/TextKit 2 renderer only if SwiftUI memory becomes
  the limiting factor.

## Non-goals

- Electron or bundled Chromium.
- Cloud sync, accounts, telemetry.
- WYSIWYG editing in the reader.
- Rendering arbitrary scripts or remote HTML.
