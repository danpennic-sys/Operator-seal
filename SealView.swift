import Foundation
import PhotosUI
import SwiftUI
import UIKit

// PHPicker representable for selecting a single image.
struct PHPickerProvider: UIViewControllerRepresentable {
    @Binding var uiImage: UIImage?
    @Binding var isPresented: Bool
    var filter: PHPickerFilter = .images

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = filter
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        init(_ parent: PHPickerProvider) { self.parent = parent }
        var parent: PHPickerProvider

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.isPresented = false
            picker.dismiss(animated: true)
            for result in results {
                result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                    guard let image = object as? UIImage else { return }
                    DispatchQueue.main.async {
                        self?.parent.uiImage = image
                    }
                }
            }
        }
    }
}

// Proof first, then input. Layout only; state and actions live in
// SealViewModel, pieces in ProofCard / SealComposer / KeyStatusBadge.
struct SealView: View {
    @StateObject private var viewModel = SealViewModel()
    @State private var isShowingPicker = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppConstants.Spacing.lg) {
                header
                ProofCard(
                    isExample: viewModel.isExample,
                    previewText: viewModel.previewText,
                    result: viewModel.result,
                    shareURL: viewModel.shareURL,
                    onVerify: viewModel.verifyDisplayed
                )
                if let errorMessage = viewModel.errorMessage {
                    errorBanner(errorMessage)
                }
                SealComposer(
                    noteText: $viewModel.noteText,
                    selectedImage: $viewModel.selectedImage,
                    canSeal: viewModel.canSeal,
                    onPickPhoto: { isShowingPicker = true },
                    onSeal: viewModel.seal
                )
            }
            .padding()
        }
        .sheet(isPresented: $isShowingPicker) {
            PHPickerProvider(uiImage: $viewModel.selectedImage,
                            isPresented: $isShowingPicker)
        }
        .onAppear {
            viewModel.ensureKey()
            viewModel.updateShareFileIfNeeded()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AppConstants.Spacing.xs) {
            Text("OPERATOR SEAL")
                .font(AppConstants.Typography.title)
            Text("Proof, not promise.")
                .font(AppConstants.Typography.subheadline)
                .foregroundStyle(.secondary)
            KeyStatusBadge(keyFingerprint: viewModel.keyFingerprint)
        }
    }

    // Renders above the composer whether or not any record exists.
    private func errorBanner(_ message: String) -> some View {
        Text(message)
            .font(AppConstants.Typography.subheadline)
            .foregroundStyle(.red)
            .cardStyle(tint: .red)
    }
}
