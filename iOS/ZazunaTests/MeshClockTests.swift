//
//  MeshClockTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct MeshClockTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)
    private let first = UUID()
    private let second = UUID()
    
    @Test func timeStandsStillWhilePaused() {
        let clock = MeshClock(now: start)
        let frame = clock.time(at: start)
        
        #expect(clock.time(at: start.addingTimeInterval(1)) == frame)
        #expect(clock.time(at: start.addingTimeInterval(60)) == frame)
    }
    
    @Test func resumeContinuesFromThePausedFrame() {
        let clock = MeshClock(now: start)
        clock.setRunning(true, id: first, at: start)
        let pause = start.addingTimeInterval(10)
        clock.setRunning(false, id: first, at: pause)
        let frame = clock.time(at: pause)
        let resume = start.addingTimeInterval(40)
        clock.setRunning(true, id: first, at: resume)
        
        #expect(clock.time(at: resume) == frame)
        #expect(clock.time(at: resume.addingTimeInterval(1)) == frame + 1)
    }
    
    @Test func overlappingRunnersKeepTheClockRunning() {
        let clock = MeshClock(now: start)
        let frame = clock.time(at: start)
        clock.setRunning(true, id: first, at: start)
        clock.setRunning(true, id: second, at: start.addingTimeInterval(1))
        clock.setRunning(false, id: first, at: start.addingTimeInterval(2))
        
        #expect(clock.time(at: start.addingTimeInterval(5)) == frame + 5)
    }
    
    @Test func lastRunnerOffFreezesThatFrame() {
        let clock = MeshClock(now: start)
        clock.setRunning(true, id: first, at: start)
        clock.setRunning(true, id: second, at: start.addingTimeInterval(1))
        clock.setRunning(false, id: first, at: start.addingTimeInterval(2))
        let stop = start.addingTimeInterval(10)
        let frame = clock.time(at: stop)
        clock.setRunning(false, id: second, at: stop)
        
        #expect(clock.time(at: stop) == frame)
        #expect(clock.time(at: stop.addingTimeInterval(60)) == frame)
    }
    
    @Test func assemblyIsZeroBeforeBegin() {
        let clock = MeshClock(now: start)
        clock.setRunning(true, id: first, at: start)
        
        #expect(clock.assembly(at: start) == 0)
        #expect(clock.assembly(at: start.addingTimeInterval(60)) == 0)
    }
    
    @Test func assemblyCompletesOneDurationAfterBegin() {
        let clock = MeshClock(now: start)
        clock.begin(at: start)
        
        #expect(clock.assembly(at: start) == 0)
        #expect(clock.assembly(at: start.addingTimeInterval(PolyMesh.assemblyDuration)) == 1)
    }
    
    @Test func beginKeepsTheFirstStart() {
        let clock = MeshClock(now: start)
        clock.begin(at: start)
        let later = start.addingTimeInterval(30)
        clock.begin(at: later)
        
        #expect(clock.assembly(at: later) == 1)
    }
    
    @Test func lateBeginStillBuildsUpOnce() {
        let clock = MeshClock(now: start)
        clock.setRunning(true, id: first, at: start)
        let late = start.addingTimeInterval(60)
        clock.begin(at: late)
        
        #expect(clock.assembly(at: late) == 0)
        #expect(clock.assembly(at: late.addingTimeInterval(PolyMesh.assemblyDuration)) == 1)
    }
}
