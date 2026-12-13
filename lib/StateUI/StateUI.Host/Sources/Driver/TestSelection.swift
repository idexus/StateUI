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
        names = filter.split(separator: ",").map { String($0.split(separator: " ").joined()) }.filter { !$0.isEmpty }
    }

    /// Whether the names select the test `title` - "Case.test", or a long family's part "Case.test@2/3".
    public func selects(_ title: String) -> Bool {
        guard !names.isEmpty else { return true }
        let whole = title.split(separator: "@", maxSplits: 1).first.map(String.init) ?? title
        guard let dot = whole.firstIndex(of: ".") else { return names.contains(whole) }
        let (testCase, test) = (String(whole[..<dot]), String(whole[whole.index(after: dot)...]))
        return names.contains { name in
            if let slash = name.firstIndex(of: "/") {
                return name[..<slash] == testCase && name[name.index(after: slash)...] == test
            }
            if name.hasSuffix("Tests") { return name == testCase }
            guard testCase.hasSuffix("ConformanceTests"), test.hasPrefix("test" + name) else { return false }
            return test.dropFirst(4 + name.count).allSatisfy(\.isNumber)
        }
    }
}
