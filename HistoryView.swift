import SwiftUI

struct HistoryView: View {
  @State private var entries: [(date: String, notePreview: String, fingerprint: String, recordJSON: String)] = []
  @State private var showingRecordDetail = false
  @State var recordToShow: SealedRecord?

  var body: some View {
    NavigationView {
      if entries.isEmpty {
        Text("No sealed records yet.")
          .foregroundColor(.secondary)
          .navigationTitle("History")
      } else {
        List(entries.reversed()) { item in
          VStack(alignment: .leading) {
            HStack {
              Text(item.date)
                .font(.subheadline)
              Spacer()
              Text(item.fingerprint)
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Text("Note: \(item.notePreview)")
              .font(.footnote)
          }
          .onTapGesture {
            if let jsonData = item.recordJSON.data(using: .utf8),
               let record = try? JSONDecoder().decode(SealedRecord.self, from: jsonData) {
              recordToShow = record
              showingRecordDetail = true
            }
          }
        }
        .navigationTitle("History")
      }
    }
    .onAppear(perform: loadRecords)
    .sheet(isPresented: $showingRecordDetail) {
      if let rec = recordToShow {
        VStack(alignment: .leading, spacing: 12) {
          Text("Full Record:")
            .font(.headline)
          Text(SealedRecord.canonicalJSON(for: rec))
            .font(.system(.body, design: .monospaced))
            .lineSpacing(4)
        }
        .padding()
      }
    }
  }

  // Parse history.jsonl – each line is a canonical JSON record (fix #9).
  func loadRecords() {
    let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    let fileURL = docs.appendingPathComponent("history.jsonl")
    do {
      let contents = try String(contentsOf: fileURL, encoding: .utf8)
      entries = contents.components(separatedBy: "\n")
        .compactMap { $0.isEmpty ? nil : $0 }
        .compactMap { line in
          // Extract needed fields from the canonical JSON line.
          let dateStr = extractJSONField(from: line, key: "timestamp") ?? DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .none)
          // Note: the record JSON spec does not include "timestamp", so we use the seal time.
          // For preview, decode payload base64.
          let payloadHash = extractJSONField(from: line, key: "payload_hash") ?? ""
          let payload = extractJSONField(from: line, key: "payload") ?? ""
          let notePreview: String
          if let pData = Data(base64Encoded: payload) {
            let text = String(decoding: pData, as: UTF8.self)
            notePreview = text.isEmpty ? "" : String(text.prefix(20)) + (text.count > 20 ? "..." : "")
          } else {
            notePreview = ""
          }
          let fp = extractJSONField(from: line, key: "public_key")?.prefix(16).map { String($0) }.joined() ?? ""
          return (date: dateStr, notePreview: notePreview, fingerprint: fp, recordJSON: line)
        }
    } catch {
      entries = []
    }
  }

  // Very simple JSON field extractor for the history lines.
  func extractJSONField(from json: String, key: String) -> String? {
    let pattern = "\"\(key)\":"
    guard let range = json.range(of: pattern) else { return nil }
    let after = String(json[range.upperBound...])
    if after.starts(with: "\"") {
      guard let end = after.firstIndex(of: "\"") else { return nil }
      return String(after[..<end])
    }
    return nil
  }
}
