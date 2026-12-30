//
//  DraftFields.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct DraftFields: Sendable, Equatable {
    var type: DraftType = .spend
    var title = ""
    var note = ""
    var amount = ""
    var saved = ""
    var currency = ""
    var date = ""
    var endDate = ""
    var deadline = ""
    var dueDate = ""
    var cycle = ""
    var category = 0
    var code = ""
    var goal = 0
    var asset = 0
    var debt = 0
    var direction = ""
    var reminder = ""
    var unsure: Set<DraftField> = []
}

extension DraftFields: Codable {
    private typealias CodingKeys = DraftField
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let typeCode = (try? container.decodeIfPresent(String.self, forKey: .type)) ?? ""
        guard let type = typeCode.isEmpty ? DraftType.spend : DraftType(rawValue: typeCode), type != .balance else {
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: typeCode)
        }
        self.type = type
        title = (try? container.decodeIfPresent(String.self, forKey: .title)) ?? ""
        note = (try? container.decodeIfPresent(String.self, forKey: .note)) ?? ""
        amount = (try? container.decodeIfPresent(String.self, forKey: .amount)) ?? ""
        saved = (try? container.decodeIfPresent(String.self, forKey: .saved)) ?? ""
        currency = (try? container.decodeIfPresent(String.self, forKey: .currency)) ?? ""
        date = (try? container.decodeIfPresent(String.self, forKey: .date)) ?? ""
        endDate = (try? container.decodeIfPresent(String.self, forKey: .endDate)) ?? ""
        deadline = (try? container.decodeIfPresent(String.self, forKey: .deadline)) ?? ""
        dueDate = (try? container.decodeIfPresent(String.self, forKey: .dueDate)) ?? ""
        cycle = (try? container.decodeIfPresent(String.self, forKey: .cycle)) ?? ""
        category = (try? container.decodeIfPresent(Int.self, forKey: .category)) ?? 0
        code = (try? container.decodeIfPresent(String.self, forKey: .code)) ?? ""
        goal = (try? container.decodeIfPresent(Int.self, forKey: .goal)) ?? 0
        asset = (try? container.decodeIfPresent(Int.self, forKey: .asset)) ?? 0
        debt = (try? container.decodeIfPresent(Int.self, forKey: .debt)) ?? 0
        direction = (try? container.decodeIfPresent(String.self, forKey: .direction)) ?? ""
        reminder = (try? container.decodeIfPresent(String.self, forKey: .reminder)) ?? ""
        unsure = Set(((try? container.decodeIfPresent([String].self, forKey: .unsure)) ?? []).compactMap { DraftField(rawValue: $0) })
    }
}
