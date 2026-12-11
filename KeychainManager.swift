import CryptoKit
import Foundation
import Security

final class KeychainManager: ObservableObject {
  private init() {}

  // Generates a new Ed25519 key and stores it in the keychain.
  // If a key already exists, it does nothing.
  func generateKey() throws {
    do { _ = try retrieve() } // key already present
    catch { /* no key yet – proceed */ }
    let key = Curve25519.Signing.PrivateKey()
    let raw = key.rawRepresentation
    try save(raw)
  }

  // Returns the private key, or throws if not found.
  func loadPrivateKey() throws -> Curve25519.Signing.PrivateKey {
    let data = try retrieve()
    return try Curve25519.Signing.PrivateKey(rawRepresentation: data)
  }

  // Convenience: public key from the stored private key.
  func publicKey() throws -> Curve25519.Signing.PublicKey {
    let privateKey = try loadPrivateKey()
    return privateKey.publicKey
  }

  // Deletes the key from the keychain.
  func deleteKey() throws {
    let attributes: [String: Any] = [
      kSecClass as String: kSecClassData,
      kSecAttrApplicationTag as String: "operatorSealPrivateKey"
    ]
    SecItemDelete(attributes as CFDictionary)
  }

  // Persists raw key data.
  private func save(_ data: Data) throws {
    let query: [String: Any] = [
      kSecClass as String: kSecClassData,
      kSecAttrApplicationTag as String: "operatorSealPrivateKey"
    ]
    SecItemDelete(query as CFDictionary)
    let attributes: [String: Any] = [
      kSecClass as String: kSecClassData,
      kSecAttrApplicationTag as String: "operatorSealPrivateKey",
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
    ]
    SecItemAdd(attributes as CFDictionary, nil)
  }

  // Retrieves raw key data.
  private func retrieve() throws -> Data {
    let query: [String: Any] = [
      kSecClass as String: kSecClassData,
      kSecAttrApplicationTag as String: "operatorSealPrivateKey",
      kSecReturnData as String: kCFBooleanTrue!,
      kSecMatchLimit as String: kSecMatchLimitOne
    ]
    var result: AnyObject?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    guard status == errSecSuccess, let data = result as? Data else {
      throw NSError(domain: "OperatorSealKeychain", code: -1,
        userInfo: [NSLocalizedDescriptionKey: "Key not found in keychain"])
    }
    return data
  }
}
