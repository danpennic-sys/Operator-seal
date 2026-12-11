import SwiftUI
import CryptoKit

struct VerifyView: View {
  @State private var inputJSON: String = ""
  @State private var showVerdict = false
  @State private var verdict = ""
  @State private var explanation = ""
  @State private var fingerprint = ""

  var body: some View {
    VStack(spacing: 20) {
      TextEditor(text: $inputJSON)
        .frame(height: 250)
        .border(Color.gray, width: 1)

      HStack {
        Button("Verify") { verifyRecord() }
          .buttonStyle(.borderedProminent)
        Button("Clear") { inputJSON = "" }
          .buttonStyle(.bordered)
      }

      if showVerdict {
        VStack(spacing: 8) {
          Text("Verdict: \(verdict)")
            .font(.largeTitle)
            .fontWeight(.bold)
          Text(explanation)
            .font(.subheadline)
          Text("Fingerprint: \(fingerprint)")
            .font(.subheadline)
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(10)
      }
    }
    .padding()
    .navigationTitle("Verify")
  }

  // Fixed value extraction (fix #7) and verification logic (fixes #5, #6, #11).
  func verifyRecord() {
    let json = inputJSON.trimmingCharacters(in: .whitespacesAndNewlines)

    func value(for key: String) -> String? {
      let pattern = "\"\(key)\":"
      guard let range = json.range(of: pattern) else { return nil }
      let after = String(json[range.upperBound...])
      if after.isEmpty { return nil }
      let trimmed = after.trimmingCharacters(in: .whitespaces)
      if trimmed.starts(with: "\"") {
        guard let end = trimmed.firstIndex(of: "\"") else { return nil }
        return String(trimmed[..<end])
      } else if trimmed.starts(with: "null") {
        return nil
      } else {
        return nil
      }
    }

    guard let algorithm = value(for: "algorithm"),
          let version = value(for: "version"),
          let payload = value(for: "payload"),
          let payloadHash = value(for: "payload_hash"),
          let signature = value(for: "signature"),
          let publicKey = value(for: "public_key") else {
      verdict = "INDETERMINATE"
      explanation = "Record is malformed or missing required fields."
      showVerdict = true
      return
    }

    if algorithm != "ed25519" || version != "1" {
      verdict = "INDETERMINATE"
      explanation = "Unsupported algorithm or version."
      showVerdict = true
      return
    }

    // Photo handling: if photo_hash is present we do NOT return INDETERMINATE;
    // we only verify payload hash + signature (fix #11).
    let _ = value(for: "photo_hash")   // value obtained but not used for verdict

    // Decode payload from base64 and compute SHA-256 (fix #6).
    guard let payloadData = Data(base64Encoded: payload),
          let computedHashHex = SHA256.hash(payloadData).map({ String(format: "%02x", $0) }).joined() else {
      verdict = "INDETERMINATE"
      explanation = "Could not decode payload."
      showVerdict = true
      return
    }

    if computedHashHex != payloadHash {
      verdict = "FAIL"
      explanation = "Payload hash mismatch: the note text does not match the recorded hash."
      showVerdict = true
      return
    }

    // Verify Ed25519 signature over the raw 32-byte payload hash (fix #5).
    guard let payloadHashData = payloadHash.hexDecoded, payloadHashData.count == 32 else {
      verdict = "INDETERMINATE"
      explanation = "Could not convert payload hash to data."
      showVerdict = true
      return
    }

    guard let pkData = publicKey.hexDecoded, pkData.count == 32 else {
      verdict = "INDETERMINATE"
      explanation = "Invalid public key format."
      showVerdict = true
      return
    }

    guard let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: pkData) else {
      verdict = "INDETERMINATE"
      explanation = "Could not create public key."
      showVerdict = true
      return
    }

    guard let signatureData = signature.hexDecoded, signatureData.count == 64 else {
      verdict = "INDETERMINATE"
      explanation = "Invalid signature format."
      showVerdict = true
      return
    }

    let isValid = publicKey.isValidSignature(signatureData, for: payloadHashData)
    if isValid {
      verdict = "PASS"
      explanation = "The record is intact: the payload hash and Ed25519 signature both verify correctly."
    } else {
      verdict = "FAIL"
      explanation = "The record has been tampered with or the signature is invalid."
    }

    // Fingerprint: first 16 chars of the public key hex from the record.
    fingerprint = publicKey.rawRepresentation.map { String(format: "%02x", $0) }.joined().prefix(16).map { String($0) }.joined()

    showVerdict = true
  }
}
