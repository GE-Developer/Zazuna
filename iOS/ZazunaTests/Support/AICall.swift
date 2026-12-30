//
//  AICall.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

struct AICall: Equatable, Sendable {
    let body: Data
    let task: String
    let id: String?
    let parentID: String?
    let text: String
    let overview: String?
    
    var isQuota: Bool {
        task == "quota"
    }
    
    init?(_ body: Data) {
        guard let json = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any], let task = json["task"] as? String else { return nil }
        self.body = body
        self.task = task
        id = json["call_id"] as? String
        parentID = json["parent_id"] as? String
        let input = json["input"] as? [String: Any]
        text = input?["text"] as? String ?? ""
        overview = input?["overview"] as? String
    }
    
    func isPart(named name: String) -> Bool {
        task == AITask.importPart.rawValue && text.contains(name)
    }
}
