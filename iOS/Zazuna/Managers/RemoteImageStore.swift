//
//  RemoteImageStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreGraphics
import CryptoKit
import Foundation
import ImageIO

@MainActor
final class RemoteImageStore {
    private var loading: [String: Task<LoadedImage?, Never>] = [:]
    private var generation = 0
    
    static let shared = RemoteImageStore()
    
    private let memory = NSCache<NSString, CGImage>()
    private let folder: URL
    
    init(folder: URL = (AppGroup.folder ?? .applicationSupportDirectory).appending(path: "Icons")) {
        self.folder = folder
        memory.countLimit = 300
    }
    
    func cachedImage(for url: String) -> CGImage? {
        memory.object(forKey: url as NSString)
    }
    
    func image(for url: String) async -> CGImage? {
        if let cached = cachedImage(for: url) { return cached }
        
        let task = loading[url] ?? startLoading(url)
        let loaded = await task.value
        loading[url] = nil
        
        if let image = loaded?.image {
            memory.setObject(image, forKey: url as NSString)
        }
        
        return loaded?.image
    }
    
    func removeAll() {
        generation += 1
        loading.values.forEach { $0.cancel() }
        loading = [:]
        memory.removeAllObjects()
        try? FileManager.default.removeItem(at: folder)
    }
    
    func saveMissing(_ urls: Set<String>) async -> Bool {
        let generation = self.generation
        var hasNew = false
        
        for url in urls where !FileManager.default.fileExists(atPath: fileURL(for: url).path(percentEncoded: false)) {
            guard generation == self.generation else { return false }
            hasNew = await image(for: url) != nil || hasNew
        }
        
        return hasNew
    }
    
    func restoreSaved(_ urls: Set<String>) {
        for url in urls where cachedImage(for: url) == nil {
            let saved = (try? Data(contentsOf: fileURL(for: url))).flatMap { Self.decode($0) }
            
            if let saved {
                memory.setObject(saved.image, forKey: url as NSString)
            }
        }
    }
    
    private func startLoading(_ url: String) -> Task<LoadedImage?, Never> {
        let file = fileURL(for: url)
        let task = Task.detached(priority: .userInitiated) { await Self.load(url, file: file) }
        loading[url] = task
        return task
    }
    
    private func fileURL(for url: String) -> URL {
        let name = SHA256.hash(data: Data(url.utf8)).map { String(format: "%02x", $0) }.joined()
        return folder.appending(path: name)
    }
    
    nonisolated private static func load(_ url: String, file: URL) async -> LoadedImage? {
        if let saved = (try? Data(contentsOf: file)).flatMap({ decode($0) }) { return saved }
        
        guard
            let address = URL(string: url),
            let (data, response) = try? await URLSession.shared.data(from: address),
            (response as? HTTPURLResponse)?.statusCode == 200,
            let image = decode(data),
            !Task.isCancelled
        else { return nil }
        
        try? FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: file, options: .atomic)
        return image
    }
    
    nonisolated private static func decode(_ data: Data) -> LoadedImage? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 256
        ] as CFDictionary
        
        guard
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { return nil }
        
        return LoadedImage(image: image)
    }
}

private struct LoadedImage: @unchecked Sendable {
    let image: CGImage
}
