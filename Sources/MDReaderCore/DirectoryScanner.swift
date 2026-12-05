import Foundation

public struct ScanOutcome: Sendable {
    public let nodes: [FileNode]
    public let fileCount: Int
    public let skippedSymlinks: Int
    public let truncatedDirectories: Int

    public init(
        nodes: [FileNode],
        fileCount: Int,
        skippedSymlinks: Int,
        truncatedDirectories: Int
    ) {
        self.nodes = nodes
        self.fileCount = fileCount
        self.skippedSymlinks = skippedSymlinks
        self.truncatedDirectories = truncatedDirectories
    }

    public static let empty = ScanOutcome(
        nodes: [],
        fileCount: 0,
        skippedSymlinks: 0,
        truncatedDirectories: 0
    )
}

/// Builds a pruned Markdown-only tree without reading file contents.
public enum DirectoryScanner {
    private static let skippedDirectoryNames: Set<String> = [
        ".git", ".hg", ".svn", ".build", ".swiftpm", ".next", ".nuxt",
        "node_modules", "bower_components", "pods", "deriveddata",
        "venv", ".venv", "__pycache__", ".obsidian", ".trash",
    ]
    private static let markdownExtensions: Set<String> = ["md", "markdown"]
    private static let maximumDepth = 40

    public static func scan(root: URL) -> ScanOutcome {
        let fileManager = FileManager.default
        var visitedRealDirectories = Set<String>()
        var fileCount = 0
        var skippedSymlinks = 0
        var truncatedDirectories = 0

        func walk(_ directory: URL, depth: Int) -> [FileNode] {
            guard depth < maximumDepth else {
                truncatedDirectories += 1
                return []
            }

            let realPath = directory.resolvingSymlinksInPath().standardizedFileURL.path
            guard visitedRealDirectories.insert(realPath).inserted else {
                return []
            }

            guard let entries = try? fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [
                    .isDirectoryKey,
                    .isRegularFileKey,
                    .isSymbolicLinkKey,
                ],
                options: [.skipsHiddenFiles]
            ) else {
                return []
            }

            var nodes: [FileNode] = []
            nodes.reserveCapacity(entries.count)

            for entry in entries {
                let name = entry.lastPathComponent
                if skippedDirectoryNames.contains(name.lowercased()) {
                    continue
                }

                let values = try? entry.resourceValues(forKeys: [
                    .isDirectoryKey,
                    .isRegularFileKey,
                    .isSymbolicLinkKey,
                ])

                // A symlinked directory can create cycles and escape the chosen
                // library root. A reader has no strong reason to follow them.
                if values?.isSymbolicLink == true {
                    skippedSymlinks += 1
                    continue
                }

                if values?.isDirectory == true {
                    let children = walk(entry, depth: depth + 1)
                    if !children.isEmpty {
                        nodes.append(
                            FileNode(url: entry, isDirectory: true, children: children)
                        )
                    }
                    continue
                }

                guard values?.isRegularFile == true else { continue }
                let ext = entry.pathExtension.lowercased()
                guard markdownExtensions.contains(ext) else { continue }

                fileCount += 1
                nodes.append(FileNode(url: entry, isDirectory: false))
            }

            nodes.sort { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory {
                    return lhs.isDirectory
                }
                let comparison = lhs.name.localizedStandardCompare(rhs.name)
                if comparison == .orderedSame {
                    return lhs.url.path < rhs.url.path
                }
                return comparison == .orderedAscending
            }

            return nodes
        }

        let nodes = walk(root, depth: 0)
        return ScanOutcome(
            nodes: nodes,
            fileCount: fileCount,
            skippedSymlinks: skippedSymlinks,
            truncatedDirectories: truncatedDirectories
        )
    }
}
