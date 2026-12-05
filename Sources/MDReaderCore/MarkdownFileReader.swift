import Foundation

public enum MarkdownFileError: LocalizedError {
    case unsupportedEncoding

    public var errorDescription: String? {
        switch self {
        case .unsupportedEncoding:
            return "无法识别文件编码（支持 UTF-8、UTF-16、Latin-1）"
        }
    }
}

public enum MarkdownFileReader {
    /// Reads in a background task. UTF-8 is tried first, then the usual
    /// fallbacks; a handful of old Chinese documents are GB18030, which is not
    /// covered here on purpose (Foundation has no built-in decoder for it).
    public static func read(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: [.mappedIfSafe])

        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            if let text = String(data: data.dropFirst(3), encoding: .utf8) {
                return text
            }
        }
        if let text = String(data: data, encoding: .utf8) {
            return text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        }
        if let text = String(data: data, encoding: .utf16) {
            return text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        }
        if let text = String(data: data, encoding: .isoLatin1) {
            return text
        }
        throw MarkdownFileError.unsupportedEncoding
    }
}
