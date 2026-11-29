//
//  WebsiteParser.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WebsiteParser {
    func url(from text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = text.contains("://") ? text : "https://\(text)"
        
        guard
            let url = URL(string: address, encodingInvalidCharacters: false),
            ["http", "https"].contains(url.scheme?.lowercased()),
            let host = url.host(),
            host.contains("."),
            !host.hasPrefix("."),
            !host.hasSuffix(".")
        else { return nil }
        
        return url
    }
}
