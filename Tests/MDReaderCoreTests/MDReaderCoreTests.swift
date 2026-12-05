import XCTest
@testable import MDReaderCore

final class MarkdownPreprocessorTests: XCTestCase {
    private let documentURL = URL(fileURLWithPath: "/tmp/mdreader-tests/docs/note.md")

    func testRelativeImageBecomesAbsoluteFileURL() {
        let output = MarkdownPreprocessor.prepare(
            "![cover](assets/cover.png)",
            documentURL: documentURL
        )
        XCTAssertTrue(
            output.contains("![cover](file:///tmp/mdreader-tests/docs/assets/cover.png)"),
            output
        )
    }

    func testRelativeSVGBecomesAbsoluteFileURL() {
        let output = MarkdownPreprocessor.prepare(
            "![diagram](./assets/flow.svg)",
            documentURL: documentURL
        )
        XCTAssertTrue(
            output.contains("![diagram](file:///tmp/mdreader-tests/docs/assets/flow.svg)"),
            output
        )
    }

    func testReferenceStyleLocalImageDefinitionIsRewritten() {
        let source = """
        ![diagram][flow]

        [flow]: assets/flow.svg "A diagram"
        """
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertTrue(
            output.contains("[flow]: file:///tmp/mdreader-tests/docs/assets/flow.svg \"A diagram\""),
            output
        )
    }

    func testReferenceStyleRemoteImageDefinitionIsLeftAlone() {
        let source = "[logo]: https://example.com/logo.png"
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertEqual(output, source)
    }

    func testFootnoteDefinitionIsNotTreatedAsImage() {
        let source = "[^1]: A note with detail"
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertEqual(output, source)
    }

    func testImagePathWithSpacesInAngleBrackets() {
        let output = MarkdownPreprocessor.prepare(
            "![diagram](<assets with spaces/flow.svg>)",
            documentURL: documentURL
        )
        XCTAssertTrue(
            output.contains("file:///tmp/mdreader-tests/docs/assets%20with%20spaces/flow.svg"),
            output
        )
    }

    func testRemoteImageBecomesLink() {
        let output = MarkdownPreprocessor.prepare(
            "![logo](https://example.com/logo.png)",
            documentURL: documentURL
        )
        XCTAssertFalse(output.contains("![logo]"))
        XCTAssertTrue(output.contains("[logo](https://example.com/logo.png)"))
    }

    func testImageInsideFencedCodeIsUntouched() {
        let source = """
        ```markdown
        ![cover](assets/cover.png)
        ```
        """
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertTrue(output.contains("![cover](assets/cover.png)"))
        XCTAssertFalse(output.contains("file:///"))
    }

    func testImageInsideInlineCodeIsUntouched() {
        let source = "This is `![cover](assets/cover.png)` in code."
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertTrue(output.contains("`![cover](assets/cover.png)`"))
        XCTAssertFalse(output.contains("file:///"))
    }

    func testImageInsideDisplayMathIsUntouched() {
        let source = """
        $$
        ![cover](assets/cover.png)
        $$
        """
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertTrue(output.contains("![cover](assets/cover.png)"))
        XCTAssertFalse(output.contains("file:///"))
    }

    func testRawHTMLBlockBecomesCodeFence() {
        let source = """
        <div align="center">
        <h2>Hello</h2>
        </div>

        After
        """
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertTrue(output.contains("```html"), output)
        XCTAssertTrue(output.contains("<div align=\"center\">"), output)
        XCTAssertTrue(output.contains("After"), output)
    }

    func testOneLineHTMLCommentIsWrappedSafely() {
        let source = "<!-- a comment -->\n\nAfter"
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertTrue(output.contains("```html"), output)
        XCTAssertTrue(output.contains("<!-- a comment -->"), output)
        XCTAssertTrue(output.contains("After"), output)
    }

    func testDataImageIsRemoved() {
        let source = "![x](data:image/png;base64,AAAA)"
        let output = MarkdownPreprocessor.prepare(source, documentURL: documentURL)
        XCTAssertTrue(output.contains("内嵌图片已省略"), output)
    }
}

