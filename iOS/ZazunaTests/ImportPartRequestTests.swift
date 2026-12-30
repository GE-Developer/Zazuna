//
//  ImportPartRequestTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ImportPartRequestTests {
    private let statement = AIStatement(holder: ["Mikhail Ivanov"], currency: "GEL")
    private let context = AIContext(language: "en", today: "2026-12-09", categories: [AICategory(i: 0, name: "Cafe")])
    private let photo = Data([1, 2, 3])
    
    @Test func theHoldersNameNeverLeavesInAText() throws {
        let file = ImportFile(name: "a.csv", kind: .table, hash: "h", content: .tables([]))
        let request = ImportPartRequest(part: part("1\tMIKHAIL IVANOV\t-5"), file: file, parent: "parent", statement: statement, context: context)
        let body = try request.body(callID: "call")
        let json = try object(body)
        let sent = try #require((json["context"] as? [String: Any])?["statement"] as? [String: Any])
        let input = try #require(json["input"] as? [String: Any])
        
        #expect(sent["holder"] as? [String] == [ImportHolder.placeholder])
        #expect(sent["currency"] as? String == "GEL")
        #expect(input["text"] as? String == "1\t[HOLDER]\t-5")
        #expect(input["images"] == nil)
        #expect(!String(decoding: body, as: UTF8.self).localizedCaseInsensitiveContains("ivanov"))
        #expect(json["call_id"] as? String == "call")
        #expect(json["parent_id"] as? String == "parent")
        #expect(json["pages"] as? Int == 2)
    }
    
    @Test func screenshotsKeepTheNameBecauseThePictureShowsIt() throws {
        let file = ImportFile(name: "Shots", kind: .images, hash: "h", content: .images([Data(), photo]))
        let part = part("", images: [.photo(1), .photo(7)])
        let request = ImportPartRequest(part: part, file: file, parent: "parent", statement: statement, context: context)
        let json = try object(try request.body(callID: "call"))
        let sent = try #require((json["context"] as? [String: Any])?["statement"] as? [String: Any])
        let input = try #require(json["input"] as? [String: Any])
        let images = try #require(input["images"] as? [[String: Any]])
        
        #expect(sent["holder"] as? [String] == statement.holder)
        #expect(images.map { $0["data"] as? String } == [photo.base64EncodedString()])
        #expect(input["text"] == nil)
    }
    
    // MARK: - Helpers
    
    private func part(_ text: String, images: [ImportPart.Image] = []) -> ImportPart {
        ImportPart(id: UUID(), file: 0, pages: 2, text: text, images: images, rows: [1], expected: 1, overlapsPrevious: false, span: 1...1)
    }
    
    private func object(_ body: Data) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }
}
