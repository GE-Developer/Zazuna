//
//  ImportPDFReader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreGraphics
import ImageIO
import Foundation
import PDFKit

struct ImportPDFReader: Sendable {
    var maxPages = 200
    var minTextLength = 20
    var minReadableShare = 0.7
    var imagePreparer = ReceiptImagePreparer(maxPixels: 2_000_000, maxSide: 4_096, maxBytes: 480_000)
    
    private let renderSide: CGFloat = 1_800
    private let lineTolerance: CGFloat = 2
    
    func pages(from data: Data) throws(ImportFileError) -> [ImportPDFPage] {
        let document = try document(from: data)
        guard document.pageCount > 0 else { throw .empty }
        guard document.pageCount <= maxPages else { throw .tooLarge }
        
        var pages: [ImportPDFPage] = []
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index) else { continue }
            let text = linesInReadingOrder(of: page).joined(separator: "\n")
            let isReadable = text.count >= minTextLength && readableShare(of: text) >= minReadableShare
            pages.append(ImportPDFPage(number: index + 1, text: isReadable ? text : nil))
        }
        guard !pages.isEmpty else { throw .empty }
        return pages
    }
    
    func image(of data: Data, page number: Int) -> Data? {
        guard let document = try? document(from: data), let page = document.page(at: number - 1) else { return nil }
        let bounds = page.bounds(for: .mediaBox)
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        let scale = renderSide / max(bounds.width, bounds.height)
        let width = Int(bounds.width * scale)
        let height = Int(bounds.height * scale)
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -bounds.minX, y: -bounds.minY)
        page.draw(with: .mediaBox, to: context)
        guard let image = context.makeImage() else { return nil }
        
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return try? imagePreparer.prepare(output as Data)
    }
    
    private func document(from data: Data) throws(ImportFileError) -> PDFDocument {
        guard let document = PDFDocument(data: data) else { throw .unreadable }
        if document.isLocked, !document.unlock(withPassword: "") {
            throw .locked
        }
        return document
    }
    
    private func linesInReadingOrder(of page: PDFPage) -> [String] {
        guard let selection = page.selection(for: page.bounds(for: .mediaBox)) else {
            return (page.string ?? "").split(whereSeparator: \.isNewline).map { String($0) }
        }
        let pieces = selection.selectionsByLine().compactMap { line -> (rect: CGRect, text: String)? in
            let text = (line.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? nil : (line.bounds(for: page), text)
        }
        guard !pieces.isEmpty else { return [] }
        
        var rows: [(midY: CGFloat, items: [(x: CGFloat, text: String)])] = []
        for piece in pieces.sorted(by: { $0.rect.midY > $1.rect.midY }) {
            if let last = rows.indices.last, abs(rows[last].midY - piece.rect.midY) <= lineTolerance {
                rows[last].items.append((piece.rect.minX, piece.text))
            } else {
                rows.append((piece.rect.midY, [(piece.rect.minX, piece.text)]))
            }
        }
        return rows.map { row in
            row.items.sorted { $0.x < $1.x }.map(\.text).joined(separator: "\t")
        }
    }
    
    private func readableShare(of text: String) -> Double {
        var good = 0
        var total = 0
        for scalar in text.unicodeScalars where !CharacterSet.whitespacesAndNewlines.contains(scalar) {
            total += 1
            let isPrivate = (0xE000...0xF8FF).contains(scalar.value) || scalar.value == 0xFFFD
            if !isPrivate, CharacterSet.alphanumerics.union(.punctuationCharacters).union(.symbols).contains(scalar) {
                good += 1
            }
        }
        return total == 0 ? 0 : Double(good) / Double(total)
    }
}
