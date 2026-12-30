//
//  ReceiptScanModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import PhotosUI
import SwiftUI

struct ReceiptScanModifier: ViewModifier {
    @Bindable var vm: ReceiptScanViewModel
    
    @State private var photo: PhotosPickerItem?
    
    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: $vm.isShowingCamera) { camera }
            .photosPicker(isPresented: $vm.isShowingPhotos, selection: $photo, matching: .images, preferredItemEncoding: .compatible)
            .onChange(of: photo) { loadPhoto() }
            .sheet(isPresented: $vm.isShowingPhoto) { scannedPhoto }
            .aiAlerts(vm.runner)
    }
}

// MARK: - Builder
extension ReceiptScanModifier {
    @ViewBuilder
    private var scannedPhoto: some View {
        if let photo = vm.photo {
            SheetStack {
                ScrollView {
                    Image(uiImage: photo.image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(vm.photoTitle)
                }
                .navigationTitle(vm.photoTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        CloseButton(title: vm.titles.close)
                    }
                }
            }
        }
    }
    
    private var camera: some View {
        DocumentCameraView(maxPages: vm.maxPages) { pages in
            vm.isShowingCamera = false
            vm.scan(pages)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Logic
extension ReceiptScanModifier {
    private func loadPhoto() {
        guard let item = photo else { return }
        photo = nil
        vm.isPreparing = true
        Task {
            defer { vm.isPreparing = false }
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    vm.photoFailed()
                    return
                }
                vm.scan([data])
            } catch {
                vm.photoFailed()
            }
        }
    }
}

extension View {
    func receiptScan(_ vm: ReceiptScanViewModel?) -> some View {
        modifier(OptionalReceiptScanModifier(vm: vm))
    }
}

private struct OptionalReceiptScanModifier: ViewModifier {
    let vm: ReceiptScanViewModel?
    
    func body(content: Content) -> some View {
        if let vm {
            content.modifier(ReceiptScanModifier(vm: vm))
        } else {
            content
        }
    }
}
