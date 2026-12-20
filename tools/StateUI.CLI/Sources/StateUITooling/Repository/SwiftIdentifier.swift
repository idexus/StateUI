// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The Swift compiler's scalar ranges for ordinary and raw test names.
/// Design: docs/design/tooling/tests.md#every-name-matches
enum SwiftIdentifier {
    /// Only Unicode whitespace separates names. U+200B belongs to the identifier.
    static func trimmed(_ text: Substring.UnicodeScalarView) -> String {
        var name = text.drop(while: { $0.properties.isWhitespace })
        while name.last?.properties.isWhitespace == true { name.removeLast() }
        return String(name)
    }

    static func acceptsRaw(_ scalars: Substring.UnicodeScalarView) -> Bool {
        var hasName = false
        for scalar in scalars {
            switch scalar.value {
            case 0...31, 0x7F, 0x5C, 0x60: return false
            case 0x20, 0x200E, 0x200F: continue
            default:
                if scalar.properties.isWhitespace { return false }
                hasName = true
            }
        }
        return hasName && !isOperator(scalars)
    }

    private static func isOperator(_ name: Substring.UnicodeScalarView) -> Bool {
        guard let first = name.first, operatorHead(first) else { return false }
        return name.dropFirst().allSatisfy { scalar in
            switch scalar.value {
            case 0x300...0x36F, 0x1DC0...0x1DFF, 0x20D0...0x20FF, 0xFE00...0xFE0F,
                 0xFE20...0xFE2F, 0xE0100...0xE01EF: true
            default: operatorHead(scalar)
            }
        }
    }

    private static func operatorHead(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0xA1...0xA7, 0xA9, 0xAB, 0xAC, 0xAE, 0xB0...0xB1, 0xB6, 0xBB, 0xBF, 0xD7, 0xF7,
             0x2016...0x2017, 0x2020...0x2027, 0x2030...0x203E, 0x2041...0x2053, 0x2055...0x205E,
             0x2190...0x23FF, 0x2500...0x2775, 0x2794...0x2BFF, 0x2E00...0x2E7F, 0x3001...0x3003,
             0x3008...0x3020, 0x3030: true
        default: "/=-+!*%<>&|^~?.".unicodeScalars.contains(scalar)
        }
    }

    static func accepts(_ scalars: Substring.UnicodeScalarView) -> Bool {
        guard let first = scalars.first, head(first.value), first != "_" || scalars.count > 1 else { return false }
        return scalars.dropFirst().allSatisfy(continuation)
    }

    static func continuation(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x24, 48...57, 0x300...0x36F, 0x1DC0...0x1DFF, 0x20D0...0x20FF, 0xFE20...0xFE2F: true
        default: head(scalar.value)
        }
    }

    private static func head(_ value: UInt32) -> Bool {
        switch value {
        case 65...90, 95, 97...122,
             0xA8, 0xAA, 0xAD, 0xAF, 0xB2...0xB5, 0xB7...0xBA, 0xBC...0xBE, 0xC0...0xD6, 0xD8...0xF6,
             0xF8...0x2FF, 0x370...0x167F, 0x1681...0x180D, 0x180F...0x1DBF, 0x1E00...0x1FFF,
             0x200B...0x200D, 0x202A...0x202E, 0x203F...0x2040, 0x2054, 0x2060...0x20CF, 0x2100...0x218F,
             0x2460...0x24FF, 0x2776...0x2793, 0x2C00...0x2DFF, 0x2E80...0x2FFF, 0x3004...0x3007,
             0x3021...0x302F, 0x3031...0x303F, 0x3040...0xD7FF, 0xF900...0xFD3D, 0xFD40...0xFDCF,
             0xFDF0...0xFE1F, 0xFE30...0xFE44, 0xFE47...0xFFF8: true
        case 0x10000...0xEFFFD: value & 0xFFFF <= 0xFFFD
        default: false
        }
    }
}
