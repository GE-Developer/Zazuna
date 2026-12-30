//
//  ImportPartRequest.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportPartRequest: Sendable {
    let part: ImportPart
    
    private let file: ImportFile
    private let parent: String
    private let context: AIContext
    private let names: [String]
    
    init(part: ImportPart, file: ImportFile, parent: String, statement: AIStatement, context: AIContext) {
        self.part = part
        self.file = file
        self.parent = parent
        names = statement.holder
        
        var shown = statement
        if file.kind != .images, !names.isEmpty {
            shown.holder = [ImportHolder.placeholder]
        }
        var partContext = AIContext(language: context.language, today: context.today, categories: context.categories)
        partContext.statement = shown
        self.context = partContext
    }
    
    static func image(_ image: ImportPart.Image, of file: ImportFile) -> AIImage? {
        let data: Data? = switch (image, file.content) {
        case (.photo(let index), .images(let photos)):
            photos.indices.contains(index) ? photos[index] : nil
        case (.pdfPage(let number), .pdf(_, let document)):
            ImportPDFReader().image(of: document, page: number)
        default:
            nil
        }
        return data.map { AIImage(mime: "image/jpeg", data: $0.base64EncodedString()) }
    }
    
    func body(callID: String) throws -> Data {
        let images = part.images.compactMap { Self.image($0, of: file) }
        let text = file.kind == .images ? part.text : ImportHolder.replace(names, in: part.text)
        let request = AIRequest(
            v: AIClient.protocolVersion,
            task: AITask.importPart.rawValue,
            callID: callID,
            parentID: parent,
            pages: part.pages,
            context: context,
            input: AIInput(images: images.isEmpty ? nil : images, text: text.isEmpty ? nil : text)
        )
        return try AIClient.encode(request)
    }
}
