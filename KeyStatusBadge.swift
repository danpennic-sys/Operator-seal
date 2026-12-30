import SwiftUI

// Header key line: fingerprint when a key exists, plain note otherwise.
struct KeyStatusBadge: View {
    let keyFingerprint: String?

    var body: some View {
        if let keyFingerprint = keyFingerprint {
            Text("Your key · \(keyFingerprint)…")
                .font(AppConstants.Typography.caption)
                .foregroundStyle(.secondary)
        } else {
            Text("No key yet — one is made when you seal.")
                .font(AppConstants.Typography.caption)
                .foregroundStyle(.secondary)
        }
    }
}
