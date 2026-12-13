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
    @State private var errorMessage: String?
    @FocusState private var isComposerFocused: Bool

    // The record shown on the proof card, and its real verification result.
    @State private var displayedJSON: String = SealedRecord.exampleJSON
    @State private var isExample: Bool = true
    @State private var result: VerificationResult = SealedRecord.verify(json: SealedRecord.exampleJSON)
    @State private var shareURL: URL?

    @State private var keyFingerprint: String?

    private var canSeal: Bool {
        !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedImage != nil
    }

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
                .fill(keyFingerprint == nil ? Color.secondary : Color.green)
                .frame(width: 7, height: 7)
            if let keyFingerprint = keyFingerprint {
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

    // MARK: - Proof card

    private var proofCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Label(isExample ? "Example record" : "Latest seal", systemImage: "checkmark.seal.fill")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                    .labelStyle(.titleAndIcon)
                Spacer()
                Text("OFFLINE")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.secondary.opacity(0.12))
                    .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(previewText)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .lineLimit(3)
                    .frame(minHeight: 30, alignment: .leading)

                HStack(spacing: 8) {
                    Image(systemName: result.verdict == .pass ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(verdictColor)
                    Text(result.verdict.rawValue)
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundColor(verdictColor)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text("Ed25519 · SHA-256")
                    .font(.subheadline)
                    .fontWeight(.medium)
                if !result.fingerprint.isEmpty {
                    Text("Record key  \(result.fingerprint)…")
                        .font(.caption.monospaced())
                        .foregroundColor(.secondary)
                }
            }

            HStack(spacing: 12) {
                Button("Verify this") {
                    result = SealedRecord.verify(json: displayedJSON)
                }
                .buttonStyle(.bordered)
                if let shareURL = shareURL {
                    ShareLink(item: shareURL) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.secondary.opacity(0.14), lineWidth: 1)
        )
        .cornerRadius(18)
        .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
    }

    private var verdictColor: Color {
        switch result.verdict {
        case .pass:
            return .green
        case .fail:
            return .red
        case .indeterminate:
            return .orange
        }
    }

    private var previewText: String {
        if !result.notePreview.isEmpty {
            return result.notePreview
        }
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

    // MARK: - Composer

    private var composer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("CREATE A SEAL")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.secondary)
                .tracking(1)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $noteText)
                    .focused($isComposerFocused)
                    .frame(minHeight: 120)
                    .padding(10)
                    .scrollContentBackground(.hidden)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isComposerFocused ? Color.accentColor : Color.secondary.opacity(0.18), lineWidth: 1)
                    )
                if noteText.isEmpty {
                    Text("Add a note, a location, or a work record...")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 18)
                        .allowsHitTesting(false)
                }
            }

            HStack(alignment: .center, spacing: 10) {
                if let image = selectedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 56, height: 56)
                        .cornerRadius(8)
                }
                Button {
                    isShowingPicker = true
                } label: {
                    Label(selectedImage == nil ? "Add photo" : "Change photo", systemImage: "photo")
                }
                .buttonStyle(.bordered)
                if selectedImage != nil {
                    Button {
                        selectedImage = nil
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }
                Spacer()
            }

            Button {
                isComposerFocused = false
                sealRecord()
            } label: {
                HStack {
                    Image(systemName: "seal.fill")
                    Text("SEAL RECORD")
                        .fontWeight(.bold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.primary)
            .disabled(!canSeal)
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.secondary.opacity(0.14), lineWidth: 1)
        )
    }

    // MARK: - Sealing

    private func sealRecord() {
        do {
            // Ensure a key exists; generate one if missing.
            try KeychainManager.shared.generateKey()
            let privateKey = try KeychainManager.shared.loadPrivateKey()

            let photoData = selectedImage?.jpegData(compressionQuality: 1.0)
            let record = try SealedRecord(
                payloadText: noteText,
                photoData: photoData,
                privateKey: privateKey
            )
            let json = record.canonicalJSON

            try appendToHistory(json, sealedAt: record.timestamp)

            displayedJSON = json
            isExample = false
            // Run the real verification on the fresh record; never assert PASS.
            result = SealedRecord.verify(json: json)
            errorMessage = nil
            noteText = ""
            selectedImage = nil
            refreshKeyLine()
            updateShareFile()
        } catch {
            errorMessage = "Key error — \(error.localizedDescription)"
        }
    }

    private func refreshKeyLine() {
        if let hex = try? KeychainManager.shared.publicKeyHex() {
            keyFingerprint = String(hex.prefix(8))
        } else {
            keyFingerprint = nil
        }
    }

    // Share exports a real .json file holding the displayed record.
    private func updateShareFile() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("operator-seal-record.json")
        do {
            try displayedJSON.write(to: url, atomically: true, encoding: .utf8)
            shareURL = url
        } catch {
            shareURL = nil
        }
    }

    // MARK: - History persistence (append-only)

    // Each line wraps the byte-pure record with its seal time:
    // {"record":"<canonical record JSON>","sealed_at":"<ISO8601>"}
    private func appendToHistory(_ json: String, sealedAt: Date) throws {
        let wrapper: [String: String] = [
            "sealed_at": ISO8601DateFormatter().string(from: sealedAt),
            "record": json
        ]
        let lineData = try JSONSerialization.data(withJSONObject: wrapper, options: [.sortedKeys])
        var line = lineData
        line.append(Data("\n".utf8))

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let historyURL = docs.appendingPathComponent("history.jsonl")
        if FileManager.default.fileExists(atPath: historyURL.path) {
            let handle = try FileHandle(forWritingTo: historyURL)
            defer { try? handle.close() }
            _ = try handle.seekToEnd()
            try handle.write(contentsOf: line)
        } else {
            try line.write(to: historyURL)
        }
    }
}
