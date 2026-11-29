//
//  WidgetMessage.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum WidgetMessage {
    case locked
    case empty
    
    var url: URL? {
        switch self {
        case .locked: DeepLink.premium.url
        case .empty: nil
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .locked: L10n("Widget.Locked.title")
        case .empty: L10n("Widget.Empty.title")
        }
    }
    
    @MainActor
    var message: String {
        switch self {
        case .locked: L10n("Widget.Locked.message")
        case .empty: L10n("Widget.Empty.message")
        }
    }
}
