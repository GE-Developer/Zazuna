//
//  ImportZipReader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Compression
import Foundation

struct ImportZipReader: Sendable {
    struct Entry: Sendable, Equatable {
        let method: UInt16
        let compressedSize: Int
        let size: Int
        let offset: Int
    }
    
    let entries: [String: Entry]
    
    private let data: Data
    
    private static let localHeaderSignature: UInt32 = 0x04034b50
    private static let centralHeaderSignature: UInt32 = 0x02014b50
    private static let endRecordSignature: UInt32 = 0x06054b50
    private static let localHeaderSize = 30
    private static let centralHeaderSize = 46
    private static let endRecordSize = 22
    private static let maxArchiveCommentSize = 65_535
    private static let maxEntrySize = 200_000_000
    private static let storedMethod: UInt16 = 0
    private static let deflatedMethod: UInt16 = 8
    private static let encryptedFlag: UInt16 = 0x1
    
    init(data: Data) throws(ImportFileError) {
        self.data = data
        entries = try Self.centralDirectory(of: data)
    }
    
    func contents(of name: String) throws(ImportFileError) -> Data {
        guard let entry = entries[name] else { throw .unreadable }
        guard entry.size <= Self.maxEntrySize else { throw .tooLarge }
        
        let header = entry.offset
        guard header + Self.localHeaderSize <= data.count, Self.uint32(data, header) == Self.localHeaderSignature else { throw .unreadable }
        let nameLength = Int(Self.uint16(data, header + 26))
        let extraLength = Int(Self.uint16(data, header + 28))
        let start = header + Self.localHeaderSize + nameLength + extraLength
        guard start + entry.compressedSize <= data.count else { throw .unreadable }
        let packed = data.subdata(in: (data.startIndex + start)..<(data.startIndex + start + entry.compressedSize))
        
        switch entry.method {
        case Self.storedMethod:
            return packed
        case Self.deflatedMethod:
            return try inflate(packed, size: entry.size)
        default:
            throw .unsupported
        }
    }
    
    private func inflate(_ packed: Data, size: Int) throws(ImportFileError) -> Data {
        guard size > 0 else { return Data() }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { (target: UnsafeMutableRawBufferPointer) -> Int in
            packed.withUnsafeBytes { (source: UnsafeRawBufferPointer) -> Int in
                guard let destination = target.bindMemory(to: UInt8.self).baseAddress,
                      let origin = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(destination, size, origin, packed.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw .unreadable }
        return output
    }
    
    private static func centralDirectory(of data: Data) throws(ImportFileError) -> [String: Entry] {
        let end = try endRecordPosition(in: data)
        let count = Int(uint16(data, end + 10))
        let directoryOffset = Int(uint32(data, end + 16))
        let isZip64 = count == 0xFFFF || directoryOffset == 0xFFFF_FFFF
        guard !isZip64 else { throw .unsupported }
        
        var entries: [String: Entry] = [:]
        var cursor = directoryOffset
        for _ in 0..<count {
            guard cursor + centralHeaderSize <= data.count, uint32(data, cursor) == centralHeaderSignature else { throw .unreadable }
            let flags = uint16(data, cursor + 8)
            let method = uint16(data, cursor + 10)
            let compressed = Int(uint32(data, cursor + 20))
            let size = Int(uint32(data, cursor + 24))
            let nameLength = Int(uint16(data, cursor + 28))
            let extraLength = Int(uint16(data, cursor + 30))
            let commentLength = Int(uint16(data, cursor + 32))
            let offset = Int(uint32(data, cursor + 42))
            guard cursor + centralHeaderSize + nameLength <= data.count else { throw .unreadable }
            guard flags & encryptedFlag == 0 else { throw .locked }
            
            let nameStart = data.startIndex + cursor + centralHeaderSize
            let nameData = data.subdata(in: nameStart..<(nameStart + nameLength))
            let name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            entries[name] = Entry(method: method, compressedSize: compressed, size: size, offset: offset)
            cursor += centralHeaderSize + nameLength + extraLength + commentLength
        }
        return entries
    }
    
    private static func endRecordPosition(in data: Data) throws(ImportFileError) -> Int {
        guard data.count >= endRecordSize else { throw .unreadable }
        let lowest = max(0, data.count - endRecordSize - maxArchiveCommentSize)
        var position = data.count - endRecordSize
        while position >= lowest {
            if uint32(data, position) == endRecordSignature {
                return position
            }
            position -= 1
        }
        throw .unreadable
    }
    
    private static func uint16(_ data: Data, _ offset: Int) -> UInt16 {
        let index = data.startIndex + offset
        return UInt16(data[index]) | UInt16(data[index + 1]) << 8
    }
    
    private static func uint32(_ data: Data, _ offset: Int) -> UInt32 {
        let index = data.startIndex + offset
        return UInt32(data[index]) | UInt32(data[index + 1]) << 8 | UInt32(data[index + 2]) << 16 | UInt32(data[index + 3]) << 24
    }
}
