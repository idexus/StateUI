// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// A page that asks the host the day and the time of day, and zones' distances from UTC on a winter's and a summer's
/// day; then a zone nobody knows; then a word to a screen reader.
private struct AskingPage: View {
    @Environment(\.application) private var application
    @State private var said = ""

    var body: some View {
        VStack {
            Text(said)
            Button("Time").onClicked(policy: .ignoreWhileRunning) {
                let time = try await application.clock.now()
                let today = try await application.clock.today()
                let tokyo = try await application.clock.utcOffset(of: "Asia/Tokyo")
                let winter = try await application.clock.utcOffset(
                    of: "Europe/Warsaw", on: CalendarDate(year: 2026, month: 1, day: 15))
                let summer = try await application.clock.utcOffset(
                    of: "Europe/Warsaw", on: CalendarDate(year: 2026, month: 7, day: 15))
                said = "\((0..<24).contains(time.hour)) \(today.year >= 2026) \(tokyo.components.seconds / 60) "
                    + "\(winter.components.seconds / 60) \(summer.components.seconds / 60)"
            }
            Button("Nowhere").onClicked(policy: .ignoreWhileRunning) {
                do {
                    _ = try await application.clock.utcOffset(of: "Nowhere/Else")
                    said = "answered"
                } catch {
                    said = "refused"
                }
            }
            Button("Say").onClicked(policy: .ignoreWhileRunning) {
                try await application.announce("done")
                said = "announced"
            }
        }
    }
}

/// A field a button puts the keyboard's focus on, and another takes it off.
private struct FocusPage: View {
    @State private var field = Control<TextField>()
    @State private var words = ""
    @State private var said = ""

    var body: some View {
        VStack {
            Text(said)
            TextField($words).control(field)
            Button("Focus").onClicked(policy: .ignoreWhileRunning) { said = "took \(try await field.focus())" }
            Button("Unfocus").onClicked(policy: .ignoreWhileRunning) {
                try await field.unfocus()
                said = "let go"
            }
        }
    }
}

/// A page whose buttons ask the user each kind of question, saying every answer after the last.
private struct QuestionsPage: View {
    @Environment(\.window) private var window
    @State private var said = ""

    var body: some View {
        VStack {
            Text(said)
            Button("Alert").onClicked(policy: .ignoreWhileRunning) {
                try await window.alert("Saved", message: "The draft is kept")
                said += "alerted; "
            }
            Button("Confirm").onClicked(policy: .ignoreWhileRunning) {
                let accepted = try await window.confirm(
                    "Delete draft?", message: "It goes for good", accept: "Delete", cancel: "Keep")
                said += "confirmed \(accepted); "
            }
            Button("Choose").onClicked(policy: .ignoreWhileRunning) {
                let chosen = try await window.chooseAction(
                    "Share via", among: ["Mail", "Message", "Delete"], destructive: "Delete")
                said += "chose \(chosen ?? "nothing"); "
            }
            Button("Prompt").onClicked(policy: .ignoreWhileRunning) {
                let typed = try await window.prompt("Rename", placeholder: "Name", initialValue: "Draft")
                said += "typed \(typed ?? "nothing"); "
            }
        }
    }
}

/// A prompt bound to one character, its first words an accented letter written in two scalars and another.
private struct BoundPromptPage: View {
    @Environment(\.window) private var window
    @State private var said = ""

    var body: some View {
        VStack {
            Text(said)
            Button("Prompt").onClicked(policy: .ignoreWhileRunning) {
                let typed = try await window.prompt("Initial", initialValue: "e\u{301}x", maximumLength: 1)
                said += "typed \(typed ?? "nothing"); "
            }
        }
    }
}

@MainActor
final class GTKActsTests: XCTestCase {
    /// The host answers the time of day and its zone, and a zone's distance from UTC on the day asked - summer
    /// time included.
    func testTheHostAnswersTheTimeAndTheZones() throws {
        try onUIThread {
            let host = GTKRuntime.running { AskingPage() }

            try host.press("Time")
            host.settle { host.said != "" }

            XCTAssertEqual(host.said, "true true 540 60 120")
        }
    }

    /// A zone the host does not know fails the act, which the caller hears as an error.
    func testAZoneNobodyKnowsIsRefused() throws {
        try onUIThread {
            let host = GTKRuntime.running { AskingPage() }

            try host.press("Nowhere")
            host.settle { host.said != "" }

            XCTAssertEqual(host.said, "refused")
        }
    }

