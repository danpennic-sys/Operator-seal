import Combine
import Foundation
import UIKit

// Seal screen state and actions. Views render; this owns key setup,
// sealing, verification, and the share file.
@MainActor
final class SealViewModel: ObservableObject {
    @Published var noteText: String = ""
    @Published var selectedImage: UIImage?
    @Published var errorMessage: String?
    @Published private(set) var displayedJSON: String = SealedRecord.exampleJSON
    @Published private(set) var isExample: Bool = true
    @Published private(set) var result: VerificationResult =
        SealedRecord.verify(json: SealedRecord.exampleJSON)
    @Published private(set) var shareURL: URL?
    @Published private(set) var keyFingerprint: String?

    // The record the current share file was built from. The file is only
    // reconstructed when the displayed record actually changes.
    private var shareFileJSON: String?

    var canSeal: Bool {
        !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || selectedImage != nil
    }

    var previewText: String {
        if !result.notePreview.isEmpty { return result.notePreview }
        return result.hasPhoto ? "Photo sealed" : ""
    }

    // MARK: - Key setup

    // Ensure a key exists (generate on first use) and refresh the
    // fingerprint line. Safe to call on every appearance.
    func ensureKey() {
        try? KeychainManager.shared.generateKey()
        refreshKeyLine()
    }

    func refreshKeyLine() {
        if let hex = try? KeychainManager.shared.publicKeyHex() {
            keyFingerprint = String(hex.prefix(8))
        } else {
            keyFingerprint = nil
        }
    }

    // MARK: - Verification

    func verifyDisplayed() {
        result = SealedRecord.verify(json: displayedJSON)
    }

    // MARK: - Sealing

    func seal() {
        do {
            try KeychainManager.shared.generateKey()
            let privateKey = try KeychainManager.shared.loadPrivateKey()
            let record = try SealedRecord(
                payloadText: noteText,
                photoData: trimmedPhotoData(),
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
            updateShareFileIfNeeded()
        } catch {
            errorMessage = "Key error — \(error.localizedDescription)"
        }
    }

    // Downscale + recompress the selected photo before sealing so a
    // full-resolution camera image doesn't bloat memory or the record.
    // The hash then covers exactly these trimmed bytes.
    private func trimmedPhotoData() -> Data? {
        guard let image = selectedImage else { return nil }
        let maxDimension = AppConstants.Size.maxPhotoDimension
        let longest = max(image.size.width, image.size.height)
        guard longest > maxDimension else {
            return image.jpegData(compressionQuality: AppConstants.Size.photoJPEGQuality)
        }
        let scale = maxDimension / longest
        let target = CGSize(width: image.size.width * scale,
                            height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let trimmed = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return trimmed.jpegData(compressionQuality: AppConstants.Size.photoJPEGQuality)
    }

    // MARK: - Share file

    // Share exports a real .json file holding the displayed record.
    // Rebuilt only when the displayed record changes.
    func updateShareFileIfNeeded() {
        guard shareFileJSON != displayedJSON else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("operator-seal-record.json")
        do {
            try displayedJSON.write(to: url, atomically: true, encoding: .utf8)
            shareURL = url
            shareFileJSON = displayedJSON
        } catch {
            shareURL = nil
            shareFileJSON = nil
        }
    }

    // MARK: - History persistence (append-only)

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

// Verify screen state: paste, verify, clear. Verdict from the one
// shared verifier in SealedRecord.swift.
@MainActor
final class VerifyViewModel: ObservableObject {
    @Published var inputJSON: String = ""
    @Published private(set) var result: VerificationResult?

    func verify() {
        result = SealedRecord.verify(json: inputJSON)
    }

    func clear() {
        inputJSON = ""
        result = nil
    }
}
