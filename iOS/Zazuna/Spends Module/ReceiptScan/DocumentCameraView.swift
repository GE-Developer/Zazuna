//
//  DocumentCameraView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import VisionKit

struct DocumentCameraView: UIViewControllerRepresentable {
    let maxPages: Int
    let finish: @MainActor ([Data]) -> Void
    
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }
    
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(maxPages: maxPages, finish: finish)
    }
    
    @MainActor
    final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        private let maxPages: Int
        private let finish: @MainActor ([Data]) -> Void
        private let quality: CGFloat = 0.9
        
        init(maxPages: Int, finish: @escaping @MainActor ([Data]) -> Void) {
            self.maxPages = maxPages
            self.finish = finish
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let images = (0..<min(scan.pageCount, maxPages)).map { scan.imageOfPage(at: $0) }
            let quality = quality
            let finish = finish
            Task {
                let pages = await OffMain.run {
                    images.compactMap { $0.jpegData(compressionQuality: quality) }
                }
                finish(pages)
            }
        }
        
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            finish([])
        }
        
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: any Error) {
            finish([])
        }
    }
}
