//
//  DocumentScannerView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import VisionKit
import UIKit

// MARK: - VisionKit Camera Document Scanner

struct DocumentScannerView: UIViewControllerRepresentable {
    let onScanComplete: (Data, Int) -> Void
    let onCancel: () -> Void
    let onError: (Error) -> Void

    static var isSupportedOnDevice: Bool {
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
            let pdfData = Self.makePDFData(from: scan)
            parent.onScanComplete(pdfData, pageCount)
        }

        private static func makePDFData(from scan: VNDocumentCameraScan) -> Data {
            let renderer = UIGraphicsPDFRenderer()
            return renderer.pdfData { context in
                for pageIndex in 0..<scan.pageCount {
                    let image = scan.imageOfPage(at: pageIndex)
                    let bounds = CGRect(origin: .zero, size: image.size)
                    context.beginPage(withBounds: bounds, pageInfo: [:])
                    image.draw(in: bounds)
                }
            }
        }
    }
}

// MARK: - Interactive Finger / Apple Pencil Signature Pad

struct SignaturePadView: View {
    @Binding var strokes: [[CGPoint]]
    @State private var currentStroke: [CGPoint] = []

    var isEmpty: Bool {
        strokes.isEmpty && currentStroke.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(GateGuideTheme.subtleBorder, lineWidth: 1.5)
                    )

                if isEmpty {
                    Text("Sign here with finger or Apple Pencil")
                        .font(.footnote)
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                }

                // Baseline guide
                VStack {
                    Spacer()
                    Rectangle()
                        .fill(GateGuideTheme.subtleBorder)
                        .frame(height: 1)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 28)
                }

                Canvas { context, _ in
                    for stroke in strokes + [currentStroke] {
                        guard stroke.count > 1 else { continue }
                        var path = Path()
                        path.addLines(stroke)
                        context.stroke(
                            path,
                            with: .color(GateGuideTheme.inkPrimary),
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                        )
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            currentStroke.append(value.location)
                        }
                        .onEnded { _ in
                            if !currentStroke.isEmpty {
                                strokes.append(currentStroke)
                                currentStroke = []
                            }
                        }
                )
            }
            .frame(height: 140)
            .accessibilityLabel("Signature pad")

            HStack {
                Text("Required for official DOT attestation")
                    .font(.caption)
                    .foregroundStyle(GateGuideTheme.inkSecondary)
                Spacer()
                if !isEmpty {
                    Button("Clear Signature", role: .destructive) {
                        strokes.removeAll()
                        currentStroke.removeAll()
                    }
                    .font(.caption.weight(.semibold))
                }
            }
        }
    }

    /// Renders the vector strokes into a transparent PNG image for embedding into the PDF.
    static func renderSignatureImage(strokes: [[CGPoint]], canvasSize: CGSize = CGSize(width: 340, height: 140)) -> UIImage? {
        guard !strokes.isEmpty else { return nil }
        let renderer = UIGraphicsImageRenderer(size: canvasSize)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setLineWidth(2.5)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)

            for stroke in strokes where stroke.count > 1 {
                cg.beginPath()
                cg.move(to: stroke[0])
                for pt in stroke.dropFirst() {
                    cg.addLine(to: pt)
                }
                cg.strokePath()
            }
        }
    }
}
