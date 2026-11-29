//
//  CSVFile.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreTransferable
import Foundation

struct CSVFile: Transferable {
    let name: String
    let text: String
    
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { file in
            Data(file.text.utf8)
        }
        .suggestedFileName { $0.name }
    }
}
