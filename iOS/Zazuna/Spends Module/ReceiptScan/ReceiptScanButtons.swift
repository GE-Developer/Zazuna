//
//  ReceiptScanButtons.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ReceiptScanButtons: View {
    let vm: ReceiptScanViewModel
    var isFooterShown = false
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ReceiptScanButtons {
    private var content: some View {
        VStack(spacing: Metrics.spaceS) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Metrics.spaceS) { buttons }
                VStack(spacing: Metrics.spaceS) { buttons }
            }
            
            if isFooterShown, !vm.isReading, let footer = vm.footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    
    @ViewBuilder
    private var buttons: some View {
        if vm.isReading {
            reading
        } else if vm.isPaywalled {
            capsuleButton(image: Image.system.lock, tint: Color.zazuna.secondaryText) { vm.openPaywall() }
                .accessibilityHint(vm.lockedHint)
        } else {
            capsuleButton(image: vm.canUseCamera ? Image.system.camera : Image.system.photos, tint: Color.zazuna.accent) {
                vm.canUseCamera ? vm.chooseCamera() : vm.choosePhotos()
            }
            
            if vm.canUseCamera {
                photosButton
            }
        }
    }
    
    private func capsuleButton(image: Image, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Metrics.spaceS) {
                image
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(vm.title)
                    .foregroundStyle(Color.zazuna.accent)
            }
            .font(.subheadline.weight(.semibold))
            .chipShape()
            .background(Color.zazuna.groupBackground, in: .capsule)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.capsule)
    }
    
    private var photosButton: some View {
        Button(action: { vm.choosePhotos() }) {
            Image.system.photos
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.zazuna.accent)
                .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
                .background(Color.zazuna.groupBackground, in: .circle)
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.circle)
        .accessibilityLabel(vm.photosTitle)
    }
    
    private var reading: some View {
        HStack(spacing: Metrics.spaceS) {
            HStack(spacing: Metrics.spaceS) {
                ProgressView()
                Text(vm.readingTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .contentTransition(.opacity)
            }
            .chipShape()
            .background(Color.zazuna.groupBackground, in: .capsule)
            .accessibilityElement(children: .combine)
            
            Button(vm.runner.cancelTitle, action: { vm.cancel() })
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderless)
                .frame(minWidth: Metrics.hitTarget, minHeight: Metrics.hitTarget)
                .contentShape(.rect)
        }
    }
}
