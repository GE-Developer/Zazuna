//
//  AuthValidator.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AuthValidator {
    static let minPasswordLength = 8
    static let codeLength = 6
    static let maxNameLength = 30
    static let maxNameScalars = 50
    
    static func normalizedEmail(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
    
    static func isValidEmail(_ value: String) -> Bool {
        let email = normalizedEmail(value)
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !email.contains(" ") else { return false }
        let local = parts[0]
        let domain = parts[1]
        let labels = domain.split(separator: ".", omittingEmptySubsequences: false)
        return !local.isEmpty
            && labels.count >= 2
            && labels.allSatisfy { !$0.isEmpty }
            && (labels.last?.count ?? 0) >= 2
    }
    
    static func isValidPassword(_ value: String) -> Bool {
        value.count >= minPasswordLength
    }
    
    static func normalizedCode(_ value: String) -> String {
        String(value.filter(\.isASCII).filter(\.isNumber).prefix(codeLength))
    }
    
    static func isValidCode(_ value: String) -> Bool {
        normalizedCode(value).count == codeLength
    }
    
    static func clampedName(_ value: String) -> String {
        var name = String(value.prefix(maxNameLength))
        while name.unicodeScalars.count > maxNameScalars {
            name.removeLast()
        }
        return name
    }
    
    static func normalizedName(_ value: String) -> String {
        clampedName(value.split(whereSeparator: \.isWhitespace).joined(separator: " "))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