    /// A word to a screen reader is said, and the caller goes on.
    func testAWordToAScreenReaderIsSaid() throws {
        try onUIThread {
            let host = GTKRuntime.running { AskingPage() }

            try host.press("Say")
            host.settle { host.said != "" }

            XCTAssertEqual(host.said, "announced")
        }
    }

    /// A field focused through its handle takes the keyboard, and lets it go when asked - GTK leaves it nowhere.
    func testAFieldTakesTheFocusAndLetsItGo() throws {
        try onUIThread {
            let host = GTKRuntime.running { FocusPage() }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)

            try host.press("Focus")
            host.settle { host.said != "" }
            XCTAssertEqual(host.said, "took true")
            XCTAssertTrue(field.holdsFocus)

            try host.press("Unfocus")
            host.settle { host.said == "let go" }
            XCTAssertFalse(field.holdsFocus)
        }
    }

    /// A question cancelled answers so: a confirmation not accepted, a choice and a prompt nothing; a choice dismissed
    /// by Escape, nothing chosen.
    func testACancelledQuestionAnswersSo() throws {
        try onUIThread {
            let host = GTKRuntime.running { QuestionsPage() }

            // Each answer lands before the next press, as a user's does: a press while the button's run still waits
            // for its answer is ignored, as `.ignoreWhileRunning` says.
            var expected = ""
            for (button, answers, said) in [
                ("Confirm", true, "confirmed false; "), ("Choose", true, "chose nothing; "),
                ("Prompt", true, "typed nothing; "), ("Choose", false, "chose nothing; "),
            ] {
                try host.press(button)
                if answers { try host.answer(.cancel) } else { try host.dismiss() }
                expected += said
                host.settle { host.said == expected }
            }

            XCTAssertEqual(host.said, expected)
        }
    }

    /// A prompt bound to one character holds one whole character - an accented letter, a joined emoji - from its
    /// first words and from what is typed, where GTK's own bound counts Unicode scalars and would split it.
    func testABoundPromptHoldsWholeCharacters() throws {
        try onUIThread {
            let host = GTKRuntime.running { BoundPromptPage() }

            try host.press("Prompt")
            try host.answer(.accept)
            host.settle { host.said.hasSuffix("; ") }
            try host.press("Prompt")
            try host.answer(.accept, typing: "👩🏽‍💻z")
            host.settle { host.said.components(separatedBy: "; ").count == 3 }

            XCTAssertEqual(Array(host.said.unicodeScalars), Array("typed e\u{301}; typed 👩🏽‍💻; ".unicodeScalars))
        }
    }

    /// A prompt's field holds the keyboard as its dialog shows, so the user types at once.
    func testAPromptsFieldTakesTheKeyboard() throws {
        try onUIThread {
            let host = GTKRuntime.running { QuestionsPage() }

            try host.press("Prompt")
            let dialog = try XCTUnwrap(host.dialog)
            let focus = try XCTUnwrap(adw_dialog_get_focus(dialog.of(AdwDialog.self)))

            XCTAssertNotNil(gtk_widget_get_ancestor(focus, gtk_entry_get_type()), "the focus is the field, or its text")
            try host.answer(.cancel)
        }
    }

    /// The kept values' file reads back what was written to it, whatever the words hold.
    func testTheFileReadsBackWhatItKept() {
        onUIThread {
            let file = String(cString: g_get_tmp_dir()) + "/stateui-gtk-tests/kept values.txt"
            let kept = KeptValuesText("com.example.name\tZażółć\\tgęślą\ncom.example.on\ttrue\n")

            XCTAssertTrue(GTKKeptValues.write(kept, to: file))
            XCTAssertEqual(GTKKeptValues.read(file), kept)
            XCTAssertEqual(GTKKeptValues.file(for: "any"), file, "the tests keep their values aside")
        }
    }
}

private extension GTKRuntime {
    /// What the page's first label says.
    var said: String {
        views(GTKTextView.self).first?.text ?? ""
    }

    /// Presses the button of that caption.
    func press(_ caption: String) throws {
        try XCTUnwrap(views(GTKButtonView.self).first { $0.text == caption }).click()
        settle { true }
    }
}

private extension GTKTextFieldView {
    /// Whether the keyboard's focus stands in the field.
    var holdsFocus: Bool {
        guard let root = gtk_widget_get_root(widget), let focus = gtk_root_get_focus(root) else { return false }
        return focus == widget || gtk_widget_is_ancestor(focus, widget) != 0
    }
}
