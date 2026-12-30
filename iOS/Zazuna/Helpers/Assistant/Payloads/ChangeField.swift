//
//  ChangeField.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ChangeField: RawRepresentable, Codable, Sendable, Equatable {
    case record(DraftField)
    case setting(SettingKey)
    
    var rawValue: String {
        switch self {
        case .record(let field): field.rawValue
        case .setting(let key): key.rawValue
        }
    }
    
    init?(rawValue: String) {
        if let field = DraftField(rawValue: rawValue) {
            self = .record(field)
        } else if let key = SettingKey(rawValue: rawValue) {
            self = .setting(key)
        } else {
            return nil
        }
    }
}
