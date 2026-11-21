import PDFKit

enum PDFToolsError: LocalizedError {
    case unreadable
    case locked
    case tooLarge

    var errorDescription: String? {
        switch self {
        case .unreadable: return "That file couldn't be opened as a PDF."
        case .locked: return "That PDF is password protected. Unlock it first, or paste the text instead."
        case .tooLarge: return "That PDF is scanned pages with no text, and too large to upload. Export fewer pages, or paste the text."
        }
    }
}

/// What we send for a PDF: its text when it has a text layer (slides, readings), otherwise the file itself.
struct PreparedPDF {
    let name: String
    let pageCount: Int
    /// The PDF to upload, only for scanned PDFs with no text. Nil when we send text.
    let data: Data?
    /// Extracted text, page by page. Also used as Ask's context.
    let text: String
    /// True when only the first pages are used.
    let trimmed: Bool
}

enum PDFTools {
    /// Below this much text we assume the PDF is scanned images and send the file instead.
    private static let minTextLayer = 500

    static func prepare(url: URL) throws -> PreparedPDF {
        let needsAccess = url.startAccessingSecurityScopedResource()
        defer { if needsAccess { url.stopAccessingSecurityScopedResource() } }

        guard let document = PDFDocument(url: url) else { throw PDFToolsError.unreadable }
        if document.isLocked { throw PDFToolsError.locked }
        let name = url.deletingPathExtension().lastPathComponent
        let total = document.pageCount
        guard total > 0 else { throw PDFToolsError.unreadable }
        let keep = min(total, AppConfig.maxPDFPages)

        var text = ""
        for index in 0..<keep {
            if let pageText = document.page(at: index)?.string, !pageText.isEmpty {
                text += "[Page \(index + 1)]\n" + pageText + "\n\n"
            }
            if text.count > AppConfig.maxTextCharacters { break }
        }
        text = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(AppConfig.maxTextCharacters))

        if text.count >= minTextLayer {
            return PreparedPDF(name: name, pageCount: keep, data: nil, text: text, trimmed: keep < total)
        }

        // Scanned: send the pages themselves so Claude can read them, keeping under the upload limit.
        let scannedKeep = min(keep, 30)
        let working = PDFDocument()
        for index in 0..<scannedKeep {
            if let page = document.page(at: index)?.copy() as? PDFPage {
                working.insert(page, at: working.pageCount)
            }
        }
        guard let data = working.dataRepresentation(), data.count <= AppConfig.maxUploadBytes else {
            throw PDFToolsError.tooLarge
        }
        return PreparedPDF(name: name, pageCount: scannedKeep, data: data, text: "", trimmed: scannedKeep < total)
    }
}
