// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// Exact names separated by commas. A package accepts a class, method or test module.
/// Host suites accept a class ending in Tests, a method (`Class/test`) or a conformance family.
public struct TestFilter: Equatable, Sendable {
    /// The names written, in order.
    public let names: [String]

    /// Equal selectors have identical Unicode scalars in the same order.
    public static func == (left: Self, right: Self) -> Bool {
        left.names.elementsEqual(right.names) { TestName($0) == TestName($1) }
    }

    /// The filter `written` says.
    ///
    /// - Throws: ``ToolingError`` `INVALID_CONFIGURATION` for malformed names or regular expressions.
    public init(_ written: String) throws {
        names = written.unicodeScalars.split(separator: ",")
            .map(SwiftIdentifier.trimmed).filter { !$0.isEmpty }
        guard !names.isEmpty else {
            throw ToolingError(.invalidConfiguration, "Name a class, Class/test, package test module or host conformance family.")
        }
        let wrong = names.first { name in
            let parts = name.unicodeScalars.split(separator: "/", omittingEmptySubsequences: false)
            return parts.count > 2 || !parts.allSatisfy(SwiftIdentifier.accepts)
        }
        guard let wrong else { return }
        throw ToolingError(
            .invalidConfiguration,
            "Invalid test name \"\(wrong)\". For multiple names, write A,B in place of A|B.")
    }

    /// The names as written, a comma apart: what a test application and the Web's runner read.
    public var written: String { names.joined(separator: ",") }

    /// The SwiftPM expression for a host suite: a class's tests, a class's one test, a
    /// family's conformance test with its numbered parts.
    public func expression(conformance: String) -> String {
        xctest(conformance: conformance).expression
    }

    func xctest(conformance: String? = nil) -> XCTestFilter {
        let pattern = names.map { name in
            let parts = name.unicodeScalars.split(separator: "/").map { NSRegularExpression.escapedPattern(for: String($0)) }
            if parts.count == 2 { return "\\." + parts.joined(separator: "/") + "$" }
            guard let conformance, !TestFilter.isClass(name) else { return "\\." + parts[0] + "/" }
            return "\\." + NSRegularExpression.escapedPattern(for: conformance) + "/test" + parts[0] + "[0-9]*$"
        }
        .joined(separator: "|")
        return XCTestFilter(pattern)
    }

    static func isClass(_ name: String) -> Bool {
        name.unicodeScalars.reversed().starts(with: "Tests".unicodeScalars.reversed())
    }

    static func matchesFamily(_ family: String, method: String) -> Bool {
        let prefix = ("test" + family).unicodeScalars
        let name = method.unicodeScalars
        return name.starts(with: prefix) && name.dropFirst(prefix.count).allSatisfy { (48...57).contains($0.value) }
    }

    /// Whether the names ask for a conformance family, or for the conformance class `conformance` whole.
    public func namesConformance(_ conformance: String) -> Bool {
        names.contains { !$0.unicodeScalars.contains("/") && (!TestFilter.isClass($0) || TestName($0) == TestName(conformance)) }
    }

    /// Whether the names ask for the class `named`, whole or one test of it.
    public func names(class named: String) -> Bool {
        names.contains { TestName($0) == TestName(named) || $0.unicodeScalars.starts(with: (named + "/").unicodeScalars) }
    }
}
