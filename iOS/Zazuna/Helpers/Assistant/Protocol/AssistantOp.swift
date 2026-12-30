//
//  AssistantOp.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantOp: Sendable, Equatable {
    var kind: OpKind
    var intent: OpIntent = .none
    var type = ""
    var action: ActKind?
    var ref = 0
    var refs: [Int] = []
    var pick: PickKind = .none
    var all = false
    var kinds: [CategoryKind] = []
    var categories: [Int] = []
    var payments: [Int] = []
    var words: [String] = []
    var except = false
    var from = ""
    var to = ""
    var span: OpSpan?
    var compareFrom = ""
    var compareTo = ""
    var date = ""
    var month = ""
    var days = 0
    var minAmount = ""
    var maxAmount = ""
    var amount = ""
    var currency = ""
    var toCurrency = ""
    var sort: SearchSort?
    var limit = 0
    var skip = 0
    var group: SearchGrouping = .none
    var mode: CostMode?
    var period: CostPeriod?
    var screen: AssistantScreen?
    var setting: SettingKey?
    var value = ""
    var direction: MoveDirection?
    var clear: [DraftField] = []
    var replace = false
    var records: [DraftFields] = []
    var fields: DraftFields?
    
    var showType: ShowType? {
        ShowType(rawValue: type)
    }
    
    var targetType: TargetType? {
        TargetType(rawValue: type)
    }
}

