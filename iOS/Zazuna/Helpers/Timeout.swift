//
//  Timeout.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum Timeout {
    struct Expired: Error {}
    
    static func run<Value: Sendable>(
        after duration: Duration,
        operation: @escaping @Sendable () async throws -> Value
    ) async throws -> Value {
        let race = TimeoutRace<Value>()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                race.start(continuation, duration: duration, operation: operation)
            }
        } onCancel: {
            race.finish(.failure(CancellationError()))
        }
    }
}

private final class TimeoutRace<Value: Sendable>: @unchecked Sendable {
    private var continuation: CheckedContinuation<Value, any Error>?
    private var result: Result<Value, any Error>?
    private var tasks: [Task<Void, Never>] = []
    
    private let lock = NSLock()
    
    func start(
        _ continuation: CheckedContinuation<Value, any Error>,
        duration: Duration,
        operation: @escaping @Sendable () async throws -> Value
    ) {
        let early = lock.withLock { () -> Result<Value, any Error>? in
            if let result { return result }
            self.continuation = continuation
            return nil
        }
        if let early {
            continuation.resume(with: early)
            return
        }
        let work = Task {
            do {
                self.finish(.success(try await operation()))
            } catch {
                self.finish(.failure(error))
            }
        }
        let timer = Task {
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled else { return }
            self.finish(.failure(Timeout.Expired()))
        }
        let isFinished = lock.withLock { () -> Bool in
            tasks = [work, timer]
            return result != nil
        }
        if isFinished {
            work.cancel()
            timer.cancel()
        }
    }
    
    func finish(_ result: Result<Value, any Error>) {
        let (continuation, tasks) = lock.withLock { () -> (CheckedContinuation<Value, any Error>?, [Task<Void, Never>]) in
            guard self.result == nil else { return (nil, []) }
            self.result = result
            let continuation = self.continuation
            self.continuation = nil
            return (continuation, self.tasks)
        }
        continuation?.resume(with: result)
        tasks.forEach { $0.cancel() }
    }
}
