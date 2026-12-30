//
//  ServiceCatalog.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ServiceCatalog {
    let services: [ServicePreset]
    
    static let shared = ServiceCatalog()
    
    private let spellings: [String: Spelling]
    private let bases: [String: Int]
    
    init(url: URL? = Bundle.main.url(forResource: "Services", withExtension: "json")) {
        services = url
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([ServicePreset].self, from: $0) } ?? []
        let known = services.enumerated().flatMap { index, service in
            [service.name, service.localName].compactMap(\.self).map { (ServiceName($0).key, Spelling(index: index, name: $0)) }
                + (service.aliases ?? []).map { (ServiceName($0).key, Spelling(index: index, name: service.name)) }
        }
        spellings = Dictionary(known) { first, _ in first }
        bases = Dictionary(services.enumerated().map { (ServiceName($1.name).baseKey, $0) }) { first, _ in first }
    }
    
    func service(named text: String) -> ServicePreset? {
        guard let index = index(of: text) else { return nil }
        
        var service = services[index]
        service.name = spellings[ServiceName(text).key]?.name ?? text
        return service
    }
    
    func service(named text: String, for kind: PaymentKind) -> ServicePreset? {
        service(named: text).flatMap { isPaid($0, as: kind) ? $0 : nil }
    }
    
    func isSame(_ first: String, _ second: String, for kind: PaymentKind) -> Bool {
        guard let spelling = spellings[ServiceName(first).key], isPaid(services[spelling.index], as: kind) else { return false }
        return spelling.index == spellings[ServiceName(second).key]?.index
    }
    
    func icon(for text: String, among found: [IconSuggestion]) -> PaymentIcon? {
        guard let bundleID = service(named: text)?.bundleID else { return nil }
        return found.first { $0.bundleID == bundleID }?.icon
    }
    
    private func isPaid(_ service: ServicePreset, as kind: PaymentKind) -> Bool {
        kind == .subscription || service.category == .home
    }
    
    private func index(of text: String) -> Int? {
        let name = ServiceName(text)
        return spellings[name.key]?.index ?? spellings[name.baseKey]?.index ?? bases[name.baseKey]
    }
}

private struct Spelling {
    let index: Int
    let name: String
}
