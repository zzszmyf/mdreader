import Foundation

/// One visible row in the folder tree.
public struct FileNode: Identifiable, Hashable, Sendable {
    public let url: URL
    public let isDirectory: Bool
    public let children: [FileNode]?

    public var id: URL { url }
    public var name: String { url.lastPathComponent }
    public var isMarkdownFile: Bool { !isDirectory }

    public init(url: URL, isDirectory: Bool, children: [FileNode]? = nil) {
        self.url = url
        self.isDirectory = isDirectory
        self.children = children
    }
}

public extension Array where Element == FileNode {
    /// The shallowest leaf in document order, so a root-level file wins over
    /// something buried in a folder.
    var firstMarkdownFile: FileNode? {
        var level = self
        while !level.isEmpty {
            for node in level where !node.isDirectory {
                return node
            }
            level = level.flatMap { $0.children ?? [] }
        }
        return nil
    }

    var markdownFileCount: Int {
        reduce(0) { partial, node in
            if node.isDirectory {
                return partial + (node.children?.markdownFileCount ?? 0)
            }
            return partial + 1
        }
    }

    func containsFile(at url: URL) -> Bool {
        let target = url.standardizedFileURL
        for node in self {
            if !node.isDirectory, node.url.standardizedFileURL == target {
                return true
            }
            if node.children?.containsFile(at: target) == true {
                return true
            }
        }
        return false
    }
}
