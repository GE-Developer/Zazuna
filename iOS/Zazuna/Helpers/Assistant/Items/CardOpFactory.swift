//
//  CardOpFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardOpFactory {
    private let maps: ContextMaps
    
    init(calendar: Calendar, now: Date) {
        maps = AssistantContext.maps(of: AssistantLists(calendar: calendar, now: now))
    }
    
    func search(_ query: SearchQuery) -> AssistantOp? {
        guard
            let categories = indexes(of: query.categoryIDs, in: maps.categories),
            let payments = indexes(of: query.paymentIDs, in: maps.payments)
        else { return nil }
        
        return AssistantOp(
            kind: .search,
            intent: OpIntent(rawValue: query.intent.rawValue) ?? .total,
            kinds: query.kinds,
            categories: categories,
            payments: payments,
            words: query.words,
            except: query.except,
            from: query.from,
            to: query.to,
            span: query.preset == .allTime ? .all : nil,
            compareFrom: query.compareFrom,
            compareTo: query.compareTo,
            minAmount: query.minAmount?.description ?? "",
            maxAmount: query.maxAmount?.description ?? "",
            currency: query.currency,
            toCurrency: query.toCurrency,
            sort: query.sort,
            limit: query.limit,
            skip: query.skip,
            group: query.group
        )
    }
    
    func show(_ card: ShowCard) -> AssistantOp? {
        guard let ref = card.target.map({ index(of: $0) }) ?? 0 else { return nil }
        
        let query = card.query
        return AssistantOp(
            kind: .show,
            type: card.type.rawValue,
            ref: ref,
            kinds: query.kinds,
            from: query.from,
            to: query.to,
            date: query.date,
            days: query.days,
            minAmount: query.minAmount?.amount.description ?? "",
            maxAmount: query.maxAmount?.amount.description ?? "",
            amount: query.amount?.amount.description ?? "",
            currency: (query.amount ?? query.minAmount ?? query.maxAmount)?.code ?? "",
            toCurrency: query.toCurrency,
            sort: query.sort,
            limit: query.limit,
            mode: query.mode,
            period: query.period,
            direction: query.debtKind.map { MoveDirection($0) }
        )
    }
    
    private func index(of target: TargetRef) -> Int? {
        switch target {
        case .payment(let id): index(of: id, in: maps.payments)
        case .plan(let id): index(of: id, in: maps.plans)
        case .goal(let id): index(of: id, in: maps.goals)
        case .debt(let id): index(of: id, in: maps.debts)
        case .asset(let id): index(of: id, in: maps.assets)
        default: nil
        }
    }
    
    private func index(of id: UUID, in map: [Int: UUID]) -> Int? {
        map.first { $0.value == id }?.key
    }
    
    private func indexes(of ids: [UUID], in map: [Int: UUID]) -> [Int]? {
        let indexes = ids.compactMap { index(of: $0, in: map) }
        return indexes.count == ids.count ? indexes : nil
    }
}