extension AssistantOp: Codable {
    private enum CodingKeys: String, CodingKey {
        case kind = "op"
        case intent
        case type
        case action
        case ref
        case refs
        case pick
        case all
        case kinds
        case categories
        case payments
        case words
        case except
        case from
        case to
        case span
        case compareFrom = "compare_from"
        case compareTo = "compare_to"
        case date
        case month
        case days
        case minAmount = "min_amount"
        case maxAmount = "max_amount"
        case amount
        case currency
        case toCurrency = "to_currency"
        case sort
        case limit
        case skip
        case group
        case mode
        case period
        case screen
        case setting
        case value
        case direction
        case clear
        case replace
        case records
        case fields
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decode(OpKind.self, forKey: .kind)
        intent = (try? container.decodeIfPresent(OpIntent.self, forKey: .intent)) ?? .none
        type = (try? container.decodeIfPresent(String.self, forKey: .type)) ?? ""
        action = try? container.decodeIfPresent(ActKind.self, forKey: .action)
        ref = (try? container.decodeIfPresent(Int.self, forKey: .ref)) ?? 0
        refs = (try? container.decodeIfPresent([Int].self, forKey: .refs)) ?? []
        pick = (try? container.decodeIfPresent(PickKind.self, forKey: .pick)) ?? .none
        all = (try? container.decodeIfPresent(Bool.self, forKey: .all)) ?? false
        kinds = ((try? container.decodeIfPresent([Lossy<KindCode>].self, forKey: .kinds)) ?? []).compactMap { $0.value?.kind }
        categories = (try? container.decodeIfPresent([Int].self, forKey: .categories)) ?? []
        payments = (try? container.decodeIfPresent([Int].self, forKey: .payments)) ?? []
        words = (try? container.decodeIfPresent([String].self, forKey: .words)) ?? []
        except = (try? container.decodeIfPresent(Bool.self, forKey: .except)) ?? false
        from = (try? container.decodeIfPresent(String.self, forKey: .from)) ?? ""
        to = (try? container.decodeIfPresent(String.self, forKey: .to)) ?? ""
        span = try? container.decodeIfPresent(OpSpan.self, forKey: .span)
        compareFrom = (try? container.decodeIfPresent(String.self, forKey: .compareFrom)) ?? ""
        compareTo = (try? container.decodeIfPresent(String.self, forKey: .compareTo)) ?? ""
        date = (try? container.decodeIfPresent(String.self, forKey: .date)) ?? ""
        month = (try? container.decodeIfPresent(String.self, forKey: .month)) ?? ""
        days = (try? container.decodeIfPresent(Int.self, forKey: .days)) ?? 0
        minAmount = (try? container.decodeIfPresent(String.self, forKey: .minAmount)) ?? ""
        maxAmount = (try? container.decodeIfPresent(String.self, forKey: .maxAmount)) ?? ""
        amount = (try? container.decodeIfPresent(String.self, forKey: .amount)) ?? ""
        currency = (try? container.decodeIfPresent(String.self, forKey: .currency)) ?? ""
        toCurrency = (try? container.decodeIfPresent(String.self, forKey: .toCurrency)) ?? ""
        sort = try? container.decodeIfPresent(SearchSort.self, forKey: .sort)
        limit = (try? container.decodeIfPresent(Int.self, forKey: .limit)) ?? 0
        skip = (try? container.decodeIfPresent(Int.self, forKey: .skip)) ?? 0
        group = (try? container.decodeIfPresent(SearchGrouping.self, forKey: .group)) ?? .none
        mode = (try? container.decodeIfPresent(String.self, forKey: .mode)).flatMap { Self.costMode(from: $0) }
        period = try? container.decodeIfPresent(CostPeriod.self, forKey: .period)
        screen = try? container.decodeIfPresent(AssistantScreen.self, forKey: .screen)
        setting = try? container.decodeIfPresent(SettingKey.self, forKey: .setting)
        value = (try? container.decodeIfPresent(String.self, forKey: .value)) ?? ""
        direction = try? container.decodeIfPresent(MoveDirection.self, forKey: .direction)
        clear = ((try? container.decodeIfPresent([Lossy<DraftField>].self, forKey: .clear)) ?? []).compactMap(\.value)
        replace = (try? container.decodeIfPresent(Bool.self, forKey: .replace)) ?? false
        records = ((try? container.decodeIfPresent([Lossy<DraftFields>].self, forKey: .records)) ?? []).compactMap(\.value)
        fields = try? container.decodeIfPresent(DraftFields.self, forKey: .fields)
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(kind, forKey: .kind)
        try container.encode(intent, forKey: .intent)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(action, forKey: .action)
        try container.encode(ref, forKey: .ref)
        try container.encode(refs, forKey: .refs)
        try container.encode(pick, forKey: .pick)
        try container.encode(all, forKey: .all)
        try container.encode(kinds.map { KindCode($0) }, forKey: .kinds)
        try container.encode(categories, forKey: .categories)
        try container.encode(payments, forKey: .payments)
        try container.encode(words, forKey: .words)
        try container.encode(except, forKey: .except)
        try container.encode(from, forKey: .from)
        try container.encode(to, forKey: .to)
        try container.encodeIfPresent(span, forKey: .span)
        try container.encode(compareFrom, forKey: .compareFrom)
        try container.encode(compareTo, forKey: .compareTo)
        try container.encode(date, forKey: .date)
        try container.encode(month, forKey: .month)
        try container.encode(days, forKey: .days)
        try container.encode(minAmount, forKey: .minAmount)
        try container.encode(maxAmount, forKey: .maxAmount)
        try container.encode(amount, forKey: .amount)
        try container.encode(currency, forKey: .currency)
        try container.encode(toCurrency, forKey: .toCurrency)
        try container.encodeIfPresent(sort, forKey: .sort)
        try container.encode(limit, forKey: .limit)
        try container.encode(skip, forKey: .skip)
        try container.encode(group, forKey: .group)
        try container.encodeIfPresent(mode.map { Self.code(of: $0) }, forKey: .mode)
        try container.encodeIfPresent(period, forKey: .period)
        try container.encodeIfPresent(screen, forKey: .screen)
        try container.encodeIfPresent(setting, forKey: .setting)
        try container.encode(value, forKey: .value)
        try container.encodeIfPresent(direction, forKey: .direction)
        try container.encode(clear, forKey: .clear)
        try container.encode(replace, forKey: .replace)
        try container.encode(records, forKey: .records)
        try container.encodeIfPresent(fields, forKey: .fields)
    }
    
    static func code(of mode: CostMode) -> String {
        switch mode {
        case .timeAdjusted: "average"
        case .stillToPay: "left"
        case .billedSoFar: "paid"
        }
    }
    
    private static func costMode(from code: String) -> CostMode? {
        switch code {
        case "average": .timeAdjusted
        case "left": .stillToPay
        case "paid": .billedSoFar
        default: nil
        }
    }
}
