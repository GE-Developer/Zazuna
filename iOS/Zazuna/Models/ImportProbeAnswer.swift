//
//  ImportProbeAnswer.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ImportProbeAnswer: Decodable, Sendable, Equatable {
    var files: [ImportProbeFile]
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        files = ((try? container.decode([Lossy<ImportProbeFile>].self, forKey: .files)) ?? []).compactMap(\.value)
    }
    
    enum CodingKeys: String, CodingKey {
        case files
    }
}
