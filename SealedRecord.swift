import CryptoKit
import Foundation

// A sealed record. The canonical JSON is the record: sorted keys, no
// whitespace, UTF-8. Verification is a pure function of those bytes and
// needs no network, no account, and no server.
struct SealedRecord: Identifiable {
    let id = UUID()
    let version: String = "1"
    let algorithm: String = "ed25519"
    let payload: String       // base64 of note text (UTF-8 bytes)
    let payloadHash: String   // hex SHA-256 of raw payload bytes (64 chars)
    let photoHash: String?    // hex SHA-256 of photo bytes, or null
    let signature: String     // hex Ed25519 signature over raw payload hash (128 chars)
    let publicKey: String     // hex Ed25519 public key (64 chars)
    let timestamp: Date

    // A real record, bundled verbatim. Its signature was generated with
    // Ed25519 over the payload hash and independently verified offline.
    // Anyone can paste this into Verify and get PASS.
    static let exampleJSON = "{\"algorithm\":\"ed25519\",\"payload\":\"RGVsaXZlcmVkIDQwIGZ0IG9mIDItaW4gcGlwZSAtIEpvYiAxMTQ=\",\"payload_hash\":\"7ad7d796074579b8303d4e276510e0bb3944db1c70ce1f7806616b6aae40f04c\",\"photo_hash\":null,\"public_key\":\"9b2cab8dc3bd2678e73fc63d1757cc9e72ed5004907b8da8739832ade18f1653\",\"signature\":\"a02c2e75b91be5d19e5e3dcd5b7b6e6634bc399ff606d0b6e038afb259214f4f83c09f429cdc5494995b179b3273977f9f8d8c85fe4ffd7b42ce15b0b62c0c05\",\"version\":\"1\"}"

    // Canonical JSON: sorted keys, no whitespace, UTF-8.
    var canonicalJSON: String {
        let photoVal = photoHash.map { "\"\($0)\"" } ?? "null"
        return "{\"algorithm\":\"\(algorithm)\",\"payload\":\"\(payload)\",\"payload_hash\":\"\(payloadHash)\",\"photo_hash\":\(photoVal),\"public_key\":\"\(publicKey)\",\"signature\":\"\(signature)\",\"version\":\"\(version)\"}"
    }

    static func canonicalJSON(for record: SealedRecord) -> String {
        record.canonicalJSON
    }

    // Seal a note (and optional photo) with a private key.
    init(payloadText: String, photoData: Data?, privateKey: Curve25519.Signing.PrivateKey) throws {
        let payloadBytes = Data(payloadText.utf8)
        self.payload = payloadBytes.base64EncodedString()

        let payloadHashData = Data(Array(SHA256.hash(data: payloadBytes)))
        self.payloadHash = payloadHashData.hexEncoded

        if let photoData = photoData {
            self.photoHash = Data(Array(SHA256.hash(data: photoData))).hexEncoded
        } else {
            self.photoHash = nil
        }

        // Sign the raw 32-byte payload hash.
        let signatureData = try privateKey.signature(for: payloadHashData)
        self.signature = signatureData.hexEncoded

        self.publicKey = privateKey.publicKey.rawRepresentation.hexEncoded
        self.timestamp = Date()
    }
}

// MARK: - Verification

enum Verdict: String {
    case pass = "PASS"
    case fail = "FAIL"
    case indeterminate = "INDETERMINATE"
}

struct VerificationResult {
    let verdict: Verdict
    let explanation: String
    let notePreview: String
    let fingerprint: String // first 8 hex chars of the record public key
    let hasPhoto: Bool
}

extension SealedRecord {
    // The one verifier, used by Seal (example and fresh records) and by
    // Verify. Exactly PASS / FAIL / INDETERMINATE:
    // - INDETERMINATE: malformed record, missing fields, or unsupported
    //   algorithm/version. The record cannot be judged.
    // - FAIL: payload hash mismatch or invalid signature. Tampered.
    // - PASS: hash and signature both verify.
    // photo_hash is part of the record but not part of the verdict.
    static func verify(json: String) -> VerificationResult {
        func indeterminate(_ explanation: String) -> VerificationResult {
            VerificationResult(
                verdict: .indeterminate,
                explanation: explanation,
                notePreview: "",
                fingerprint: "",
                hasPhoto: false
            )
        }

        let trimmed = json.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = trimmed.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let fields = object as? [String: Any] else {
            return indeterminate("Record is malformed or missing required fields.")
        }

        guard let algorithm = fields["algorithm"] as? String,
              let version = fields["version"] as? String,
              let payload = fields["payload"] as? String,
              let payloadHash = fields["payload_hash"] as? String,
              let signature = fields["signature"] as? String,
              let publicKey = fields["public_key"] as? String else {
            return indeterminate("Record is malformed or missing required fields.")
        }

        let hasPhoto = fields["photo_hash"] is String
        let fingerprint = String(publicKey.prefix(8))
        let notePreview: String = {
            guard let payloadData = Data(base64Encoded: payload) else { return "" }
            return String(decoding: payloadData, as: UTF8.self)
        }()

        func result(_ verdict: Verdict, _ explanation: String) -> VerificationResult {
            VerificationResult(
                verdict: verdict,
                explanation: explanation,
                notePreview: notePreview,
                fingerprint: fingerprint,
                hasPhoto: hasPhoto
            )
        }

        guard algorithm == "ed25519", version == "1" else {
            return result(.indeterminate, "Unsupported algorithm or version.")
        }

        guard let payloadData = Data(base64Encoded: payload) else {
            return result(.indeterminate, "Could not decode payload.")
        }

        let computedHashHex = Data(Array(SHA256.hash(data: payloadData))).hexEncoded
        guard computedHashHex == payloadHash else {
            return result(.fail, "Payload hash mismatch: the note text does not match the recorded hash.")
        }

        guard let payloadHashData = payloadHash.hexDecoded, payloadHashData.count == 32,
              let publicKeyData = publicKey.hexDecoded, publicKeyData.count == 32,
              let signatureData = signature.hexDecoded, signatureData.count == 64,
              let verifiedKey = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData) else {
            return result(.indeterminate, "Record fields are not valid hex of the right length.")
        }

        if verifiedKey.isValidSignature(signatureData, for: payloadHashData) {
            return result(.pass, "The record is intact: the payload hash and Ed25519 signature both verify correctly.")
        } else {
            return result(.fail, "The record has been tampered with or the signature is invalid.")
        }
    }
}
