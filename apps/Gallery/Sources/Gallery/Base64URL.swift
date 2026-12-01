/// Text in the base64 a link carries - `-` and `_` for `+` and `/`, no padding - and back.
enum Base64URL {
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_".utf8)

    static func encode(_ text: String) -> String {
        let bytes = Array(text.utf8)
        var letters: [UInt8] = []
        for start in stride(from: 0, to: bytes.count, by: 3) {
            let chunk = bytes[start..<min(start + 3, bytes.count)]
            var word = 0
            for (offset, byte) in chunk.enumerated() { word |= Int(byte) << (16 - 8 * offset) }
            for position in 0...chunk.count { letters.append(alphabet[(word >> (18 - 6 * position)) & 63]) }
        }
        return String(decoding: letters, as: UTF8.self)
    }

    /// The text `token` carries; nil for a letter outside the alphabet, a length no text gives, or bytes that are no
    /// UTF-8.
    static func decode(_ token: Substring) -> String? {
        var values: [Int] = []
        for letter in token.utf8 {
            guard let value = alphabet.firstIndex(of: letter) else { return nil }
            values.append(value)
        }
        guard values.count % 4 != 1 else { return nil }
        var bytes: [UInt8] = []
        for start in stride(from: 0, to: values.count, by: 4) {
            let chunk = values[start..<min(start + 4, values.count)]
            var word = 0
            for (offset, value) in chunk.enumerated() { word |= value << (18 - 6 * offset) }
            for position in 0..<(chunk.count - 1) { bytes.append(UInt8((word >> (16 - 8 * position)) & 255)) }
        }
        let text = String(decoding: bytes, as: UTF8.self)
        return Array(text.utf8) == bytes ? text : nil
    }
}
