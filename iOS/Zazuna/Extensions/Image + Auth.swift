//
//  Image + Auth.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension SystemImage {
    var apple: Image {
        Image(systemName: "apple.logo")
    }
    
    var mail: Image {
        Image(systemName: "envelope")
    }
    
    var password: Image {
        Image(systemName: "key")
    }
    
    var resetPassword: Image {
        Image(systemName: "lock.rotation")
    }
    
    var fieldError: Image {
        Image(systemName: "exclamationmark.circle.fill")
    }
    
    var checkboxOn: Image {
        Image(systemName: "checkmark.circle.fill")
    }
    
    var checkboxOff: Image {
        Image(systemName: "circle")
    }
    
    var sync: Image {
        Image(systemName: "arrow.triangle.2.circlepath")
    }
    
    var account: Image {
        Image(systemName: "person.crop.circle")
    }
    
    var signOut: Image {
        Image(systemName: "rectangle.portrait.and.arrow.right")
    }
    
    func field(_ kind: AuthFieldKind) -> Image {
        switch kind {
        case .name: Image(systemName: "person")
        case .email: mail
        case .password, .newPassword: Image(systemName: "lock")
        case .code: Image(systemName: "number")
        }
    }
    
    func deletionItem(_ id: String) -> Image {
        id == "records" ? Image(systemName: "tray.full") : account
    }
    
    func reveal(_ isRevealed: Bool) -> Image {
        Image(systemName: isRevealed ? "eye.slash" : "eye")
    }
}
