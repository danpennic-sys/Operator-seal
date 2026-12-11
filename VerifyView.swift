import Foundation
import SwiftUI

// Paste a record, get exactly PASS / FAIL / INDETERMINATE. The verdict
// comes from the one shared verifier in SealedRecord.swift.
struct VerifyView: View {
    @State private var inputJSON: String = ""
    @State private var result: VerificationResult?

    var body: some View {
        VStack(spacing: 20) {
            TextEditor(text: $inputJSON)
                .frame(height: 250)
                .border(Color.gray, width: 1)

            HStack {
                Button("Verify") {
                    result = SealedRecord.verify(json: inputJSON)
                }
                .buttonStyle(.borderedProminent)
                Button("Clear") {
                    inputJSON = ""
                    result = nil
                }
                .buttonStyle(.bordered)
            }

            if let result = result {
                VStack(spacing: 8) {
                    Text(result.verdict.rawValue)
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text(result.explanation)
                        .font(.subheadline)
                    if !result.fingerprint.isEmpty {
                        Text("\(result.fingerprint)…")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(10)
            }

            Spacer()
        }
        .padding()
        .navigationTitle("Verify")
    }
}
