//
//  TrendsRangeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct TrendsRangeTests {
    private let current = CashflowCalculator(calendar: Fixture.calendar).number(of: Fixture.day("2026-11-27"))
    
    @Test func rangeNeverRunsBackwardsOrBeyondTwoYears() {
        let vm = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: nil, isPremium: true)
        
        vm.first = current - 40
        #expect(vm.span == MonthSpan(first: current - 40, last: current - 17))
        
        vm.last = current
        #expect(vm.span == MonthSpan(first: current - 23, last: current))
        
        vm.first = current
        #expect(vm.span == MonthSpan(first: current, last: current))
        
        vm.first = current - 3
        vm.last = current - 5
        #expect(vm.span == MonthSpan(first: current - 5, last: current - 5))
    }
    
    @Test func presetIsShownAsChosen() {
        let vm = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: nil, isPremium: true)
        
        vm.select(.lastYear)
        #expect(vm.isSelected(.lastYear))
        #expect(!vm.isSelected(.yearToDate))
        #expect(vm.premiumHint == nil)
        #expect(vm.months.last == current)
    }
    
    @Test func monthsReachTheStartOfTheHistoryAndNeverTheFuture() {
        let long = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: current - 60, isPremium: true)
        let short = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: nil, isPremium: true)
        
        #expect(long.months.first == current - 60)
        #expect(long.months.last == current)
        #expect(short.months.first == current - 48)
        #expect(short.months.last == current)
        #expect(Set(long.months).count == long.months.count)
    }
    
    @Test func presetsComeOutWhole() {
        let vm = TrendsRangeViewModel(span: MonthSpan(first: current - 23, last: current), current: current, historyFirst: nil, isPremium: true)
        
        vm.select(.lastYear)
        #expect(vm.span == TrendsPreset.lastYear.span(current: current))
        
        vm.select(.yearToDate)
        #expect(vm.span == TrendsPreset.yearToDate.span(current: current))
        
        vm.first = current
        vm.last = current
        vm.select(.lastYear)
        #expect(vm.span == TrendsPreset.lastYear.span(current: current))
    }
    
    @Test func freeSheetLocksPresetsAndMonthsBeforeTheBorder() {
        let free = MonthSpan(first: current - 5, last: current)
        let vm = TrendsRangeViewModel(span: free, current: current, historyFirst: nil, isPremium: false)
        
        #expect(vm.isLocked(.lastYear))
        #expect(vm.isLocked(.yearToDate))
        #expect(vm.isLocked(month: current - 6))
        #expect(!vm.isLocked(month: current - 5))
        
        vm.select(.lastYear)
        #expect(vm.paywall == .trends)
        #expect(vm.span == free)
        
        vm.paywall = nil
        vm.first = current - 8
        #expect(vm.paywall == .trends)
        #expect(vm.span == free)
        
        vm.paywall = nil
        vm.last = current - 9
        #expect(vm.paywall == .trends)
        #expect(vm.span == MonthSpan(first: current - 5, last: current - 5))
    }
}
