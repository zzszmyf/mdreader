import Foundation

enum MarkdownSyntax {
    struct Fence {
        let marker: Character
        let length: Int
    }

    /// CommonMark allows a fence to be indented by at most three spaces.
    static func openingFence(_ line: String) -> Fence? {
        let spaces = leadingSpaceCount(line)
        guard spaces <= 3 else { return nil }

        var index = line.startIndex
        var skipped = 0
        while skipped < spaces, index < line.endIndex {
            index = line.index(after: index)
            skipped += 1
        }

        guard index < line.endIndex else { return nil }
        let marker = line[index]
        guard marker == "`" || marker == "~" else { return nil }

        let runLength = line[index...].prefix { $0 == marker }.count
        guard runLength >= 3 else { return nil }
        return Fence(marker: marker, length: runLength)
    }

    static func closesFence(_ line: String, fence: Fence) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first, first == fence.marker else { return false }
        let runLength = trimmed.prefix { $0 == fence.marker }.count
        guard runLength >= fence.length else { return false }
        return trimmed.dropFirst(runLength)
            .trimmingCharacters(in: .whitespaces)
            .isEmpty
    }

    static func isATXHeading(_ line: String) -> Bool {
        let spaces = leadingSpaceCount(line)
        guard spaces <= 3 else { return false }

        var index = line.startIndex
        var skipped = 0
        while skipped < spaces, index < line.endIndex {
            index = line.index(after: index)
            skipped += 1
        }

        var hashes = 0
        while index < line.endIndex, line[index] == "#", hashes < 7 {
            hashes += 1
            index = line.index(after: index)
        }
        guard (1...6).contains(hashes) else { return false }
        guard index < line.endIndex else { return true }
        return line[index] == " " || line[index] == "\t"
    }

    static func displayMathDelimiterCount(_ line: String) -> Int {
        line.components(separatedBy: "$$").count - 1
    }

    static func leadingSpaceCount(_ line: String) -> Int {
        line.prefix { $0 == " " }.count
    }

    static func normalizingLineEndings(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}
