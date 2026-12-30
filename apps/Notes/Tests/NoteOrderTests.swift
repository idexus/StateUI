// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI
import StateUITesting
import XCTest
@testable import NotesUI

@MainActor final class NoteOrderTests: XCTestCase {
    private let shopping = UUID()
    private let ania = UUID()

    // Write the first format literally so a change to SavedNote cannot change the test files too.
    private func folderOfTheFirstVersion() throws -> NoteFolder {
        let folder = try temporaryFolder()
        for (id, startedAt, text) in [(shopping, 600_000_000, "Shopping"), (ania, 600_000_100, "Call Ania")] {
            let file = folder.url.appendingPathComponent("\(id.uuidString).json")
            let json = #"{"text":"\#(text)","id":"\#(id.uuidString)","startedAt":\#(startedAt)}"#
            try Data(json.utf8).write(to: file)
            try setChanged(file, to: startedAt)
        }
        return folder
    }

    private func setChanged(_ file: URL, to seconds: Int) throws {
        let date = Date(timeIntervalSinceReferenceDate: Double(seconds))
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
    }

    func testChangingAnOlderNoteMovesItToTheTopForGood() async throws {
        let folder = try folderOfTheFirstVersion()
        // The clock can move back between edits. The last note written must still come first.
        let later = folder.url.appendingPathComponent("\(ania.uuidString).json")
        try setChanged(later, to: Int(Date().timeIntervalSinceReferenceDate) + 3600)
        let window = try await mainWindow(Notebook(folder: folder), rows: [shopping, ania])
        let older = try window.element("note.\(shopping)")
        let newer = try window.element("note.\(ania)")
        try await older.perform(.activate)
        XCTAssertGreaterThan(try older.frame().y, try newer.frame().y, "Opening a note leaves its place alone")

        try await window.element("note.text").perform(.type("Shopping\nMilk"))
        XCTAssertLessThan(try older.frame().y, try newer.frame().y)
        try window.element("note.text").expect(TextElementContract.text, "Shopping\nMilk")
        try await window.close()

        // A copy can change the file's date. The last edit still decides the order.
        try setChanged(folder.url.appendingPathComponent("\(shopping.uuidString).json"), to: 500_000_000)
        XCTAssertEqual(Notebook(folder: folder).notes.map(\.text), ["Shopping\nMilk", "Call Ania"])
    }

    func testAScrolledListFollowsTheNoteToTheTop() async throws {
        let folder = try temporaryFolder()
        let notes = (1...30).map { number in
            let time = Date(timeIntervalSinceReferenceDate: Double(-number))
            return SavedNote(id: UUID(), startedAt: time, changedAt: time, text: "Note \(number)")
        }
        for note in notes { try folder.write(note) }
        let window = try await mainWindow(Notebook(folder: folder), rows: notes.map(\.id))
        try await window.element("note.\(notes[0].id)").perform(.activate)
        for _ in 1..<notes.count { try await window.perform(KeyPress(.downArrow)) }
        XCTAssertThrowsError(try window.element("note.\(notes[0].id)").frame(), "The list must scroll first")

        try await window.element("note.text").perform(.type("Note 30\nMilk"))
        XCTAssertLessThan(try window.element("note.\(notes[29].id)").frame().y, 20)
        try await window.close()
    }

    func testNotesOfTheFirstVersionOpenByTheTimeTheirFilesChanged() async throws {
        let folder = try folderOfTheFirstVersion()
        XCTAssertEqual(Notebook(folder: folder).notes.map(\.text), ["Call Ania", "Shopping"])
        let file = folder.url.appendingPathComponent("\(shopping.uuidString).json")
        try setChanged(file, to: 600_000_200)
        let original = try Data(contentsOf: file)
        let notebook = Notebook(folder: folder)
        XCTAssertNil(notebook.readingProblem)
        XCTAssertEqual(notebook.notes.map(\.text), ["Shopping", "Call Ania"])
        XCTAssertEqual(try Data(contentsOf: file), original)
    }

    func testNewNoteReturnsToTheBlankOneAfterAnotherWasChanged() async throws {
        let notebook = Notebook(folder: try folderOfTheFirstVersion())
        let window = try await mainWindow(notebook, rows: [shopping, ania])
        try await window.element("notes.new").perform(.activate)
        try await window.element("note.\(shopping)").perform(.activate)
        try await window.element("note.text").perform(.type("Shopping\nMilk"))
        try await window.element("notes.new").perform(.activate)
        XCTAssertEqual(notebook.notes.map(\.title), ["New note", "Shopping", "Call Ania"])
        try window.element("note.text").expect(TextElementContract.text, "")
        try await window.close()
    }
}
