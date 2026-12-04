// TextImporter.swift — plain UTF-8 .txt import (S05). The file's contents are copied into
// the returned value; nothing keeps a reference to the external URL.

import Foundation

enum TextImportError: Error, Equatable {
    case unreadable
    case notUTF8
    case binary
    case empty
}

struct ImportedText: Equatable {
    let suggestedTitle: String
    let body: String
    let fileName: String
    let characterCount: Int

    /// True when the body is longer than the editor allows. The body is never truncated here.
    var exceedsLimit: Bool {
        return characterCount > ReaderLimits.maxTextCharacters
    }
}

enum TextImporter {
    /// Strips a UTF-8 BOM, requires valid UTF-8, rejects NUL bytes as binary,
    /// converts CRLF/CR to LF and trims. Never truncates.
    static func decode(data: Data, fileName: String) throws -> ImportedText {
        guard !data.isEmpty else {
            throw TextImportError.empty
        }

        var bytes: [UInt8] = [UInt8](data)
        if bytes.count >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF {
            bytes.removeFirst(3)
        }
        guard !bytes.isEmpty else {
            throw TextImportError.empty
        }
        if bytes.contains(0) {
            throw TextImportError.binary
        }
        guard let decoded = String(data: Data(bytes), encoding: .utf8) else {
            throw TextImportError.notUTF8
        }

        var text: String = decoded.replacingOccurrences(of: "\r\n", with: "\n")
        text = text.replacingOccurrences(of: "\r", with: "\n")
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw TextImportError.empty
        }

        return ImportedText(
            suggestedTitle: suggestedTitle(fromFileName: fileName),
            body: text,
            fileName: fileName,
            characterCount: TextValidation.characterCount(text)
        )
    }

    /// Reads the file under security-scoped access and decodes it.
    static func importFile(at url: URL) throws -> ImportedText {
        let scoped: Bool = url.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw TextImportError.unreadable
        }
        return try decode(data: data, fileName: url.lastPathComponent)
    }

    private static func suggestedTitle(fromFileName fileName: String) -> String {
        let lastComponent: String = (fileName as NSString).lastPathComponent
        let baseName: String = (lastComponent as NSString).deletingPathExtension
        let spaced: String = baseName.replacingOccurrences(of: "_", with: " ")
        let normalized: String = TextValidation.normalizedTitle(spaced)
        if normalized.isEmpty {
            return "Untitled text"
        }
        let limited: String = String(normalized.prefix(ReaderLimits.maxTitleCharacters))
        return limited.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
