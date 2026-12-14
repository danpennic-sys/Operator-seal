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
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color(uiColor: .systemGroupedBackground))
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("OPERATOR SEAL")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                        .tracking(1.4)
                    Text("Proof, not promise.")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.8)
                }
                Spacer()
                keyBadge
            }
        }
        .padding(.top, 8)
    }

    private var keyBadge: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(viewModel.keyFingerprint == nil ? Color.secondary : Color.green)
                .frame(width: 7, height: 7)
            if let keyFingerprint = viewModel.keyFingerprint {
                Text(keyFingerprint)
                    .font(.caption.monospaced())
                    .fontWeight(.semibold)
            } else {
                Text("KEY PENDING")
                    .font(.caption)
                    .fontWeight(.semibold)
            }
        }
        .foregroundColor(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.regularMaterial)
        .clipShape(Capsule())
    }

    // Renders above the composer whether or not any record exists.
    private func errorBanner(_ message: String) -> some View {
        Text(message)
            .font(.subheadline)
            .foregroundColor(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color.red.opacity(0.1))
            .cornerRadius(10)
    }

}
