import Foundation

/// Converts a Markdown source into a form that is safe for the lightweight
/// renderer:
///
/// - relative image paths become absolute `file://` URLs handled by
///   `LocalFileImageRenderer` (no WKWebView, including SVG);
/// - remote images become ordinary links (local-first by default);
/// - raw HTML blocks become fenced `html` code blocks, so a document cannot
///   silently spawn a WebKit process.
public enum MarkdownPreprocessor {
    public static func prepare(_ source: String, documentURL: URL) -> String {
        var text = MarkdownSyntax.normalizingLineEndings(source)
        if text.hasPrefix("\u{FEFF}") {
            text.removeFirst()
        }

        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var output: [String] = []
        output.reserveCapacity(lines.count)

        var fence: MarkdownSyntax.Fence?
        var inDisplayMath = false
        var htmlBlock: HTMLBlock?

        func flushHTMLBlock() {
            guard let block = htmlBlock else { return }
            output.append(contentsOf: codeFence(for: block.lines))
            htmlBlock = nil
        }

        for line in lines {
            if let activeFence = fence {
                output.append(line)
                if MarkdownSyntax.closesFence(line, fence: activeFence) {
                    fence = nil
                }
                continue
            }

            if let block = htmlBlock {
                if block.terminator == nil,
                   line.trimmingCharacters(in: .whitespaces).isEmpty {
                    flushHTMLBlock()
                    output.append(line)
                    continue
                }

                htmlBlock?.lines.append(line)
                if let terminator = block.terminator,
                   line.lowercased().contains(terminator) {
                    flushHTMLBlock()
                }
                continue
            }

            if inDisplayMath {
                output.append(line)
                if MarkdownSyntax.displayMathDelimiterCount(line) % 2 == 1 {
                    inDisplayMath = false
                }
                continue
            }

            if let openingFence = MarkdownSyntax.openingFence(line) {
                fence = openingFence
                output.append(line)
                continue
            }

            if MarkdownSyntax.displayMathDelimiterCount(line) % 2 == 1 {
                inDisplayMath = true
                output.append(line)
                continue
            }

            if let start = htmlBlockStart(line) {
                htmlBlock = start
                if let terminator = start.terminator,
                   line.lowercased().contains(terminator) {
                    flushHTMLBlock()
                }
                continue
            }

            if let rewritten = transformReferenceDefinition(
                in: line,
                documentURL: documentURL
            ) {
                output.append(rewritten)
            } else {
                output.append(
                    transformImagesOutsideInlineCode(in: line, documentURL: documentURL)
                )
            }
        }

        flushHTMLBlock()
        return output.joined(separator: "\n")
    }
}

// MARK: - HTML blocks

private extension MarkdownPreprocessor {
    struct HTMLBlock {
        var lines: [String]
        let terminator: String?
    }

    static let blockTagNames: Set<String> = [
        "address", "article", "aside", "base", "basefont", "blockquote", "body",
        "caption", "center", "col", "colgroup", "dd", "details", "dialog", "dir",
        "div", "dl", "dt", "fieldset", "figcaption", "figure", "footer", "form",
        "frame", "frameset", "h1", "h2", "h3", "h4", "h5", "h6", "head",
        "header", "hr", "html", "iframe", "legend", "li", "link", "main", "menu",
        "menuitem", "nav", "noframes", "ol", "optgroup", "option", "p", "param",
        "search", "section", "summary", "table", "tbody", "td", "tfoot", "th",
        "thead", "title", "tr", "track", "ul",
    ]

