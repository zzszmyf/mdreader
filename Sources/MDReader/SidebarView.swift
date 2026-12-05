import MDReaderCore
import SwiftUI

struct SidebarView: View {
    @ObservedObject var model: ReaderModel

    private var listSelection: Binding<URL?> {
        Binding(
            get: { model.selection },
            set: { model.select($0) }
        )
    }

    var body: some View {
        List(selection: listSelection) {
            Section {
                if model.nodes.isEmpty, !model.isScanning {
                    Text(model.root == nil ? "还没有打开目录" : "没有 Markdown 文件")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                } else {
                    OutlineGroup(model.nodes, children: \.children) { node in
                        FileRow(node: node)
                            .modifier(
                                SelectionTag(url: node.isDirectory ? nil : node.url)
                            )
                            .contextMenu {
                                Button("在 Finder 中显示") {
                                    model.revealInFinder(node.url)
                                }
                                if node.isDirectory {
                                    Divider()
                                    Button("重新扫描目录") {
                                        model.rescan()
                                    }
                                }
                            }
                    }
                }
            } header: {
                HStack(spacing: 6) {
                    Text(model.rootName)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if !model.scanSummary.isEmpty {
                        Text(model.scanSummary)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .overlay {
            if model.isScanning {
                VStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在扫描…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(18)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(radius: 8, y: 2)
            }
        }
    }
}

/// Directories need to stay expandable without becoming a selected document.
private struct SelectionTag: ViewModifier {
    let url: URL?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let url {
            content.tag(url)
        } else {
            content
        }
    }
}

private struct FileRow: View {
    let node: FileNode

    var body: some View {
        Label {
            Text(node.name)
                .lineLimit(1)
                .truncationMode(.middle)
        } icon: {
            Image(systemName: node.isDirectory ? "folder" : "doc.text")
                .foregroundStyle(node.isDirectory ? Color.accentColor : Color.secondary)
        }
        .help(node.url.path)
    }
}
