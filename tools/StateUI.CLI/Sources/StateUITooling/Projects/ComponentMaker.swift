// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// A component follows the checkout's tested package and platform dependencies.
enum ComponentMaker {
    // Swift rejects these words after a bare `import`. Contextual keywords such as `actor` work there.
    private static let reservedImportNames: Set<String> = [
        "Any", "Self", "as", "associatedtype", "break", "case", "catch", "class", "continue", "default",
        "defer", "deinit", "do", "else", "enum", "extension", "fallthrough", "false", "fileprivate", "for",
        "func", "guard", "if", "import", "in", "init", "inout", "internal", "is", "let", "nil", "operator",
        "precedencegroup", "private", "protocol", "public", "repeat", "rethrows", "return", "self", "static",
        "struct", "subscript", "super", "switch", "throw", "throws", "true", "try", "typealias", "var", "where", "while",
    ]

    static func make(_ name: String, in parent: URL, from library: URL) throws -> URL {
        if let problem = ApplicationMaker.problem(with: name) { throw ToolingError(.invalidName, problem) }
        guard !reservedImportNames.contains(name) else {
            throw ToolingError(.invalidName, "'\(name)' is a Swift keyword. Choose a component name you can import without backticks.")
        }
        guard !["StateUIRoot", "StateUITesting", "StateUIFoundation", "XCTest", "Swift"].contains(name) else {
            throw ToolingError(.invalidName, "\(name) already names a dependency.")
        }
        guard let checkout = Checkout.library(at: RealPath.lexical(library)) else {
            throw ToolingError(.projectNotFound, "No StateUI checkout at \(library.path).")
        }
        let template = checkout.root.appendingPathComponent("lib/Extensions/CapacityKit/Package.swift")
        return try ApplicationMaker.stage(name, in: parent) { staging in
            func write(_ path: String, _ text: String) throws {
                let file = staging.appendingPathComponent(path)
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data((text + "\n").utf8).write(to: file)
            }
            let manifest = try String(contentsOf: template, encoding: .utf8)
            try write("Package.swift", manifest.replacingOccurrences(of: "CapacityKit", with: name))
            for (file, text) in try ApplicationManifest.naming(checkout.root, in: staging) {
                try Data(text.utf8).write(to: file)
            }
            try write("Sources/\(name)/Views/Caption.swift", """
            import StateUI

            /// A short caption for a value.
            public struct Caption: View {
                private let text: String

                /// Displays the supplied text.
                public init(_ text: String) { self.text = text }

                /// The caption as a single line.
                public var body: some View { Text(text).maximumLines(1) }
            }
            """)
            try write("Tests/\(name)Tests/CaptionTests.swift", """
            import \(name)
            import StateUI
            import StateUITesting
            import XCTest

            @MainActor final class CaptionTests: XCTestCase {
                func testCaptionShowsItsText() async throws {
                    let window = try await TestWindow { Caption("Ready").accessibilityIdentifier("caption") }
                    try window.element("caption").expect(TextElementContract.text, "Ready")
                    try await window.close()
                }
            }
            """)
            try write("README.md", """
            # \(name)

            From this folder, run `stateui test run --suite \(name)`.

            In a sibling app's Package.swift, add `.package(path: "../\(name)")`
            to the package dependencies and `"\(name)"` to the UI target dependencies.
            Write `import \(name)` and place `Caption("Ready")` in a view.
            Keep the app and component on the same StateUI checkout.
            """)
            try write(".gitignore", ".build/\n.swiftpm/\n.stateui/")
        }
    }
}
