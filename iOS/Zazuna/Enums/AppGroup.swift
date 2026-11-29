//
//  AppGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AppGroup {
    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }
    
    static let id = "group.com.ge-developer.zazuna"
}
