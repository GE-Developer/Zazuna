//
//  MoveSettlerTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct MoveSettlerTests {
    @Test func settlingWithoutMovesKeepsTheRevision() async {
        let settler = MoveSettler(settleTime: .zero)
        await settler.settle()
        
        #expect(settler.revision == 0)
    }
    
    @Test func settlingAfterMovesCatchesUp() async {
        let settler = MoveSettler(settleTime: .zero)
        settler.moved()
        settler.moved()
        
        #expect(settler.revision == 0)
        
        await settler.settle()
        
        #expect(settler.revision == 2)
    }
    
    @Test func cancelledSettleKeepsTheOldRevision() async {
        let settler = MoveSettler(settleTime: .seconds(60))
        settler.moved()
        let task = Task { await settler.settle() }
        task.cancel()
        await task.value
        
        #expect(settler.revision == 0)
    }
}
