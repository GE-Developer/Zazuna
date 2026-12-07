//
//  AuthFieldKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AuthFieldKind: Hashable {
    case name
    case email
    case password
    case newPassword
    case code
    
    var isPassword: Bool {
        self == .password || self == .newPassword
    }
}