    static func htmlBlockStart(_ line: String) -> HTMLBlock? {
        guard MarkdownSyntax.leadingSpaceCount(line) <= 3 else { return nil }
        let trimmed = line.drop { $0 == " " }
        guard trimmed.hasPrefix("<") else { return nil }

        let lower = trimmed.lowercased()
        if lower.hasPrefix("<!--") {
            return HTMLBlock(lines: [line], terminator: "-->")
        }
        if lower.hasPrefix("<?") {
            return HTMLBlock(lines: [line], terminator: "?>")
        }
        if lower.hasPrefix("<![cdata[") {
            return HTMLBlock(lines: [line], terminator: "]]>")
        }
        if lower.hasPrefix("<!doctype") {
            return HTMLBlock(lines: [line], terminator: nil)
        }

        let afterOpeningBracket = trimmed.dropFirst()
        let isClosingTag = afterOpeningBracket.first == "/"
        let nameSource = isClosingTag ? afterOpeningBracket.dropFirst() : afterOpeningBracket
        let name = nameSource.prefix {
            $0.isLetter || $0.isNumber || $0 == "-"
        }
        guard !name.isEmpty else { return nil }

        let tag = name.lowercased()
        guard blockTagNames.contains(tag) else { return nil }

        let rest = nameSource.dropFirst(name.count)
        guard let next = rest.first,
              next == ">" || next == "/" || next.isWhitespace else {
            return nil
        }

        if ["script", "pre", "style", "textarea"].contains(tag) {
            return HTMLBlock(lines: [line], terminator: "</\(tag)>")
        }
        return HTMLBlock(lines: [line], terminator: nil)
    }

    static func codeFence(for lines: [String]) -> [String] {
        var maximumRun = 0
        for line in lines {
            var run = 0
            for character in line {
                if character == "`" {
                    run += 1
                    maximumRun = max(maximumRun, run)
                } else {
                    run = 0
                }
            }
        }

        let marker = String(repeating: "`", count: max(3, maximumRun + 1))
        var result = ["\(marker)html"]
        result.append(contentsOf: lines)
        result.append(marker)
        result.append("")
        return result
    }
}

// MARK: - Images

private extension MarkdownPreprocessor {
    static let imagePattern = try! NSRegularExpression(
        pattern: #"!\[([^\]]*)\]\(\s*(?:<([^>\n]+)>|([^)\s]+))(?:\s+(?:"[^"]*"|'[^']*'))?\s*\)"#
    )

    static func transformImagesOutsideInlineCode(
        in line: String,
        documentURL: URL
    ) -> String {
        var output = ""
        var plainStart = line.startIndex
        var cursor = line.startIndex

        while cursor < line.endIndex {
            guard line[cursor] == "`" else {
                cursor = line.index(after: cursor)
                continue
            }

            let runLength = line[cursor...].prefix { $0 == "`" }.count
            let contentStart = line.index(cursor, offsetBy: runLength)

            guard let closing = findBacktickRun(
                in: line,
                from: contentStart,
                length: runLength
            ) else {
                cursor = contentStart
                continue
            }

            output += transformImages(
                in: String(line[plainStart..<cursor]),
                documentURL: documentURL
            )
            let contentEnd = line.index(closing, offsetBy: runLength)
            output += String(line[cursor..<contentEnd])
            cursor = contentEnd
            plainStart = contentEnd
        }

        output += transformImages(
            in: String(line[plainStart...]),
            documentURL: documentURL
        )
        return output
    }

    static func findBacktickRun(
        in line: String,
        from start: String.Index,
        length: Int
    ) -> String.Index? {
        var cursor = start
        while cursor < line.endIndex {
            guard line[cursor] == "`" else {
                cursor = line.index(after: cursor)
                continue
            }
            let runLength = line[cursor...].prefix { $0 == "`" }.count
            if runLength == length {
                return cursor
            }
            cursor = line.index(cursor, offsetBy: runLength)
        }
        return nil
    }

