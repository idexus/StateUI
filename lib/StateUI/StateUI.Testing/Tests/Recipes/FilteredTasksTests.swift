// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class FilteredTasksTests: XCTestCase {
    func testBehavior() async throws {
        let window = try await TestWindow { FilteredTasks() }
        try await window.element("task.1").perform(.toggle)
        try await window.element("pending").perform(.toggle)
        try window.element("task.2").expect(ToggleElementContract.isOn, false)
        try await window.element("pending").perform(.toggle)
        try await window.element("reverse").perform(.activate)
        try window.element("task.1").expect(ToggleElementContract.isOn, true)
        try window.element("task.2").expect(ToggleElementContract.isOn, false)
        try await window.element("pending").perform(.toggle)
        XCTAssertEqual(try window.count("task.1"), 0)
        try await window.element("remove").perform(.activate)
        try await window.element("remove").perform(.activate)
        XCTAssertEqual(try window.count("task.2"), 0)
        try await window.close()
    }
}
