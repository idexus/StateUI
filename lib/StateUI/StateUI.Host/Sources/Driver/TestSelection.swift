// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The tests a filter names in a host's test application, the same on every host: names a comma apart, each a test
/// class (its name ends in "Tests"), a class and one of its tests (`Class/test`), or a conformance family. A name
/// selects exactly what it names - never a class or a family whose name merely holds it.
/// Design: docs/design/tooling/repository.md#one-filter-on-every-host
@_spi(Host) public struct TestSelection: Sendable {
    /// The names written, in order.
    public let names: [String]

    /// The selection `filter` writes; an empty one selects every test.
    public init(_ filter: String) {
        names = filter.unicodeScalars.split(separator: ",").compactMap { part in
            var name = part.drop(while: { $0.properties.isWhitespace })
            while name.last?.properties.isWhitespace == true { name.removeLast() }
            return name.isEmpty ? nil : String(name)
        }
    }

    /// Whether the names select the test `title` - "Case.test", or a long family's part "Case.test@2/3".
    public func selects(_ title: String) -> Bool {
        guard !names.isEmpty else { return true }
        let whole = title.unicodeScalars.prefix { $0 != "@" }
        guard let dot = whole.firstIndex(of: ".") else { return names.contains { $0.unicodeScalars.elementsEqual(whole) } }
        let testCase = whole[..<dot]
        let method = whole[whole.index(after: dot)...]
        return names.contains { name in
            let selector = name.unicodeScalars
            if let slash = selector.firstIndex(of: "/") {
                return selector[..<slash].elementsEqual(testCase)
                    && selector[selector.index(after: slash)...].elementsEqual(method)
            }
            if selector.reversed().starts(with: "Tests".unicodeScalars.reversed()) { return selector.elementsEqual(testCase) }
            let prefix = ("test" + name).unicodeScalars
            guard testCase.reversed().starts(with: "ConformanceTests".unicodeScalars.reversed()),
                  method.starts(with: prefix) else { return false }
            return method.dropFirst(prefix.count).allSatisfy { (48...57).contains($0.value) }
        }
    }
}
