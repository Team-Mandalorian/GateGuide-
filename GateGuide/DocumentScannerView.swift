//
//  DocumentScannerView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import VisionKit
import UIKit

struct DocumentScannerView: UIViewControllerRepresentable {
    let onScanComplete: (Data, Int) -> Void
    let onCancel: () -> Void
    let onError: (Error) -> Void

    static var isAvailable: Bool {
        VNDocumentCameraViewController.isSupported
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private let parent: DocumentScannerView

        init(parent: DocumentScannerView) {
            self.parent = parent
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.onCancel()
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            parent.onError(error)
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            let pageCount = scan.pageCount
            guard pageCount > 0 else {
                parent.onCancel()
                return
            }

            // Render all scanned pages into a single multi-page PDF document
            let pdfData = Self.makePDFData(from: scan)
            parent.onScanComplete(pdfData, pageCount)
        }

        private static func makePDFData(from scan: VNDocumentCameraScan) -> Data {
            let renderer = UIGraphicsPDFRenderer()
            return renderer.pdfData { context in
                for pageIndex in 0..<scan.pageCount {
                    let image = scan.imageOfPage(at: pageIndex)
                    let pageBounds = CGRect(origin: .zero, size: image.size)
                    context.beginPage(withBounds: pageBounds, pageInfo: [:])
                    image.draw(in: pageBounds)
                }
            }
        }
    }
}
