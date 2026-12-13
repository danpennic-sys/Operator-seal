import SwiftUI

// The always-visible proof card: bundled example on first launch, the
// fresh record after sealing, with its real verification result.
struct ProofCard: View {
    let isExample: Bool
    let previewText: String
    let result: VerificationResult
    let shareURL: URL?
    let onVerify: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppConstants.Spacing.sm) {
            Text(isExample ? "SEALED — EXAMPLE" : "SEALED — JUST NOW")
                .font(AppConstants.Typography.captionSemibold)
                .foregroundStyle(.secondary)
            Text(previewText)
                .font(AppConstants.Typography.preview)
            Text(result.verdict.rawValue)
                .font(AppConstants.Typography.verdict)
            Text("Verified offline · Ed25519 · SHA-256")
                .font(AppConstants.Typography.subheadline)
                .foregroundStyle(.secondary)
            if !result.fingerprint.isEmpty {
                Text("\(result.fingerprint)…")
                    .font(AppConstants.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: AppConstants.Spacing.md) {
                Button("Verify this", action: onVerify)
                    .buttonStyle(.bordered)
                if let shareURL = shareURL {
                    ShareLink(item: shareURL) {
                        Text("Share")
                    }
                }
            }
        }
        .cardStyle()
    }
}
