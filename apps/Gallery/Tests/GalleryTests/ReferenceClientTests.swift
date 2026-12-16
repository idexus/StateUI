// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

@MainActor
final class ReferenceClientTests: XCTestCase {
    func testThePublicClientResolvesTheDocumentedReceivers() throws {
        let module = try XCTUnwrap(DocumentationExamplesTests.builtModuleDirectory())
        let sdk = try DocumentationExamplesTests.sdkPath()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = """
            import StateUI

            @MainActor func declarations(
                _ draft: Binding<String>, _ selection: Binding<TextSelection>,
                _ offset: Binding<Point>, _ shown: Binding<Bool>, _ refreshing: Binding<Bool>
            ) {
                _ = TextEditor(draft).selection(selection)
                _ = TextEditor(draft).selection(TextSelection(start: 1, count: 1))
                _ = Toolbar { Button("Clear") {} }.barButtonStyle(.plain)
                _ = ScrollView { Text("Notes") }.scrollOffset(offset).isRefreshing(refreshing)
                _ = SidebarView { Text("Notes") } detail: { Text("Open") }.showsSidebar(shown)
                _ = ItemsView(0..<4) { Text("Row \\($0)") }
                _ = Style<Text>(.toolbarText(.bottom))
                _ = Style<Label>(.toolbarLabel(.bottom))
            }
            """
        let file = folder.appendingPathComponent("PublicClient.swift")
        try Data(source.utf8).write(to: file)
        if let message = DocumentationExamplesTests.compile(file, module: module, sdk: sdk, warningsAsErrors: true) {
            XCTFail(message)
        }
    }
}
