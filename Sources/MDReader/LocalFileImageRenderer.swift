import AppKit
import ImageIO
import MarkdownView
import SwiftUI

struct LoadedImage: @unchecked Sendable {
    let image: NSImage
    let cost: Int
}

enum LocalImageLoader {
    /// Downsample large photos before they ever become an NSImage. A 6000px
    /// screenshot otherwise costs ~140 MB just for its bitmap.
    static func load(_ url: URL) -> LoadedImage? {
        if url.pathExtension.lowercased() == "svg" {
            guard let image = NSImage(contentsOf: url) else { return nil }
            let cost = Int(max(1, image.size.width * image.size.height * 4))
            return LoadedImage(image: image, cost: cost)
        }

        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return fallbackLoad(url)
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1800,
            kCGImageSourceShouldCacheImmediately: false,
        ]

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(
            source,
            0,
            options as CFDictionary
        ) else {
            return fallbackLoad(url)
        }

        let image = NSImage(
            cgImage: cgImage,
            size: NSSize(width: cgImage.width, height: cgImage.height)
        )
        return LoadedImage(
            image: image,
            cost: cgImage.width * cgImage.height * 4
        )
    }

    private static func fallbackLoad(_ url: URL) -> LoadedImage? {
        guard let image = NSImage(contentsOf: url) else { return nil }
        let cost = Int(max(1, image.size.width * image.size.height * 4))
        return LoadedImage(image: image, cost: cost)
    }
}

@MainActor
final class ImageCache {
    static let shared = ImageCache()

    private let cache = NSCache<NSURL, NSImage>()
    private let maxCost = 64 * 1024 * 1024

    private init() {
        cache.countLimit = 24
        cache.totalCostLimit = maxCost
    }

    func image(for url: URL) -> NSImage? {
        cache.object(forKey: url as NSURL)
    }

    func insert(_ image: NSImage, for url: URL, cost: Int) {
        cache.setObject(image, forKey: url as NSURL, cost: cost)
    }
}

@MainActor
struct LocalFileImageRenderer: MarkdownImageRenderer {
    typealias Configuration = MarkdownImageRendererConfiguration

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        LocalFileImageView(
            url: configuration.url,
            alternativeText: configuration.alternativeText
        )
    }
}

struct LocalFileImageView: View {
    let url: URL
    let alternativeText: String?

    @State private var image: NSImage?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: image.size.width)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(alternativeText ?? "")
            } else if failed {
                HStack(spacing: 8) {
                    Image(systemName: "photo.badge.exclamationmark")
                    Text(alternativeText?.isEmpty == false ? alternativeText! : "无法加载图片")
                        .lineLimit(2)
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let alternativeText, !alternativeText.isEmpty, image != nil {
                Text(alternativeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: url) {
            await load()
        }
    }

    private func load() async {
        if let cached = ImageCache.shared.image(for: url) {
            image = cached
            return
        }

        failed = false
        let loaded = await Task.detached(priority: .utility) {
            LocalImageLoader.load(url)
        }.value

        guard !Task.isCancelled else { return }
        guard let loaded else {
            failed = true
            return
        }

        ImageCache.shared.insert(loaded.image, for: url, cost: loaded.cost)
        image = loaded.image
    }
}

/// A last-resort guard for remote images that the preprocessor did not rewrite
/// (for example reference-style images). The reader stays offline by default.
@MainActor
struct RemoteImagePlaceholderRenderer: MarkdownImageRenderer {
    typealias Configuration = MarkdownImageRendererConfiguration

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        Link(destination: configuration.url) {
            HStack(spacing: 8) {
                Image(systemName: "link")
                Text(configuration.alternativeText?.isEmpty == false
                     ? configuration.alternativeText!
                     : "远端图片")
                    .lineLimit(2)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.35))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
