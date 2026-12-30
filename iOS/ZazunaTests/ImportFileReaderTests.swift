//
//  ImportFileReaderTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

struct ImportFileReaderTests {
    private let titleFormat = "Shots (%lld)"
    private let garbage = Data("not an image".utf8)
    
    @Test func photosThatFailBecomeOneRejectedRow() throws {
        let photo = try image()
        let result = split(ImportFileReader().screenshots([photo, nil, garbage, photo, nil], titleFormat: titleFormat))
        
        #expect(result.files.map(\.file.name) == [String(format: titleFormat, 2)])
        #expect(result.files.map(\.file.kind) == [.images])
        #expect(result.files.map(\.pages) == [2])
        #expect(result.rejected.map(\.name) == [String(format: titleFormat, 3)])
        #expect(result.rejected.map(\.error) == [.unreadable])
    }
    
    @Test func nothingIsRejectedWhenEveryPhotoIsRead() throws {
        let result = split(ImportFileReader().screenshots([try image()], titleFormat: titleFormat))
        
        #expect(result.files.map(\.file.name) == [String(format: titleFormat, 1)])
        #expect(result.rejected.isEmpty)
    }
    
    @Test func photosThatAllFailLeaveOnlyTheRejectedRow() {
        let result = split(ImportFileReader().screenshots([nil, nil], titleFormat: titleFormat))
        
        #expect(result.files.isEmpty)
        #expect(result.rejected.map(\.name) == [String(format: titleFormat, 2)])
        #expect(result.rejected.map(\.error) == [.unreadable])
    }
    
    @Test func brokenImageFilesAreRejectedByNameAndTheRestIsRead() throws {
        let folder = try TestPlace.folder()
        let urls = ["broken.png", "photo.jpg", "table.csv", "gone.pdf"].map { folder.appending(path: $0) }
        try garbage.write(to: urls[0])
        try image().write(to: urls[1])
        try Data("Date,Amount\n2026-12-01,-3.50\n".utf8).write(to: urls[2])
        
        let result = split(ImportFileReader().files(at: urls, titleFormat: titleFormat))
        
        #expect(result.files.map(\.file.name) == ["table.csv", "photo.jpg"])
        #expect(result.files.map(\.file.kind) == [.table, .images])
        #expect(result.rejected.map(\.name) == ["broken.png", "gone.pdf"])
        #expect(result.rejected.allSatisfy { $0.error == .unreadable })
    }
    
    @Test func severalImageFilesAreNamedLikeScreenshots() throws {
        let folder = try TestPlace.folder()
        let urls = ["first.jpg", "second.jpg"].map { folder.appending(path: $0) }
        try urls.forEach { try image().write(to: $0) }
        
        let result = split(ImportFileReader().files(at: urls, titleFormat: titleFormat))
        
        #expect(result.files.map(\.file.name) == [String(format: titleFormat, 2)])
        #expect(result.files.map(\.pages) == [2])
    }
    
    // MARK: - Helpers
    
    private func split(_ outcomes: [ImportFileReader.Outcome]) -> (files: [ImportFileReader.PreparedFile], rejected: [ImportRejectedFile]) {
        outcomes.reduce(into: ([], [])) { result, outcome in
            switch outcome {
            case .success(let file): result.0.append(file)
            case .failure(let rejection): result.1.append(rejection)
            }
        }
    }
    
    private func image() throws -> Data {
        let context = try #require(CGContext(
            data: nil,
            width: 40,
            height: 60,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let picture = try #require(context.makeImage())
        let output = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, picture, nil)
        #expect(CGImageDestinationFinalize(destination))
        return output as Data
    }
}
