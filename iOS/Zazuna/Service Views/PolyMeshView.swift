//
//  PolyMeshView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PolyMeshView: View {
    @Environment(\.colorScheme) private var colorScheme
    
    let colors: [Color]
    var field = PolyField.screen
    let time: TimeInterval
    var assembly = 1.0
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension PolyMeshView {
    private var content: some View {
        Canvas { [colors, field, time, assembly, strength] context, size in
            guard !colors.isEmpty else { return }
            let mesh = PolyMesh(width: size.width, height: size.height, field: field, time: time, assembly: assembly)
            
            for face in mesh.faces {
                let path = Path { path in
                    path.addLines(face.points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) })
                    path.closeSubpath()
                }
                let fill = Color.zazuna.facet(
                    colors[face.tone % colors.count],
                    shade: face.shade,
                    opacity: min(face.opacity * strength, 1)
                )
                
                context.fill(path, with: .color(fill))
                context.stroke(path, with: .color(fill), lineWidth: 0.5)
            }
        }
    }
}

// MARK: - Logic
extension PolyMeshView {
    private var strength: Double {
        colorScheme == .dark ? 0.44 : 0.46
    }
}
