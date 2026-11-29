//
//  ModelVersion.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ModelVersion: Int, CaseIterable {
    case v1 = 1
    
    var name: String {
        self == .v1 ? Self.modelName : "\(Self.modelName) \(rawValue)"
    }
    
    var checksum: String {
        switch self {
        case .v1: "mlSdk6pI8VfWtJDnhFS9oCyfo1LMVUn+WZ8NvZCoVJI="
        }
    }
    
    static let modelName = "ZazunaContainer"
    static let current = allCases[allCases.count - 1]
}
