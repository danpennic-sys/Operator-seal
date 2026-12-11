import CryptoKit
import Foundation
import Security

// Owns the device signing key. The key is generated on-device, stored in
// the keychain, and never leaves the device.
final class KeychainManager: ObservableObject {
    static let shared = KeychainManager()

    private init() {}

    private let account = "operatorSealPrivateKey"

    // Generates a new Ed25519 key and stores it in the keychain.
    // If a key already exists, it does nothing.
    func generateKey() throws {
        if (try? retrieve()) != nil {
            return // key already present; never rotate it silently
        }
        let key = Curve25519.Signing.PrivateKey()
        try save(key.rawRepresentation)
    }

    // Returns the private key, or throws if not found.
    func loadPrivateKey() throws -> Curve25519.Signing.PrivateKey {
        let data = try retrieve()
        return try Curve25519.Signing.PrivateKey(rawRepresentation: data)
    }

    // Convenience: public key from the stored private key.
    func publicKey() throws -> Curve25519.Signing.PublicKey {
        try loadPrivateKey().publicKey
    }

    // Hex of the device public key, for display.
    func publicKeyHex() throws -> String {
        try publicKey().rawRepresentation.hexEncoded
    }

    // Deletes the key from the keychain.
    func deleteKey() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw keychainError(status, action: "delete key")
        }
    }

    // Persists raw key data. Throws if the keychain refuses the save.
    private func save(_ data: Data) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw keychainError(status, action: "save key")
        }
    }

    // Retrieves raw key data.
    private func retrieve() throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            throw keychainError(status, action: "load key")
        }
        return data
    }

    private func keychainError(_ status: OSStatus, action: String) -> NSError {
        let message = SecCopyErrorMessageString(status, nil) as String?
            ?? "Keychain error \(status)"
        return NSError(
            domain: "OperatorSealKeychain",
            code: Int(status),
            userInfo: [NSLocalizedDescriptionKey: "Could not \(action): \(message)"]
        )
    }
}
