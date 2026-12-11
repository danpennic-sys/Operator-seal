import CryptoKit
import PhotosUI
import SwiftUI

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

// Proof first, then input. The proof card is always visible: the bundled
// example record on first launch, the fresh record after sealing.
struct SealView: View {
    @State private var noteText: String = ""
    @State private var selectedImage: UIImage?
    @State private var isShowingPicker = false
    @State private var errorMessage: String?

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
            VStack(alignment: .leading, spacing: 20) {
                header
                proofCard
                if let errorMessage = errorMessage {
                    errorBanner(errorMessage)
                }
                composer
            }
            .padding()
        }
        .sheet(isPresented: $isShowingPicker) {
            PHPickerProvider(uiImage: $selectedImage, isPresented: $isShowingPicker)
        }
        .onAppear {
            refreshKeyLine()
            updateShareFile()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("OPERATOR SEAL")
                .font(.title2)
                .fontWeight(.bold)
            Text("Proof, not promise.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            if let keyFingerprint = keyFingerprint {
                Text("Your key · \(keyFingerprint)…")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                Text("No key yet — one is made when you seal.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Proof card

    private var proofCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(isExample ? "SEALED — EXAMPLE" : "SEALED — JUST NOW")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
            Text(previewText)
                .font(.title3)
            Text(result.verdict.rawValue)
                .font(.largeTitle)
                .fontWeight(.bold)
            Text("Verified offline · Ed25519 · SHA-256")
                .font(.subheadline)
                .foregroundColor(.secondary)
            if !result.fingerprint.isEmpty {
                Text("\(result.fingerprint)…")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 12) {
                Button("Verify this") {
                    result = SealedRecord.verify(json: displayedJSON)
                }
                .buttonStyle(.bordered)
                if let shareURL = shareURL {
                    ShareLink(item: shareURL) {
                        Text("Share")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(10)
    }

    private var previewText: String {
        if !result.notePreview.isEmpty {
            return result.notePreview
        }
        return result.hasPhoto ? "Photo sealed" : ""
    }

    // MARK: - Error banner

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
            Text("What are you sealing?")
                .font(.headline)
            TextEditor(text: $noteText)
                .frame(minHeight: 100)
                .border(Color.gray, width: 1)
            HStack(alignment: .top, spacing: 12) {
                if let image = selectedImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 80)
                        .cornerRadius(8)
                }
                Button(selectedImage == nil ? "Add photo" : "Change photo") {
                    isShowingPicker = true
                }
                .buttonStyle(.bordered)
                if selectedImage != nil {
                    Button("Remove") {
                        selectedImage = nil
                    }
                    .buttonStyle(.bordered)
                }
            }
            Button("SEAL") {
                sealRecord()
            }
            .buttonStyle(.borderedProminent)
            .frame(maxWidth: .infinity)
            .disabled(!canSeal)
        }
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
