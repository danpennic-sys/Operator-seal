import Foundation

extension String {
    // Parses exactly two hex characters per byte.
    var hexDecoded: Data? {
        guard count % 2 == 0 else { return nil }
        var data = Data(capacity: count / 2)
        var index = startIndex
        while index < endIndex {
            let next = self.index(index, offsetBy: 2)
            guard let byte = UInt8(String(self[index..<next]), radix: 16) else { return nil }
            data.append(byte)
            index = next
        }
        return data
    }
}

extension Data {
    // Lowercase hex encoding, two characters per byte.
    var hexEncoded: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