    static func transformImages(in line: String, documentURL: URL) -> String {
        let nsLine = line as NSString
        let matches = imagePattern.matches(
            in: line,
            range: NSRange(location: 0, length: nsLine.length)
        )
        guard !matches.isEmpty else { return line }

        var output = ""
        output.reserveCapacity(line.count)
        var cursor = 0

        for match in matches {
            let prefixRange = NSRange(
                location: cursor,
                length: match.range.location - cursor
            )
            output += nsLine.substring(with: prefixRange)

            let alt = nsLine.substring(with: match.range(at: 1))
            let angleSourceRange = match.range(at: 2)
            let sourceRange = angleSourceRange.location != NSNotFound
                ? angleSourceRange
                : match.range(at: 3)
            let source = nsLine.substring(with: sourceRange)
            output += replacement(alt: alt, source: source, documentURL: documentURL)
            cursor = match.range.location + match.range.length
        }

        if cursor < nsLine.length {
            output += nsLine.substring(from: cursor)
        }
        return output
    }

    static func replacement(alt: String, source: String, documentURL: URL) -> String {
        let lowercasedSource = source.lowercased()

        if lowercasedSource.hasPrefix("http://") || lowercasedSource.hasPrefix("https://") {
            let label = alt.isEmpty ? "远端图片" : alt
            return "[\(escapeLinkText(label))](\(source))"
        }

        if lowercasedSource.hasPrefix("data:") {
            return "*[内嵌图片已省略]*"
        }

        if let url = URL(string: source), url.scheme != nil {
            // Already absolute; `file:` is handled by LocalFileImageRenderer.
            return "![\(alt)](\(source))"
        }

        guard let fileURL = localFileURL(for: source, documentURL: documentURL) else {
            return "![\(alt)](\(source))"
        }
        return "![\(alt)](\(fileURL.absoluteString))"
    }

    static func localFileURL(for source: String, documentURL: URL) -> URL? {
        var path = source.removingPercentEncoding ?? source
        guard !path.isEmpty, !path.hasPrefix("#") else { return nil }

        if path.hasPrefix("~") {
            path = (path as NSString).expandingTildeInPath
        }

        let base = documentURL.deletingLastPathComponent()
        if path.hasPrefix("/") {
            return URL(fileURLWithPath: path).standardizedFileURL
        }
        return base.appendingPathComponent(path).standardizedFileURL
    }

    static let referenceDefinitionPattern = try! NSRegularExpression(
        pattern: #"^ {0,3}\[([^\]]+)\]:\s*(?:<([^>\n]+)>|([^\s]+))(\s+(?:"[^"]*"|'[^']*'|\([^)]*\)))?\s*$"#
    )

    static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "tif", "tiff", "heic", "avif",
    ]

    /// Reference-style image definitions need the same absolute-path treatment
    /// as inline images, otherwise MarkdownView would resolve them through its
    /// WebKit-based SVG path.
    static func transformReferenceDefinition(
        in line: String,
        documentURL: URL
    ) -> String? {
        let nsLine = line as NSString
        guard let match = referenceDefinitionPattern.firstMatch(
            in: line,
            range: NSRange(location: 0, length: nsLine.length)
        ) else {
            return nil
        }

        let label = nsLine.substring(with: match.range(at: 1))
        guard !label.hasPrefix("^") else { return nil }

        let angleRange = match.range(at: 2)
        let sourceRange = angleRange.location != NSNotFound
            ? angleRange
            : match.range(at: 3)
        let source = nsLine.substring(with: sourceRange)

        if source.lowercased().hasPrefix("http://")
            || source.lowercased().hasPrefix("https://")
            || source.contains(":") {
            return nil
        }

        let ext = (source as NSString).pathExtension.lowercased()
        guard imageExtensions.contains(ext),
              let fileURL = localFileURL(for: source, documentURL: documentURL) else {
            return nil
        }

        let titleRange = match.range(at: 4)
        let title = titleRange.location != NSNotFound
            ? nsLine.substring(with: titleRange)
            : ""
        return "[\(label)]: \(fileURL.absoluteString)\(title)"
    }

    static func escapeLinkText(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "[", with: "\\[")
            .replacingOccurrences(of: "]", with: "\\]")
    }
}
