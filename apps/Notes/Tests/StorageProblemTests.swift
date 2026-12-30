// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI
import StateUITesting
import XCTest
@testable import NotesUI

@MainActor final class StorageProblemTests: XCTestCase {
    func testAFailedSaveSaysSoKeepsTheWordsAndCanBeTriedAgain() async throws {
        let folder = try temporaryFolder()
        let window = try await mainWindow(Notebook(folder: folder))
        try await window.element("notes.new").perform(.activate)
        try await window.element("note.text").perform(.type("Milk"))
        XCTAssertEqual(try window.count("note.savingProblem"), 0)

        // A file in the test folder's place prevents saving even when the test can write anywhere.
        try FileManager.default.removeItem(at: folder.url)
        try Data().write(to: folder.url)
        try await window.element("note.text").perform(.type("Milk and bread"))
        XCTAssertEqual(try window.count("note.savingProblem"), 1)
        try window.element("note.text").expect(TextElementContract.text, "Milk and bread")

        try FileManager.default.removeItem(at: folder.url)
        try await window.element("note.saveAgain").perform(.activate)
        XCTAssertEqual(try window.count("note.savingProblem"), 0)
        XCTAssertEqual(try folder.read().notes.map(\.text), ["Milk and bread"])
        try await window.close()
    }

    func testAnUnreadableFileIsNamedAndLeftAloneWhileTheOtherNotesOpen() async throws {
        let folder = try temporaryFolder()
        let note = SavedNote(id: UUID(), startedAt: Date(), text: "Milk")
        try folder.write(note)
        let damaged = folder.url.appendingPathComponent("damaged.json")
        try Data("half a note".utf8).write(to: damaged)
        let duplicate = folder.url.appendingPathComponent("copy.json")
        let copy = try JSONEncoder().encode(note)
        try copy.write(to: duplicate)

        let notebook = Notebook(folder: folder)
        let window = try await mainWindow(notebook)
        let problem = try XCTUnwrap(window.element("notes.readingProblem").value(TextElementContract.text))
        XCTAssertTrue(problem.contains("damaged.json"), problem)
        XCTAssertTrue(problem.contains("copy.json"), problem)
        XCTAssertEqual(notebook.notes.map(\.title), ["Milk"])
        try await window.element("notes.new").perform(.activate)
        try await window.element("note.text").perform(.type("Bread"))
        XCTAssertEqual(try Data(contentsOf: damaged), Data("half a note".utf8))
        XCTAssertEqual(try Data(contentsOf: duplicate), copy)
        try await window.close()
    }
}
