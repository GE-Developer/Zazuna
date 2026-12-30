//
//  Image + Assistant.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    var chats: Image {
        Image(systemName: "bubble.left.and.bubble.right")
    }
    
    var newChat: Image {
        Image(systemName: "square.and.pencil")
    }
    
    var scrollDown: Image {
        Image(systemName: "arrow.down")
    }
    
    func aiUse(_ use: AIUse) -> Image {
        switch use {
        case .assistant: chats
        case .receipt: camera
        case .imports: importData
        }
    }
}
