import CryptoKit
import Foundation

struct SealedRecord: Identifiable {
  let id = UUID()
  let version: String = "1"
  let algorithm: String = "ed25519"
  let payload: String                // base64 of note text (UTF-8 bytes)
  let payloadHash: String            // hex SHA-256 of raw payload bytes (64 chars)
  let photoHash: String?             // hex SHA-256 of photo bytes, or "null"
  let signature: String              // hex Ed25519 signature over raw payload hash (128 chars)
  let publicKey: String              // hex Ed25519 public key (64 chars)
  let timestamp: Date

  // Display helpers – stored properties, no redeclaration in an extension.
  let notePreview: String
  let dateString: String
  let publicKeyFingerprint: String

  // Canonical JSON: sorted keys, no whitespace, UTF-8.
  static func canonicalJSON(for record: SealedRecord) -> String {
    let photoVal = record.photoHash != nil ? "\"\(record.photoHash!)\"" : "null"
    return "{\"algorithm\":\"\(record.algorithm)\",\"payload\":\"\(record.payload)\",\"payload_hash\":\"\(record.payloadHash)\",\"photo_hash\":\(photoVal),\"public_key\":\"\(record.publicKey)\",\"signature\":\"\(record.signature)\",\"version\":\"\(record.version)\"}"
  }

  // Initializer: seal a note (and optional photo) with a private key.
  init(payloadText: String, photoData: Data?, privateKey: Curve25519.Signing.PrivateKey) {
    // --- Payload ---
    let payloadBytes = Data(payloadText.utf8)
    self.payload = payloadBytes.base64EncodedString()
    let ph = SHA256.hash(payloadBytes)
    self.payloadHash = ph.map { String(format: "%02x", $0) }.joined()

    // --- Photo ---
    if let photoData = photoData {
      let ph = SHA256.hash(photoData)
      self.photoHash = ph.map { String(format: "%02x", $0) }.joined()
    } else {
      self.photoHash = nil
    }

    // --- Sign the raw 32-byte payload hash ---
    let payloadHashData = SHA256.hash(payloadBytes)      // 32 bytes
    let signatureData = try! privateKey.sign(payloadHashData)
    self.signature = signatureData.map { String(format: "%02x", $0) }.joined()

    // --- Public key ---
    let pkData = privateKey.publicKey.rawRepresentation    // 32 bytes
    self.publicKey = pkData.map { String(format: "%02x", $0) }.joined()

    // --- Display helpers ---
    if let decoded = Data(base64Encoded: payload) {
      let text = String(decoding: decoded, as: UTF8.self)
      self.notePreview = text.isEmpty ? "" : String(text.prefix(min(20, text.count))) + (text.count > 20 ? "..." : "")
    } else {
      self.notePreview = ""
    }
    let f = DateFormatter()
    f.dateStyle = .short; f.timeStyle = .none
    self.dateString = f.string(from: Date())
    self.publicKeyFingerprint = String(self.publicKey.prefix(16))

    self.timestamp = Date()
  }
}
