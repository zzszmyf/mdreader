import AppKit
import MarkdownView
import SwiftUI

/// Code blocks without a JavaScript highlighter. Highlightr spins up a
/// JavaScriptCore context for a feature that is not essential in a reader, and
/// it is one of the larger memory/CPU costs in a document full of code.
struct PlainCodeBlockStyle: MarkdownCodeBlockStyle {
    @MainActor
    func makeBody(configuration: Configuration) -> some View {
        PlainCodeBlock(configuration: configuration)
    }
}

private struct PlainCodeBlock: View {
    let configuration: MarkdownCodeBlockStyleConfiguration

    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(configuration.language ?? "code")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(configuration.code, forType: .string)
                    copied = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copied = false
                    }
                } label: {
                    Label(copied ? "已复制" : "复制", systemImage: copied ? "checkmark" : "square.on.square")
                        .labelStyle(.titleAndIcon)
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider()

            ScrollView(.horizontal) {
                Text(verbatim: configuration.code)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(.quaternary.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.quaternary)
        }
    }
}
