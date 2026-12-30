// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI
import StateUITesting
import XCTest
@testable import NotesUI

extension XCTestCase {
    @MainActor
    func temporaryFolder() throws -> NoteFolder {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("NotesTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return NoteFolder(url: url)
    }
}

@MainActor
func mainWindow(_ notebook: Notebook, rows: [UUID] = []) async throws -> TestWindow {
    var layout = TestLayout(size: Size(width: 800, height: 600))
    for id in rows {
        layout.measure("note.\(id)") { _ in TestMeasure(size: Size(width: 160, height: 20)) }
    }
    return try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) {
        MainPage(notebook: notebook)
    }
}
