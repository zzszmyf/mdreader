import Foundation

/// Splits a document into independently renderable chunks so SwiftUI only has
/// to build the part that is near the viewport.
///
/// Headings are the preferred boundary. A very large section is split at blank
/// lines, which keeps code fences and display math intact.
public enum MarkdownChunker {
    public static func chunks(
        from source: String,
        maxBytes: Int = 96 * 1024
    ) -> [MarkdownChunk] {
        let text = MarkdownSyntax.normalizingLineEndings(source)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard !lines.isEmpty else { return [] }

        let limit = max(1, maxBytes)
        var chunks: [String] = []
        var current: [String] = []
        var currentBytes = 0
        var fence: MarkdownSyntax.Fence?
        var inDisplayMath = false

        func hasVisibleContent() -> Bool {
            current.contains {
                !$0.trimmingCharacters(in: .whitespaces).isEmpty
            }
        }

        func flush() {
            var start = 0
            var end = current.count
            while start < end,
                  current[start].trimmingCharacters(in: .whitespaces).isEmpty {
                start += 1
            }
            while end > start,
                  current[end - 1].trimmingCharacters(in: .whitespaces).isEmpty {
                end -= 1
            }
            if start < end {
                chunks.append(current[start..<end].joined(separator: "\n"))
            }
            current.removeAll(keepingCapacity: true)
            currentBytes = 0
        }

        for line in lines {
            if let activeFence = fence {
                current.append(line)
                currentBytes += line.utf8.count + 1
                if MarkdownSyntax.closesFence(line, fence: activeFence) {
                    fence = nil
                }
                continue
            }

            if inDisplayMath {
                current.append(line)
                currentBytes += line.utf8.count + 1
                if MarkdownSyntax.displayMathDelimiterCount(line) % 2 == 1 {
                    inDisplayMath = false
                }
                continue
            }

            if let openingFence = MarkdownSyntax.openingFence(line) {
                fence = openingFence
                current.append(line)
                currentBytes += line.utf8.count + 1
                continue
            }

            if MarkdownSyntax.displayMathDelimiterCount(line) % 2 == 1 {
                inDisplayMath = true
                current.append(line)
                currentBytes += line.utf8.count + 1
                continue
            }

            if MarkdownSyntax.isATXHeading(line), hasVisibleContent() {
                flush()
            }

            current.append(line)
            currentBytes += line.utf8.count + 1

            // Blank lines are safe split points outside fences/math. This also
            // covers long documents without any headings.
            if currentBytes >= limit,
               line.trimmingCharacters(in: .whitespaces).isEmpty {
                flush()
            }
        }

        flush()
        return chunks.enumerated().map { index, text in
            MarkdownChunk(id: index, text: text)
        }
    }
}
