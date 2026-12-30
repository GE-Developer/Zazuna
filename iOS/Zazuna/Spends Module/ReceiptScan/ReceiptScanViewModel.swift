//
//  ReceiptScanViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AVFoundation
import Foundation
import VisionKit

@MainActor
@Observable
final class ReceiptScanViewModel {
    var isShowingCamera = false
    var isShowingPhotos = false
    var isShowingPhoto = false
    var isPreparing = false
    
    var isReading: Bool {
        runner.isReading
    }
    
    var isShown: Bool {
        runner.isShown
    }
    
    var isPaywalled: Bool {
        runner.isPaywalled
    }
    
    var footer: String? {
        runner.footer
    }
    
    var readingTitle: String {
        runner.readingTitle
    }
    
    private(set) var photo: ReceiptPhoto?
    private(set) var isRefund = false
    
    private var categories: [Int: UUID] = [:]
    private var pendingPhoto: ReceiptPhoto?
    private var isClosed = false
    
    let runner = AIRunner<ReceiptScan>(task: .receipt)
    let title = L10n("Receipt.scan")
    let photosTitle = L10n("Receipt.photos")
    let lockedHint = L10n("PaymentDetail.reminder.locked")
    let photoTitle = L10n("Receipt.check.photo")
    let refundTitle = L10n("Receipt.refund.title")
    let refundMessage = L10n("Receipt.refund.message")
    let refundAction = L10n("Receipt.refund.action")
    let titles = CommonTitles()
    let canUseCamera = VNDocumentCameraViewController.isSupported
    let maxPages = 3
    
    private let ai = AIManager.shared
    private let preparer = ReceiptImagePreparer.receipt
    private let totalImageBytes = 3_900_000
    private let apply: (ReceiptScan, [Int: UUID]) -> Void
    
    init(apply: @escaping (ReceiptScan, [Int: UUID]) -> Void) {
        self.apply = apply
        runner.onResult = { [weak self] scan in
            self?.handle(scan)
        }
    }
    
    func chooseCamera() {
        guard runner.canStart(afterConsent: { [weak self] in self?.chooseCamera() }) else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted: cameraDenied()
        default: isShowingCamera = true
        }
    }
    
    func choosePhotos() {
        guard runner.canStart(afterConsent: { [weak self] in self?.choosePhotos() }) else { return }
        isShowingPhotos = true
    }
    
    func openPaywall() {
        runner.openPaywall()
    }
    
    func photoFailed() {
        runner.alert = AITask.receipt.tooLargeAlert
    }
    
    func scan(_ pages: [Data]) {
        let pages = Array(pages.prefix(maxPages))
        guard !pages.isEmpty, !runner.isReading, !isClosed else { return }
        
        let source = ai.receiptContext()
        let pageBytes = min(preparer.maxBytes, totalImageBytes / pages.count)
        let preparer = ReceiptImagePreparer(maxPixels: preparer.maxPixels, maxSide: preparer.maxSide, maxBytes: pageBytes)
        categories = source.categories
        
        pendingPhoto = nil
        isRefund = false
        runner.start { [weak self] run in
            guard let self else { return }
            let prepared: (images: [AIImage], photo: ReceiptPhoto?)
            do {
                prepared = try await Self.prepare(pages, with: preparer)
            } catch {
                guard runner.isCurrent(run) else { return }
                runner.finish()
                if !(error is CancellationError) {
                    photoFailed()
                }
                return
            }
            guard runner.isCurrent(run) else { return }
            pendingPhoto = prepared.photo
            
            let request = AIRequest(
                v: AIClient.protocolVersion,
                task: AITask.receipt.rawValue,
                callID: UUID().uuidString.lowercased(),
                context: source.context,
                input: AIInput(images: prepared.images)
            )
            await runner.send(request, run: run)
        }
    }
    
    func cancel() {
        runner.cancel()
    }
    
    func stop() {
        guard !isShowingCamera, !isShowingPhotos else { return }
        isClosed = true
        if runner.isReading {
            runner.cancel()
        }
    }
    
    func resume() {
        isClosed = false
    }
    
    private func cameraDenied() {
        runner.alert = AIAlert(title: L10n("Receipt.camera.title"), message: L10n("Receipt.camera.message"), action: .settings, feedback: .warning)
    }
    
    private func handle(_ scan: ReceiptScan) {
        if scan.isReceipt {
            isRefund = scan.isRefund
            photo = pendingPhoto
            pendingPhoto = nil
            apply(scan, categories)
        } else {
            isRefund = false
            let reason = scan.reason.isEmpty ? L10n("Receipt.none.message") : scan.reason
            runner.alert = AIAlert(title: L10n("AI.none.title"), message: reason, action: .none, feedback: .warning)
        }
    }
    
    nonisolated private static func prepare(_ pages: [Data], with preparer: ReceiptImagePreparer) async throws -> (images: [AIImage], photo: ReceiptPhoto?) {
        try await OffMain.run {
            let jpegs = try pages.map { try preparer.prepare($0) }
            let images = jpegs.map { AIImage(mime: "image/jpeg", data: $0.base64EncodedString()) }
            return (images, jpegs.first.flatMap { ReceiptPhoto(data: $0) })
        }
    }
}
