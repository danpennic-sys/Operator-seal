import Foundation
import SwiftUI

// Paste a record, get exactly PASS / FAIL / INDETERMINATE.
struct VerifyView: View {
    @StateObject private var viewModel = VerifyViewModel()

    var body: some View {
        VStack(spacing: AppConstants.Spacing.lg) {
            TextEditor(text: $viewModel.inputJSON)
                .frame(height: AppConstants.Size.verifyEditorHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: AppConstants.Size.thumbnailCornerRadius)
                        .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                )

            HStack {
                Button("Verify", action: viewModel.verify)
                    .buttonStyle(.borderedProminent)
                Button("Clear", action: viewModel.clear)
                    .buttonStyle(.bordered)
            }

            if let result = viewModel.result {
                VStack(spacing: AppConstants.Spacing.sm) {
                    Text(result.verdict.rawValue)
                        .font(AppConstants.Typography.verdict)
                    Text(result.explanation)
                        .font(AppConstants.Typography.subheadline)
                    if !result.fingerprint.isEmpty {
                        Text("\(result.fingerprint)…")
                            .font(AppConstants.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .cardStyle()
            }

            Spacer()
        }
        .padding()
        .navigationTitle("Verify")
    }
}
