//
//  ReceiptPhoto.swift
//  Zazuna
//
//  Created by GE-Developer
//

import UIKit

struct ReceiptPhoto {
    let image: UIImage
    let thumbnail: UIImage?
    
    private static let thumbnailSize = CGSize(width: 108, height: 144)
    
    init?(data: Data) {
        guard let image = UIImage(data: data) else { return nil }
        self.image = image
        thumbnail = image.preparingThumbnail(of: Self.thumbnailSize)
    }
}
