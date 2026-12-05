import Foundation

public struct MarkdownChunk: Identifiable, Hashable, Sendable {
    public let id: Int
    public let text: String

    public init(id: Int, text: String) {
        self.id = id
        self.text = text
    }
}

public struct MarkdownDocument: Identifiable, Sendable {
    public let id: UUID
    public let url: URL
    public let title: String
    public let baseURL: URL
    public let chunks: [MarkdownChunk]
    public let byteCount: Int

    public init(url: URL, chunks: [MarkdownChunk], byteCount: Int) {
        self.id = UUID()
        self.url = url
        self.title = url.deletingPathExtension().lastPathComponent.isEmpty
            ? url.lastPathComponent
            : url.deletingPathExtension().lastPathComponent
        self.baseURL = url.deletingLastPathComponent()
        self.chunks = chunks
        self.byteCount = byteCount
    }
}
