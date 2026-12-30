//
//  ImportFileReader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CryptoKit
import Foundation
import UniformTypeIdentifiers

struct ImportFileReader: Sendable {
    struct PreparedFile: Sendable {
        let file: ImportFile
        let pages: Int
    }
    
    typealias Outcome = Result<PreparedFile, ImportRejectedFile>
    
    private let preparer = ReceiptImagePreparer(maxPixels: 2_000_000, maxSide: 4_096, maxBytes: 480_000)
    
    func files(at urls: [URL], titleFormat: String) -> [Outcome] {
        var outcomes: [Outcome] = []
        var images: [Data] = []
        var imageNames: [String] = []
        
        for url in urls {
            if Task.isCancelled { break }
            let name = url.lastPathComponent
            let isScoped = url.startAccessingSecurityScopedResource()
            defer {
                if isScoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            
            guard let data = Log.imports.attempt("File not opened", { try Data(contentsOf: url, options: .mappedIfSafe) }) else {
                outcomes.append(rejection(of: name))
                continue
            }
            
            let type = UTType(filenameExtension: url.pathExtension.lowercased())
            guard type?.conforms(to: .image) == true else {
                outcomes.append(file(named: name, data: data, type: type).flatMap { prepared($0) })
                continue
            }
            
            if let image = try? preparer.prepare(data) {
                images.append(image)
                imageNames.append(name)
            } else {
                outcomes.append(rejection(of: name))
            }
        }
        
        if !images.isEmpty {
            outcomes.append(album(images, name: imageNames.count == 1 ? imageNames[0] : String(format: titleFormat, imageNames.count)))
        }
        return outcomes
    }
    
    func screenshots(_ photos: [Data?], titleFormat: String) -> [Outcome] {
        let images = photos.compactMap { photo in photo.flatMap { try? preparer.prepare($0) } }
        let missing = photos.count - images.count
        var outcomes: [Outcome] = []
        
        if !images.isEmpty {
            outcomes.append(album(images, name: String(format: titleFormat, images.count)))
        }
        if missing > 0 {
            outcomes.append(rejection(of: String(format: titleFormat, missing)))
        }
        return outcomes
    }
    
    private func file(named name: String, data: Data, type: UTType?) -> Result<ImportFile, ImportRejectedFile> {
        let hash = hex(SHA256.hash(data: data))
        let ext = (name as NSString).pathExtension.lowercased()
        do throws(ImportFileError) {
            if ext == "xlsx" {
                let tables = try ImportXLSXReader().tables(from: data)
                return .success(ImportFile(name: name, kind: .table, hash: hash, content: .tables(tables)))
            }
            if ext == "csv" || ext == "tsv" || type?.conforms(to: .commaSeparatedText) == true || type?.conforms(to: .tabSeparatedText) == true {
                let table = try ImportCSVReader().table(from: data, name: name)
                return .success(ImportFile(name: name, kind: .table, hash: hash, content: .tables([table])))
            }
            if ext == "pdf" || type?.conforms(to: .pdf) == true {
                let pages = try ImportPDFReader().pages(from: data)
                return .success(ImportFile(name: name, kind: .pdf, hash: hash, content: .pdf(pages: pages, data: data)))
            }
            if ext == "xls" || ext == "numbers" {
                throw .unsupported
            }
            guard let text = ImportCSVReader().decode(data), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw .empty }
            return .success(ImportFile(name: name, kind: .text, hash: hash, content: .text(text)))
        } catch {
            return .failure(ImportRejectedFile(name: name, error: error))
        }
    }
    
    private func album(_ images: [Data], name: String) -> Outcome {
        var hasher = SHA256()
        for image in images {
            hasher.update(data: image)
        }
        return prepared(ImportFile(name: name, kind: .images, hash: hex(hasher.finalize()), content: .images(images)))
    }
    
    private func prepared(_ file: ImportFile) -> Outcome {
        let pages = ImportPlanner().parts(of: file, index: 0).reduce(0) { $0 + $1.pages }
        guard pages > 0 else { return .failure(ImportRejectedFile(name: file.name, error: .empty)) }
        return .success(PreparedFile(file: file, pages: pages))
    }
    
    private func rejection(of name: String) -> Outcome {
        .failure(ImportRejectedFile(name: name, error: .unreadable))
    }
    
    private func hex(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}
