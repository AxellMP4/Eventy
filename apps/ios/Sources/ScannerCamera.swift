import AVFoundation
import SwiftUI
import VisionKit

/// Keep changes from a pinch local to the camera, out of the SwiftUI view tree.
@MainActor final class LensZoom {
    weak var scanner: DataScannerViewController?
    private var initial: Double?
    func change(_ factor: CGFloat) {
        guard let scanner, scanner.isScanning else { return }
        let start = initial ?? scanner.zoomFactor
        initial = start
        let target = max(scanner.minZoomFactor, min(scanner.maxZoomFactor, 6, start * Double(factor)))
        if abs(scanner.zoomFactor - target) > 0.015 { scanner.zoomFactor = target }
    }
    func end() { initial = nil }
}

/// Serialize device configuration away from the screen and camera callbacks.
actor GateTorch {
    static let shared = GateTorch()
    func set(_ on: Bool) -> Bool {
        guard !Task.isCancelled, let device = AVCaptureDevice.default(for: .video),
              device.hasTorch, device.isTorchAvailable else { return false }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            guard !Task.isCancelled else { return false }
            if on { try device.setTorchModeOn(level: 0.65) }
            else { device.torchMode = .off }
            return true
        } catch { return false }
    }
}

enum ScanHint { case ready, multiple, remove }

struct Camera: UIViewControllerRepresentable {
    let read: (String) -> Void
    let failed: () -> Void
    var zoom: LensZoom?
    var batch: (([String]) -> Void)?
    var accepting = true
    var hint: ((ScanHint) -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: zoom == nil,
            isGuidanceEnabled: false,
            isHighlightingEnabled: batch != nil
        )
        let coordinator = context.coordinator
        scanner.delegate = coordinator
        zoom?.scanner = scanner
        coordinator.start = Task { @MainActor [weak scanner, weak coordinator] in
            await Task.yield()
            guard !Task.isCancelled, let scanner, let coordinator, coordinator.active else { return }
            do { try scanner.startScanning() }
            catch { coordinator.owner.failed() }
        }
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.owner = self
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        coordinator.active = false
        coordinator.start?.cancel()
        scanner.delegate = nil
        if let zoom = coordinator.owner.zoom, zoom.scanner === scanner {
            zoom.end()
            zoom.scanner = nil
        }
        if scanner.isScanning { scanner.stopScanning() }
    }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var owner: Camera
        var start: Task<Void, Never>?
        var active = true
        private var last: String?
        private var framing = ScanHint.ready
        private func show(_ state: ScanHint) {
            guard state != framing else {return}
            framing=state
            owner.hint?(state)
        }
        private var previousBatch: [String] = []
        init(_ owner: Camera) { self.owner = owner }

        private func recognize(_ items: [RecognizedItem]) {
            guard active else { return }
            if let batch = owner.batch {
                let codes = items.compactMap { item -> String? in
                    guard case .barcode(let code) = item else { return nil }
                    return code.payloadStringValue
                }
                if previousBatch != codes { previousBatch = codes; batch(codes) }
                return
            }
            // Never infer which ticket to admit when the frame contains several.
            guard items.count == 1, case .barcode(let code) = items[0],
                  let value = code.payloadStringValue else {
                if items.isEmpty { last = nil }
                show(items.count > 1 ? .multiple : .ready)
                return
            }
            show(.remove)
            guard owner.accepting, value != last else { return }
            last = value
            owner.read(value)
        }

        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            recognize(allItems)
        }
        func dataScanner(_ scanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            recognize(allItems)
        }
        func dataScanner(_ scanner: DataScannerViewController, becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            if active { owner.failed() }
        }
    }
}
