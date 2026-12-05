import MarkdownView
import MDReaderCore
import SwiftUI

struct DocumentView: View {
    let document: MarkdownDocument

    var body: some View {
        ScrollView {
            if document.chunks.isEmpty {
                Text("这个文件是空的")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(80)
            } else {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(document.chunks) { chunk in
                        MarkdownView(chunk.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 44)
                .padding(.vertical, 34)
                .frame(maxWidth: 880, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .markdownMathRenderingEnabled()
        .markdownBaseURL(document.baseURL)
        .markdownTableStyle(.default)
        .markdownCodeBlockStyle(PlainCodeBlockStyle())
        .markdownElementRenderer(
            .image(LocalFileImageRenderer(), urlScheme: "file")
        )
        .markdownElementRenderer(
            .image(RemoteImagePlaceholderRenderer(), urlScheme: "http")
        )
        .markdownElementRenderer(
            .image(RemoteImagePlaceholderRenderer(), urlScheme: "https")
        )
        .textSelection(.enabled)
        .id(document.id)
        .navigationTitle(document.title)
        .navigationSubtitle(document.baseURL.path)
    }
}

struct WelcomeView: View {
    let openFolder: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "text.book.closed")
                .font(.system(size: 52, weight: .ultraLight))
                .foregroundStyle(.secondary)

            Text("MDReader")
                .font(.system(size: 24, weight: .semibold, design: .rounded))

            Text("打开一个文件夹，左侧会列出其中所有 Markdown 文档。")
                .font(.callout)
                .foregroundStyle(.secondary)

            Button("打开目录…", action: openFolder)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 2)

            Text("也可以把文件夹直接拖进窗口")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
