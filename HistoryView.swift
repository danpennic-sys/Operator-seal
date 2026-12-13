import Foundation
import SwiftUI

// One sealed record as stored in history.jsonl. The record JSON itself
// stays byte-pure; the seal time rides alongside it in the wrapper line.
struct HistoryEntry: Identifiable {
    let id = UUID()
    let sealedAt: Date?
    let notePreview: String
    let fingerprint: String
    let recordJSON: String

    var dateString: String {
        guard let sealedAt = sealedAt else { return "Date not recorded" }
        return DateFormatter.localizedString(from: sealedAt, dateStyle: .short, timeStyle: .short)
    }
}

struct HistoryView: View {
    @State private var entries: [HistoryEntry] = []
    @State private var selectedEntry: HistoryEntry?

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    Text("No sealed records yet.")
                        .foregroundStyle(.secondary)
                } else {
                    List(Array(entries.reversed())) { entry in
                        VStack(alignment: .leading, spacing: AppConstants.Spacing.xs) {
                            HStack {
                                Text(entry.dateString)
                                    .font(AppConstants.Typography.subheadline)
                                Spacer()
                                Text(entry.fingerprint)
                                    .font(AppConstants.Typography.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text(entry.notePreview)
                                .font(.footnote)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedEntry = entry
                        }
                    }
                }
            }
            .navigationTitle("History")
        }
        .onAppear(perform: loadRecords)
        .sheet(item: $selectedEntry) { entry in
            VStack(alignment: .leading, spacing: AppConstants.Spacing.md) {
                Text("Sealed record")
                    .font(AppConstants.Typography.headline)
                Text(entry.dateString)
                    .font(AppConstants.Typography.subheadline)
                    .foregroundStyle(.secondary)
                ScrollView {
                    Text(entry.recordJSON)
                        .font(AppConstants.Typography.mono)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
        }
    }

    // Parse history.jsonl. Each line is a wrapper
    // {"sealed_at":"<ISO8601>","record":"<canonical record JSON>"};
    // a bare record line is also tolerated (date unknown).
    private func loadRecords() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = docs.appendingPathComponent("history.jsonl")
        guard let contents = try? String(contentsOf: fileURL, encoding: .utf8) else {
            entries = []
            return
        }
        entries = contents
            .components(separatedBy: "\n")
            .filter { !$0.isEmpty }
            .compactMap { entry(fromLine: $0) }
    }

    private func entry(fromLine line: String) -> HistoryEntry? {
        guard let lineData = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: lineData),
              let fields = object as? [String: Any] else {
            return nil
        }

        let recordJSON: String
        let sealedAt: Date?
        if let wrapped = fields["record"] as? String {
            recordJSON = wrapped
            if let sealedAtString = fields["sealed_at"] as? String {
                sealedAt = ISO8601DateFormatter().date(from: sealedAtString)
            } else {
                sealedAt = nil
            }
        } else {
            // Bare record line: no wrapper, no recorded date.
            recordJSON = line
            sealedAt = nil
        }

        var notePreview = ""
        var fingerprint = ""
        var hasPhoto = false
        if let recordData = recordJSON.data(using: .utf8),
           let recordObject = try? JSONSerialization.jsonObject(with: recordData),
           let recordFields = recordObject as? [String: Any] {
            if let payload = recordFields["payload"] as? String,
               let payloadData = Data(base64Encoded: payload) {
                notePreview = String(decoding: payloadData, as: UTF8.self)
            }
            if let publicKey = recordFields["public_key"] as? String {
                fingerprint = String(publicKey.prefix(8)) + "…"
            }
            hasPhoto = recordFields["photo_hash"] is String
        }
        if notePreview.isEmpty && hasPhoto {
            notePreview = "Photo sealed"
        }

        return HistoryEntry(
            sealedAt: sealedAt,
            notePreview: notePreview,
            fingerprint: fingerprint,
            recordJSON: recordJSON
        )
    }
}
