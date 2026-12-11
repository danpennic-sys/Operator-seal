import SwiftUI
import PhotosAPI   // (will be replaced by PhotosUI in the actual file – see note)
import PhotosUI
import CryptoKit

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

  class Coordinator: NSObject, PHPickerViewControllerDelegate {
    init(_ parent: PHPickerProvider) { self.parent = parent }
    var parent: PHPickerProvider

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
      parent.isPresented = false
      for result in results {
        result.itemProvider.loadObject(ofClass: UIImage.self) { [weak parent] obj, _ in
          if let image = obj as? UIImage { parent?.uiImage = image }
        }
      }
      picker.dismiss(animated: true)
    }
  }
}

struct SealView: View {
  @State private var noteText: String = ""
  @State private var selectedImage: UIImage?
  @State private var isShowingPicker = false
  @State private var isShowingVerdict = false
  @State private var verdict = ""
  @State private var explanation = ""
  @State private var fingerprint = ""
  @State private var lastRecordJSON = ""
  @StateObject private var keychain = KeychainManager()

  var body: some View {
    VStack(spacing: 20) {
      TextField("Enter your note", text: $noteText)
        .textFieldStyle(.roundedBorder)
        .frame(height: 100)

      HStack {
        if let img = selectedImage {
          Image(uiImage: img)
            .resizable()
            .scaledToFit()
            .frame(height: 150)
            .cornerRadius(8)
        } else {
          Button("Pick Photo") { isShowingPicker = true }
            .buttonStyle(.bordered)
        }
        Button("Seal") { sealRecord() }
          .buttonStyle(.borderedProminent)
          .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedImage == nil)
      }

      if !lastRecordJSON.isEmpty {
        VStack(spacing: 8) {
          Text("Verdict: \(verdict)")
            .font(.headline)
          Text(explanation)
            .font(.subheadline)
          Text("Fingerprint: \(fingerprint)")
            .font(.subheadline)
          Button("Copy Fingerprint") { UIPasteboard.general.string = fingerprint }
            .buttonStyle(.bordered)
          Button("Share Record") { shareRecord() }
            .buttonStyle(.bordered)
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(10)
      }
    }
    .padding()
    .navigationTitle("Seal")
    .sheet(isPresented: $isShowingPicker) {
      PHPickerProvider(uiImage: $selectedImage, isPresented: $isShowingPicker)
    }
  }

  // MARK: - Seal logic
  func sealRecord() {
    // Ensure a key exists; generate one if missing.
    do { _ = try keychain.loadPrivateKey() }
    catch { try? keychain.generateKey() }

    guard let privateKey = try? keychain.loadPrivateKey(),
          !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      verdict = "Key error"; explanation = "Could not load or generate signing key."; isShowingVerdict = true; return
    }

    let photoData = selectedImage?.jpegData(compressionRatio: 1.0)
    let record = SealedRecord(payloadText: noteText, photoData: photoData, privateKey: privateKey)
    let json = SealedRecord.canonicalJSON(for: record)
    lastRecordJSON = json

    // --- Real verification on the fresh record (fix #12) ---
    let pk = privateKey.publicKey
    verdict = verify(record: record, publicKey: pk) ? "PASS" : "FAIL"
    explanation = verdict == "PASS"
      ? "The record is intact: the payload hash and Ed25519 signature both verify correctly."
      : "The record has been tampered with or the signature is invalid."
    fingerprint = record.publicKeyFingerprint

    isShowingVerdict = true
    appendToHistory(json)
    noteText = ""
    selectedImage = nil
  }

  // Standalone verification used by both Seal and Verify (fixes #3, #11).
  func verify(record: SealedRecord, publicKey: Curve25519.Signing.PublicKey) -> Bool {
    guard let payloadData = Data(base64Encoded: record.payload),
          let computedHashHex = SHA256.hash(payloadData).map({ String(format: "%02x", $0) }).joined(),
          computedHashHex == record.payloadHash else { return false }

    guard let payloadHashData = record.payloadHash.hexDecoded, payloadHashData.count == 32 else { return false }
    guard let pkData = record.publicKey.hexDecoded, pkData.count == 32 else { return false }
    guard let verifiedPK = try? Curve25519.Signing.PublicKey(rawRepresentation: pkData) else { return false }
    guard let signatureData = record.signature.hexDecoded, signatureData.count == 64 else { return false }

    // Note: we do NOT check photo_hash here – verdict is based solely on payload hash + signature (fix #11).
    return verifiedPK.isValidSignature(signatureData, for: payloadHashData)
  }

  // MARK: - Share
  func shareRecord() {
    let json = lastRecordJSON
    let doc = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    let fileURL = doc.appendingPathComponent("record.json")
    do {
      try json.write(to: fileURL, atomically: true, encoding: .utf8)
      UIApplication.shared.windows.first?.rootViewController?.present(
        UIActivityViewController(activityItems: [fileURL], applicationActivities: nil),
        animated: true
      )
    } catch {
      // silently fail – user sees no crash
    }
  }

  // MARK: - History persistence (append-only)
  func appendToHistory(_ json: String) {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    let historyURL = docs.appendingPathComponent("history.jsonl", creates: true)
    if let handle = try? FileHandle(forWritingTo: historyURL) {
      handle.seekToEndOfFile()
      handle.write((json + "\n").data(using: .utf8)!)
      handle.closeFile()
    } else {
      try? (json + "\n").data(using: .utf8)!.write(to: historyURL)
    }
  }
}
