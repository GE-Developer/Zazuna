//
//  Gate.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class Gate {
    private var isReached = false
    private var isOpen = false
    
    func pass() async {
        isReached = true
        await until { isOpen }
    }
    
    func waitUntilReached() async {
        await until { isReached }
    }
    
    func open() {
        isOpen = true
    }
}
