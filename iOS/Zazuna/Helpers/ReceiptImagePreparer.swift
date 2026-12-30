//
//  ReceiptImagePreparer.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ReceiptImageError: Error, Sendable {
    case unreadable
    case tooLarge
}

struct ReceiptImagePreparer: Sendable {
    let maxPixels: Double
    let maxSide: Int
    let maxBytes: Int
    
    static let receipt = ReceiptImagePreparer(maxPixels: 2_000_000, maxSide: 4_096, maxBytes: 1_400_000)
    
    private let qualities: [Double] = [0.75, 0.6, 0.45]
    private let shrinkSteps = 3
    private let shrinkFactor = 0.8
    
    init(maxPixels: Double, maxSide: Int, maxBytes: Int) {
        self.maxPixels = maxPixels
        self.maxSide = maxSide
        self.maxBytes = maxBytes
    }
    
    func prepare(_ data: Data) throws(ReceiptImageError) -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else {
            throw .unreadable
        }
        let size = pixelSize(of: source)
        var side = targetSide(width: size.width, height: size.height)
        
        for _ in 0...shrinkSteps {
            guard let image = thumbnail(source, maxSide: side) else { throw .unreadable }
            for quality in qualities {
                if let jpeg = encode(image, quality: quality), jpeg.count <= maxBytes {
                    return jpeg
                }
            }
            side = max(Int(Double(side) * shrinkFactor), 1)
        }
        throw .tooLarge
    }
    
    func targetSide(width: Int, height: Int) -> Int {
        guard width > 0, height > 0 else { return maxSide }
        let scale = min(1, (maxPixels / (Double(width) * Double(height))).squareRoot())
        let side = (Double(max(width, height)) * scale).rounded(.down)
        return min(maxSide, max(1, Int(side)))
    }
    
    private func pixelSize(of source: CGImageSource) -> (width: Int, height: Int) {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
        return (width, height)
    }
    
    private func thumbnail(_ source: CGImageSource, maxSide: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSide
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
    
    private func encode(_ image: CGImage, quality: Double) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}
