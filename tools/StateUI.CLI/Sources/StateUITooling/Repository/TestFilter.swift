// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// What `stateui repo test --filter` takes, the same on every host: names a comma apart, each a test class (its name
/// ends in "Tests"), a class and one of its tests (`Class/test`), or a conformance family. A name selects exactly
/// what it names; the test applications of UIKit and Android and the Web's runner read the names as written, and
/// `swift test` an expression matching them alone.
public struct TestFilter: Equatable, Sendable {
    /// The names written, in order.
    public let names: [String]

    /// The filter `written` says.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` where a name is none of the three - an expression, as
    ///   `swift test --filter` would take, among them.
    public init(_ written: String) throws {
        names = written.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let name = /[A-Za-z_][A-Za-z0-9_]*(\/[A-Za-z_][A-Za-z0-9_]*)?/
        guard !names.isEmpty, let wrong = names.first(where: { (try? name.wholeMatch(in: $0)) == nil }) else {
            guard names.isEmpty else { return }
            throw ToolingError(.invalidConfiguration, "A filter names tests, a comma apart: a test class, Class/test or a conformance family.")
        }
        throw ToolingError(
            .invalidConfiguration,
            "A filter is names a comma apart - a test class, Class/test or a conformance family - and \"\(wrong)\" is none: write A,B where an expression says A|B.")
    }

    /// The names as written, a comma apart: what a test application and the Web's runner read.
    public var written: String { names.joined(separator: ",") }

    /// The expression `swift test --filter` runs exactly the names by: a class's tests, a class's one test, a
    /// family's conformance test with its numbered parts.
    public func expression(conformance: String) -> String {
        names.map { name in
            if name.contains("/") { return "\\.\(name)$" }
            return name.hasSuffix("Tests") ? "\\.\(name)/" : "\\.\(conformance)/test\(name)[0-9]*$"
        }
        .joined(separator: "|")
    }

    /// Whether the names ask for a conformance family, or for the conformance class `conformance` whole.
    public func namesConformance(_ conformance: String) -> Bool {
        names.contains { !$0.contains("/") && (!$0.hasSuffix("Tests") || $0 == conformance) }
    }

    /// Whether the names ask for the class `named`, whole or one test of it.
    public func names(class named: String) -> Bool {
        names.contains { $0 == named || $0.hasPrefix(named + "/") }
    }
}