final class MarkdownChunkerTests: XCTestCase {
    func testHeadingsSplitChunks() {
        let source = """
        # First

        Hello.

        # Second

        World.
        """
        let chunks = MarkdownChunker.chunks(from: source)
        XCTAssertEqual(chunks.count, 2)
        XCTAssertTrue(chunks[0].text.hasPrefix("# First"))
        XCTAssertTrue(chunks[1].text.hasPrefix("# Second"))
    }

    func testHeadingInsideFenceDoesNotSplit() {
        let source = """
        # First

        ```sh
        # not a heading
        ```

        Still first.
        """
        let chunks = MarkdownChunker.chunks(from: source)
        XCTAssertEqual(chunks.count, 1)
    }

    func testHeadingInsideDisplayMathDoesNotSplit() {
        let source = """
        # First

        $$
        # not a heading
        $$

        Still first.
        """
        let chunks = MarkdownChunker.chunks(from: source)
        XCTAssertEqual(chunks.count, 1)
    }

    func testLargeChunkSplitsAtBlankLines() {
        let paragraph = String(repeating: "word ", count: 20)
        let source = (0..<10)
            .map { _ in paragraph }
            .joined(separator: "\n\n")
        let chunks = MarkdownChunker.chunks(from: source, maxBytes: 120)
        XCTAssertGreaterThan(chunks.count, 1)
        XCTAssertEqual(
            chunks.map(\.text).joined(separator: "\n\n"),
            source
        )
    }

    func testEmptyDocumentHasNoChunks() {
        XCTAssertTrue(MarkdownChunker.chunks(from: "").isEmpty)
    }
}

final class DirectoryScannerTests: XCTestCase {
    func testFirstMarkdownFilePrefersShallowestNode() {
        let rootFile = FileNode(
            url: URL(fileURLWithPath: "/tmp/root/README.md"),
            isDirectory: false
        )
        let nestedFile = FileNode(
            url: URL(fileURLWithPath: "/tmp/root/docs/a.md"),
            isDirectory: false
        )
        let folder = FileNode(
            url: URL(fileURLWithPath: "/tmp/root/docs"),
            isDirectory: true,
            children: [nestedFile]
        )

        XCTAssertEqual([folder, rootFile].firstMarkdownFile?.url, rootFile.url)
    }

    func testScannerPrunesEmptyAndIgnoredDirectories() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("mdreader-scan-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }

        let docs = root.appendingPathComponent("docs")
        let nested = docs.appendingPathComponent("nested")
        let empty = docs.appendingPathComponent("empty")
        let hidden = root.appendingPathComponent(".hidden")
        let ignored = root.appendingPathComponent("node_modules")

        for directory in [nested, empty, hidden, ignored] {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        }

        try "a".write(
            to: docs.appendingPathComponent("a.md"),
            atomically: true,
            encoding: .utf8
        )
        try "b".write(
            to: nested.appendingPathComponent("b.markdown"),
            atomically: true,
            encoding: .utf8
        )
        try "x".write(
            to: docs.appendingPathComponent("x.txt"),
            atomically: true,
            encoding: .utf8
        )
        try "c".write(
            to: ignored.appendingPathComponent("c.md"),
            atomically: true,
            encoding: .utf8
        )
        try "d".write(
            to: hidden.appendingPathComponent("d.md"),
            atomically: true,
            encoding: .utf8
        )

        try FileManager.default.createSymbolicLink(
            at: docs.appendingPathComponent("loop"),
            withDestinationURL: root
        )

        let outcome = DirectoryScanner.scan(root: root)
        XCTAssertEqual(outcome.fileCount, 2)
        XCTAssertEqual(outcome.skippedSymlinks, 1)
        XCTAssertEqual(outcome.nodes.count, 1)
        XCTAssertEqual(outcome.nodes.first?.name, "docs")
        XCTAssertEqual(outcome.nodes.first?.children?.count, 2)
        XCTAssertEqual(outcome.nodes.first?.children?.first?.name, "nested")
        XCTAssertEqual(
            outcome.nodes.first?.children?.first?.children?.first?.name,
            "b.markdown"
        )
    }
}
