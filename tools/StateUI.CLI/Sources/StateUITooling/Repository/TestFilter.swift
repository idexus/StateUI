// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Exact names separated by commas. A package accepts a class, method or test module.
/// Host suites accept a class ending in Tests, a method (`Class/test`) or a conformance family.
public struct TestFilter: Equatable, Sendable {
    /// The names written, in order.
    public let names: [String]

    /// The filter `written` says.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` for malformed names or regular expressions.
    public init(_ written: String) throws {
        names = written.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let name = /[A-Za-z_][A-Za-z0-9_]*(\/[A-Za-z_][A-Za-z0-9_]*)?/
        guard !names.isEmpty, let wrong = names.first(where: { (try? name.wholeMatch(in: $0)) == nil }) else {
            guard names.isEmpty else { return }
            throw ToolingError(.invalidConfiguration, "Name a class, Class/test, package test module or host conformance family.")
        }
        throw ToolingError(
            .invalidConfiguration,
            "Invalid test name \"\(wrong)\". For multiple names, write A,B in place of A|B.")
    }

    /// The names as written, a comma apart: what a test application and the Web's runner read.
    public var written: String { names.joined(separator: ",") }

    /// The SwiftPM expression for a host suite: a class's tests, a class's one test, a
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
