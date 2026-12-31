// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest
@testable import NotesUI

@MainActor final class MainPageTests: XCTestCase {
    func testANoteIsFoundAndContinuedAfterStartingAgain() async throws {
        let folder = try temporaryFolder()
        let first = try await mainWindow(Notebook(folder: folder))
        try await first.element("notes.new").perform(.activate)
        try await first.element("note.text").perform(.type("Shopping\nMilk"))
        try await first.close()

        let reopened = Notebook(folder: folder)
        let shopping = try XCTUnwrap(reopened.notes.first)
        let second = try await mainWindow(reopened, rows: [shopping.id])
        try second.element("notes.noneOpen").expect(TextElementContract.text, "Choose a note, or press New note.")
        let row = try second.element("note.\(shopping.id)")
        try row.expect(TextElementContract.text, "Shopping")
        try await row.perform(.activate)
        try second.element("note.text").expect(TextElementContract.text, "Shopping\nMilk")
        try await second.element("note.text").perform(.type("Shopping\nMilk\nBread"))
        try await second.close()

        XCTAssertEqual(Notebook(folder: folder).notes.map(\.text), ["Shopping\nMilk\nBread"])
    }

    func testEveryChangeIsOnTheDiskAtOnce() async throws {
        let folder = try temporaryFolder()
        let window = try await mainWindow(Notebook(folder: folder))
        try await window.element("notes.new").perform(.activate)
        for words in ["M", "Mi", "Milk", ""] {
            try window.element("note.text").send(.type(words))
            try await window.flush()
            XCTAssertEqual(try folder.read().notes.map(\.text), [words])
        }
        try await window.close()
    }

    func testANewNoteIsReadyToTypeInAndLeavesTheOthersAlone() async throws {
        let folder = try temporaryFolder()
        let notebook = Notebook(folder: folder)
        let window = try await mainWindow(notebook)
        try window.element("notes.noneOpen")
            .expect(TextElementContract.text, "No notes yet. Press New note to write one.")
        for words in ["Milk", "Bread"] {
            try await window.element("notes.new").perform(.activate)
            XCTAssertTrue(try window.element("note.text").hasFocus())
            try window.element("note.text").expect(TextElementContract.text, "")
            try await window.element("note.text").perform(.type(words))
        }
        XCTAssertEqual(notebook.notes.map(\.title), ["Bread", "Milk"])
        XCTAssertEqual(Notebook(folder: folder).notes.map(\.title), ["Bread", "Milk"])
        try await window.close()
    }

    func testPressingNewNoteAgainKeepsOneBlankNote() async throws {
        let folder = try temporaryFolder()
        let notebook = Notebook(folder: folder)
        let window = try await mainWindow(notebook)
        try await window.element("notes.new").perform(.activate)
        try await window.element("notes.new").perform(.activate)
        XCTAssertEqual(notebook.notes.map(\.title), ["New note"])
        XCTAssertTrue(try folder.read().notes.isEmpty)
        try await window.close()
    }

    func testTheListNamesANoteByItsFirstLineWithWords() async {
        XCTAssertEqual(Note(text: "\n  \n  Milk \nBread").title, "Milk")
        XCTAssertEqual(Note(text: " \n").title, "New note")
    }

    func testTwoWindowsWriteTheSameNote() async throws {
        let folder = try temporaryFolder()
        let app = try await TestApplication { NotesApp(notebook: Notebook(folder: folder)) }
        let first = try app.firstWindow()
        // The unmeasured list cannot finish scrolling. Opening the second window advances the first press.
        try first.element("notes.new").send(.activate)
        let second = try await app.openWindow()
        try await second.element("notes.new").perform(.activate)
        try await second.element("note.text").perform(.type("Milk"))
        try first.element("note.text").expect(TextElementContract.text, "Milk")
        try await first.element("note.text").perform(.type("Milk and bread"))
        try await app.close()
        XCTAssertEqual(try folder.read().notes.map(\.text), ["Milk and bread"])
    }
}
