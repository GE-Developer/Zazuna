//
//  AppearanceTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AppearanceTests {
    @Test func phoneMeshKeepsDesignedGrid() {
        let faces = PolyMesh(width: 390, height: 844, time: 1234).faces
        let points = faces.flatMap(\.points)
        
        #expect(faces.count == 90)
        #expect(points.allSatisfy { (-0.0001...1.0001).contains($0.x) && (-0.0001...1.0001).contains($0.y) })
        #expect(faces.allSatisfy { (0...2).contains($0.tone) && (0...1.2).contains($0.opacity) })
    }
    
    @Test func gridFollowsSize() {
        #expect(PolyMesh(width: 158, height: 158, field: .widget, time: 0).faces.count == 18)
        #expect(PolyMesh(width: 338, height: 158, field: .widget, time: 0).faces.count == 30)
        #expect(PolyMesh(width: 1024, height: 1366, time: 0).faces.count == 2 * 14 * 15)
    }
    
    @Test func meshIsStableAndMoves() {
        let mesh = { PolyMesh(width: 390, height: 844, time: $0) }
        #expect(mesh(5) == mesh(5))
        #expect(mesh(5) != mesh(6))
    }
    
    @Test func meshAssemblesFromTopRight() {
        let mesh = { PolyMesh(width: 390, height: 844, time: 0, assembly: $0) }
        let middle = mesh(0.3).faces
        
        #expect(mesh(0).faces.allSatisfy { $0.opacity == 0 })
        #expect(mesh(1) == PolyMesh(width: 390, height: 844, time: 0))
        
        let topRight = middle.filter { face in face.points.allSatisfy { $0.x > 0.6 && $0.y < 0.3 } }
        let bottomLeft = middle.filter { face in face.points.allSatisfy { $0.x < 0.4 && $0.y > 0.7 } }
        #expect(topRight.allSatisfy { $0.opacity > 0 })
        #expect(bottomLeft.allSatisfy { $0.opacity == 0 })
    }
    
    @Test func widgetFieldIsSofterAndHasNoBottomBand() {
        #expect(PolyField.widget.intensity(x: 0.5, y: 0.95) < 0.05)
        #expect(PolyField.widget.intensity(x: 1, y: 0) <= 0.6)
        #expect(PolyField.screen.intensity(x: 0.5, y: 0.95) > 0.5)
        #expect(PolyField.paywall.intensity(x: 0.5, y: 0.17) > PolyField.paywall.intensity(x: 1, y: 0.17))
    }
    
    @Test func unknownAccentFallsBackToHamster() throws {
        #expect(AccentColor(storedValue: "orange") == .hamster)
        #expect(AccentColor(storedValue: nil) == .hamster)
        #expect(AccentColor(storedValue: "teal") == .teal)
        #expect(AccentColor.allCases.first == .hamster)
        
        let decoded = try JSONDecoder().decode([AccentColor].self, from: Data(#"["orange","blue"]"#.utf8))
        #expect(decoded == [.hamster, .blue])
    }
}
