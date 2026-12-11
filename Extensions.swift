import Foundation

extension String {
  // Parses exactly two hex characters per byte.
  var hexDecoded: Data? {
    guard count % 2 == 0 else { return nil }
    var data = Data(capacity: count / 2)
    for i in stride(from: 0, to: count, by: 2) {
      let startIdx = index(startIndex, offsetBy: i)
      let endIdx = index(startIdx, offsetBy: 2)
      let pair = String(self[startIdx..<endIdx])
      guard let byte = UInt8(pair, radix: 16) else { return nil }
      data.append(byte)
    }
    return data
  }

  // Decode a base64 string to Data.
  func base64Decoded() -> Data? {
    Data(base64Encoded: self)
  }
}
