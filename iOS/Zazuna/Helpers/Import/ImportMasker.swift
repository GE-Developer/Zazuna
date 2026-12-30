//
//  ImportMasker.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportMasker: Sendable {
    private enum Rule {
        case card
        case iban
        case account
        case phone
    }
    
    private static let rules: [(Rule, NSRegularExpression)] = [
        (.iban, "\\b[A-Z]{2}[0-9]{2}(?:[A-Z0-9]{11,30}|(?: [A-Z0-9]{4}){2,7}(?: [A-Z0-9]{1,4})?)\\b"),
        (.card, "(?<![0-9.,])(?:[0-9]{4}[ -]){3}[0-9]{1,7}(?![0-9]|[.,][0-9])"),
        (.account, "(?<![0-9.,])[0-9]{13,34}(?![0-9]|[.,][0-9])"),
        (.phone, "(?<![0-9A-Za-z])\\+[0-9][0-9 ()-]{7,16}[0-9](?![0-9]|[.,][0-9])")
    ].compactMap { rule, pattern in
        (try? NSRegularExpression(pattern: pattern)).map { (rule, $0) }
    }
    private static let visibleCharacters = 4
    private static let unixMillisecondsFrom2000To2100 = 946_684_800_000...4_102_444_800_000
    private static let dateTimeFieldWidths = [4, 2, 2, 2, 2, 2]
    
    func mask(_ text: String) -> String {
        guard text.contains(where: \.isNumber) else { return text }
        var result = text
        for (rule, regex) in Self.rules {
            let matches = regex.matches(in: result, range: NSRange(result.startIndex..., in: result))
            for match in matches.reversed() {
                guard let range = Range(match.range, in: result) else { continue }
                let characters = String(result[range]).filter { $0.isLetter || $0.isNumber }
                guard shouldHide(characters, rule: rule) else { continue }
                result.replaceSubrange(range, with: hide(characters))
            }
        }
        return result
    }
    
    static func isTimestamp(_ digits: String) -> Bool {
        isUnixMilliseconds(digits) || isCompactDateTime(digits)
    }
    
    static func passesLuhn(_ digits: String) -> Bool {
        let values = digits.compactMap(\.wholeNumberValue)
        guard values.count == digits.count, values.count >= 12 else { return false }
        var sum = 0
        for (offset, value) in values.reversed().enumerated() {
            if offset % 2 == 1 {
                let doubled = value * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += value
            }
        }
        return sum % 10 == 0
    }
    
    static func isIBAN(_ text: String) -> Bool {
        let value = text.uppercased()
        guard (15...34).contains(value.count) else { return false }
        let rearranged = value.dropFirst(4) + value.prefix(4)
        var remainder = 0
        for character in rearranged {
            let number: Int
            if let digit = character.wholeNumberValue, character.isASCII {
                number = digit
            } else if let ascii = character.asciiValue, (65...90).contains(ascii) {
                number = Int(ascii) - 55
            } else {
                return false
            }
            for digit in String(number) {
                remainder = (remainder * 10 + (digit.wholeNumberValue ?? 0)) % 97
            }
        }
        return remainder == 1
    }
    
    private func shouldHide(_ characters: String, rule: Rule) -> Bool {
        switch rule {
        case .iban: return Self.isIBAN(characters)
        case .card: return (13...19).contains(characters.count) && Self.passesLuhn(characters)
        case .account: return !Self.isTimestamp(characters) && (characters.count >= 16 || Self.passesLuhn(characters))
        case .phone: return characters.count >= 9
        }
    }
    
    private func hide(_ characters: String) -> String {
        "••" + String(characters.suffix(Self.visibleCharacters))
    }
    
    private static func isUnixMilliseconds(_ digits: String) -> Bool {
        guard digits.count == 13, let value = Int(digits) else { return false }
        return unixMillisecondsFrom2000To2100.contains(value)
    }
    
    private static func isCompactDateTime(_ digits: String) -> Bool {
        guard digits.count == 14 || digits.count == 12 else { return false }
        let parts = dateTimeFieldWidths.reduce(into: (values: [Int](), rest: Substring(digits))) { state, size in
            guard state.rest.count >= size else { return }
            state.values.append(Int(state.rest.prefix(size)) ?? -1)
            state.rest = state.rest.dropFirst(size)
        }.values
        guard parts.count >= 5 else { return false }
        return (1990...2100).contains(parts[0]) && (1...12).contains(parts[1]) && (1...31).contains(parts[2])
            && (0...23).contains(parts[3]) && (0...59).contains(parts[4]) && (parts.count < 6 || (0...59).contains(parts[5]))
    }
}
