//
//  Sleeper.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

typealias Sleeper = @Sendable (Duration) async throws -> Void
