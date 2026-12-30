//
//  CheckboxToggleStyle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Metrics.spaceXS) {
            Button {
                configuration.isOn.toggle()
            } label: {
                (configuration.isOn ? Image.system.checkboxOn : Image.system.checkboxOff)
                    .font(.title2)
                    .foregroundStyle(configuration.isOn ? Color.zazuna.accent : Color.zazuna.tertiaryText)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.pressable)
            .pointerHighlight(.circle)
            
            configuration.label
                .font(.footnote)
                .foregroundStyle(Color.zazuna.secondaryText)
                .tint(Color.zazuna.accent)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) {
                configuration.label
            }
        }
    }
}

extension ToggleStyle where Self == CheckboxToggleStyle {
    static var checkCircle: CheckboxToggleStyle {
        CheckboxToggleStyle()
    }
}
