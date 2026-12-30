//
//  ImportProbeFile.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ImportProbeFile: Decodable, Sendable, Equatable {
    var file: Int
    var verdict: String
    var reason = ""
    var statement = AIStatement()
    
    var hasMovements: Bool {
        verdict == "transactions" || verdict == "subscriptions"
    }
    
    enum CodingKeys: String, CodingKey {
        case file
        case verdict
        case reason
        case holder
        case accounts
        case currency
        case from
        case to
        case dateOrder = "date_order"
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        file = try container.decode(Int.self, forKey: .file)
        verdict = (try? container.decode(String.self, forKey: .verdict)) ?? "none"
        reason = (try? container.decodeIfPresent(String.self, forKey: .reason)) ?? ""
        statement = AIStatement(
            holder: (try? container.decodeIfPresent([String].self, forKey: .holder)) ?? [],
            accounts: (try? container.decodeIfPresent([String].self, forKey: .accounts)) ?? [],
            currency: (try? container.decodeIfPresent(String.self, forKey: .currency)) ?? "",
            from: (try? container.decodeIfPresent(String.self, forKey: .from)) ?? "",
            to: (try? container.decodeIfPresent(String.self, forKey: .to)) ?? "",
            dateOrder: (try? container.decodeIfPresent(String.self, forKey: .dateOrder)) ?? ""
        )
    }
}
