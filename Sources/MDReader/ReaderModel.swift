import AppKit
import Combine
import Foundation
import MDReaderCore

@MainActor
final class ReaderModel: ObservableObject {
    @Published private(set) var root: URL?
    @Published private(set) var nodes: [FileNode] = []
    @Published private(set) var document: MarkdownDocument?
    @Published private(set) var isLoadingDocument = false
    @Published private(set) var isScanning = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var scanSummary = ""

    @Published var selection: URL? {
        didSet {
            guard selection != oldValue else { return }
            if let selection {
                UserDefaults.standard.set(selection.path, forKey: Self.lastFileKey)
            }
            loadSelection()
        }
    }

    private static let lastFolderKey = "MDReader.lastFolderPath"
    private static let lastFileKey = "MDReader.lastFilePath"

    private var scanTask: Task<Void, Never>?
    private var loadTask: Task<Void, Never>?
    private var pendingSelection: URL?

    init() {
        restoreInitialLocation()
    }

    var rootName: String {
        root?.lastPathComponent ?? "MDReader"
    }

    func select(_ url: URL?) {
        guard let url else {
            selection = nil
            return
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              !isDirectory.boolValue else {
            // Clicking a folder in the sidebar should not try to read it as a
            // document. The folder row is a disclosure control, not a file.
            return
        }
        selection = url
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.message = "选择一个包含 Markdown 文档的目录"
        panel.prompt = "打开"
        if let root {
            panel.directoryURL = root.deletingLastPathComponent()
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openFolder(url)
    }

    func openFolder(_ url: URL, selecting fileURL: URL? = nil) {
        let folder = url.standardizedFileURL
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            errorMessage = "无法打开这个目录：\(folder.path)"
            return
        }

        scanTask?.cancel()
        loadTask?.cancel()
        root = folder
        nodes = []
        document = nil
        selection = nil
        errorMessage = nil
        isScanning = true
        isLoadingDocument = false
        scanSummary = ""
        pendingSelection = fileURL
        UserDefaults.standard.set(folder.path, forKey: Self.lastFolderKey)

        scanTask = Task { [weak self] in
            let outcome = await Task.detached(priority: .userInitiated) {
                DirectoryScanner.scan(root: folder)
            }.value

            guard !Task.isCancelled, let self, self.root == folder else { return }
            self.nodes = outcome.nodes
            self.isScanning = false
            self.scanSummary = "\(outcome.fileCount) 篇 Markdown"

            let restored = Self.restoreSelection(in: outcome.nodes)
            let target = self.pendingSelection
                ?? restored
                ?? Self.preferredInitialFile(in: outcome.nodes)
            self.pendingSelection = nil

            if let target, outcome.nodes.containsFile(at: target) {
                self.selection = target
            } else {
                self.selection = nil
                if outcome.fileCount == 0 {
                    self.errorMessage = "这个目录下没有找到 Markdown 文件"
                }
            }
        }
    }

    func rescan() {
        guard let root else {
            chooseFolder()
            return
        }
        openFolder(root, selecting: selection)
    }

    func reloadSelected() {
        guard let selection else { return }
        load(selection)
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func acceptDrop(_ urls: [URL]) -> Bool {
        guard let first = urls.first else { return false }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: first.path, isDirectory: &isDirectory) else {
            return false
        }
        if isDirectory.boolValue {
            openFolder(first)
            return true
        }
        let ext = first.pathExtension.lowercased()
        guard ext == "md" || ext == "markdown" else { return false }
        openFolder(first.deletingLastPathComponent(), selecting: first)
        return true
    }

    private func loadSelection() {
        guard let selection else {
            loadTask?.cancel()
            document = nil
            isLoadingDocument = false
            return
        }
        load(selection)
    }

    private func load(_ url: URL) {
        loadTask?.cancel()
        document = nil
        errorMessage = nil
        isLoadingDocument = true

        let selectedURL = url
        loadTask = Task { [weak self] in
            let outcome = await Task.detached(priority: .userInitiated) {
                do {
                    let text = try MarkdownFileReader.read(selectedURL)
                    let prepared = MarkdownPreprocessor.prepare(
                        text,
                        documentURL: selectedURL
                    )
                    let chunks = MarkdownChunker.chunks(from: prepared)
                    let document = MarkdownDocument(
                        url: selectedURL,
                        chunks: chunks,
                        byteCount: text.utf8.count
                    )
                    return LoadOutcome.success(document)
                } catch {
                    return LoadOutcome.failure(error.localizedDescription)
                }
            }.value

            guard !Task.isCancelled,
                  let self,
                  self.selection == selectedURL else { return }

            self.isLoadingDocument = false
            switch outcome {
            case .success(let document):
                self.document = document
            case .failure(let message):
                self.document = nil
                self.errorMessage = message
            }
        }
    }

    private func restoreInitialLocation() {
        let arguments = CommandLine.arguments.dropFirst().filter {
            !$0.hasPrefix("-")
        }
        if let path = arguments.first {
            let url = URL(fileURLWithPath: path).standardizedFileURL
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) {
                if isDirectory.boolValue {
                    openFolder(url)
                } else {
                    openFolder(
                        url.deletingLastPathComponent(),
                        selecting: url
                    )
                }
                return
            }
        }

        guard let path = UserDefaults.standard.string(forKey: Self.lastFolderKey) else {
            return
        }
        let url = URL(fileURLWithPath: path).standardizedFileURL
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
           isDirectory.boolValue {
            openFolder(url)
        }
    }

    private static func restoreSelection(in nodes: [FileNode]) -> URL? {
        guard let path = UserDefaults.standard.string(forKey: lastFileKey) else {
            return nil
        }
        let url = URL(fileURLWithPath: path).standardizedFileURL
        return nodes.containsFile(at: url) ? url : nil
    }

    private static func preferredInitialFile(in nodes: [FileNode]) -> URL? {
        let conventionalNames = ["readme.md", "index.md", "readme.markdown"]
        for name in conventionalNames {
            if let file = nodes.first(where: {
                !$0.isDirectory && $0.name.lowercased() == name
            }) {
                return file.url
            }
        }
        return nodes.firstMarkdownFile?.url
    }
}

private enum LoadOutcome: Sendable {
    case success(MarkdownDocument)
    case failure(String)
}
