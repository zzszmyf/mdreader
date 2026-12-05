import SwiftUI

struct ContentView: View {
    @ObservedObject var model: ReaderModel

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model)
                .navigationSplitViewColumnWidth(min: 210, ideal: 260)
        } detail: {
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    model.chooseFolder()
                } label: {
                    Label("打开目录", systemImage: "folder")
                }
                .help("打开一个文件夹（⌘O）")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    model.reloadSelected()
                } label: {
                    Label("重新载入", systemImage: "arrow.clockwise")
                }
                .disabled(model.selection == nil)
                .help("重新载入当前文档（⌘R）")

                Button {
                    model.rescan()
                } label: {
                    Label("重新扫描", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(model.root == nil)
                .help("重新扫描目录（⇧⌘R）")
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            model.acceptDrop(urls)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let document = model.document {
            DocumentView(document: document)
        } else if model.isLoadingDocument {
            LoadingView()
        } else if let error = model.errorMessage {
            MessageView(
                symbol: "exclamationmark.triangle",
                title: "打不开",
                message: error,
                primaryActionTitle: "打开目录…",
                primaryAction: model.chooseFolder
            )
        } else if model.isScanning {
            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.small)
                Text("正在扫描目录…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } else if model.selection == nil, model.root != nil {
            MessageView(
                symbol: "doc.text.magnifyingglass",
                title: "没有选中文档",
                message: "左侧选择一篇 Markdown，或者打开另一个目录。",
                primaryActionTitle: "打开目录…",
                primaryAction: model.chooseFolder
            )
        } else {
            WelcomeView(openFolder: model.chooseFolder)
        }
    }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
            Text("正在打开文档…")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

private struct MessageView: View {
    let symbol: String
    let title: String
    let message: String
    let primaryActionTitle: String?
    let primaryAction: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(.secondary)

            Text(title)
                .font(.title3.weight(.semibold))

            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            if let primaryActionTitle {
                Button(primaryActionTitle, action: primaryAction)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
        }
        .padding(40)
    }
}
