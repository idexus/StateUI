// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import GalleryUI
import StateUI
import StateUITesting
import XCTest

/// A handle as an application writes it: fourteen pages, each keeping the handle of a control and calling the
/// control through it. They are compiled with this target, so a page that stops compiling fails the build; each is
/// then shown in a test's window, and the last is driven as its user drives it.
@MainActor
final class ControlClientTests: XCTestCase {
    /// Every page is described and shown without a complaint about its handles.
    func testEveryPageIsShown() async throws {
        let model = EditorActions()
        let pages: [@MainActor () -> any View] = [
            { EditorWorkspace() }, { NameForm() }, { SharedTextEditors() }, { ConditionalField() }, { NumberList() },
            { Conversation() }, { CityMap() }, { BrowserPage() }, { MovingCard() }, { BoardPage() }, { RatingPage() },
            { SearchFormPage(form: SearchForm()) }, { WindowEditor(actions: model) },
        ]
        for page in pages {
            let window = try await TestWindow(motionLaw: .none) { AnyView(page()) }
            try await window.close()
        }
    }

    /// The conversation opens at its last message, and a message appended is scrolled to as well: the scroll each
    /// asks for reaches the list through its handle, and no handler fails.
    func testTheConversationScrollsToItsLastMessage() async throws {
        let window = try await TestWindow(motionLaw: .none) { Conversation() }
        XCTAssertEqual(try window.count("message.150"), 1, "the last message, reached by the scroll it opens with")
        XCTAssertEqual(try window.count("message.101"), 0, "the first, scrolled away")
        try await window.element("conversation.append").perform(.activate)
        try await window.flush()
        XCTAssertEqual(try window.count("message.151"), 1, "the message appended, scrolled to")
        XCTAssertEqual(window.complaints.filter { $0.code == .handlerFailed }.count, 0)
        try window.checkForUnhandledErrors()
        try await window.close()
    }

    /// A model keeps the handle of each window's field, and a window's field reaches the model as it is made.
    func testAWindowsFieldReachesTheModelThatKeepsItsHandle() async throws {
        let model = EditorActions()
        let window = try await TestWindow(motionLaw: .none) { WindowEditor(actions: model) }

        XCTAssertEqual(model.attached, 1, "the field's handle is the model's as the field is made")
        try await window.close()
        XCTAssertEqual(model.attached, 0, "and no more once it leaves")
    }

    /// Words typed into the field a handle is pinned on reach the state the field is bound to, and the view
    /// automation knows by its identifier shows the same words.
    func testTypingIntoTheMountedField() async throws {
        let text = State("")
        let page = LookupPage(name: text.projectedValue)
        let window = try await TestWindow(motionLaw: .none) { page }

        let field = try window.element(page.nameField)
        try await field.perform(.type("Ada"))
        XCTAssertEqual(text.wrappedValue, "Ada")
        XCTAssertEqual(try window.element("editor.name").value(TextElementContract.text), "Ada")
        try await window.close()
    }
}

// MARK: - A field, a list and a browser under one bar

private struct EditorWorkspace: View {
    @State private var draft = ""
    @State private var editor = Control<TextField>()
    @State private var rows = Control<ItemsView<Int>>()
    @State private var browser = Control<WebView>()

    var body: some View {
        VStack {
            TextField($draft).placeholder("Draft").control(editor)
            ItemsView(0..<100) { Text("Row \($0)") }
                .control(rows)
                .height(180)
            WebView("https://example.com").height(200).control(browser)
        }
        .toolbar {
            Button("Edit", policy: .ignoreWhileRunning) {
                _ = try await editor.focus()
            }
            Button("Row 50", policy: .cancelPrevious) {
                try await rows.scroll(to: 50, alignment: .start)
            }
            Button("Reload", policy: .ignoreWhileRunning) {
                try await browser.reload()
            }
        }
    }
}

// MARK: - Focus and the keyboard: a child calls the field

private struct NameForm: View {
    @State private var name = ""
    @State private var focused = false
    @State private var message = ""
    @Environment(\.window) private var window
    @State private var editor = Control<TextField>()

    var body: some View {
        VStack {
            TextField($name).control(editor).isFocused(into: $focused)
            FocusButtons(field: editor, message: $message)
            Text(focused ? "Editing" : "Idle")
            Text(message)
        }
        .toolbar {
            Button("Dismiss keyboard", policy: .ignoreWhileRunning) {
                _ = try await window.hideOnScreenKeyboard()
            }
        }
    }
}

private struct FocusButtons: View {
    let field: Control<TextField>
    @Binding var message: String

    var body: some View {
        HStack {
            Button("Edit", policy: .ignoreWhileRunning) {
                let accepted = try await field.focus()
                message = accepted ? "Ready to type" : "Focus declined"
            }
            Button("Finish", policy: .ignoreWhileRunning) {
                try await field.unfocus()
            }
        }
    }
}

// MARK: - Fields added and reordered over one text

private struct SharedTextEditors: View {
    @State private var name = ""
    @State private var ids = [1, 2]

    var body: some View {
        VStack {
            ForEach(ids) { id in
                SharedTextRow(id: id, name: $name)
            }
            Button("Add field") { ids.append((ids.max() ?? 0) + 1) }
            Button("Reverse order") { ids.reverse() }
        }
    }
}

private struct SharedTextRow: View {
    let id: Int
    @Binding var name: String
    @State private var editor = Control<TextField>()

    var body: some View {
        HStack {
            TextField($name).id("editor").control(editor)
            Button("Edit \(id)", policy: .ignoreWhileRunning) {
                _ = try await editor.focus()
            }
        }
    }
}

// MARK: - A conditional field, and one handle on two

private struct ConditionalField: View {
    @State private var showFirst = true
    @State private var showSecond = false
    @State private var text = ""
    @State private var result = ""
    @State private var editor = Control<TextField>()

    var body: some View {
        VStack {
            Toggle("First field", isOn: $showFirst).kind(.switch)
            Toggle("Second field", isOn: $showSecond).kind(.switch)
            if showFirst { TextField($text).id("first").placeholder("First").control(editor) }
            if showSecond { TextField($text).id("second").placeholder("Second").control(editor) }
            Button("Focus", policy: .ignoreWhileRunning) {
                do {
                    let accepted = try await editor.focus()
                    result = accepted ? "Focused" : "Declined"
                } catch {
                    result = String(describing: error)
                }
            }
            Text(result)
        }
    }
}

// MARK: - Rows selected, and the list scrolled

private struct NumberList: View {
    @State private var selected: Set<Int> = []
    @State private var list = Control<ItemsView<Int>>()

    var body: some View {
        VStack {
            HStack {
                Button("Top", policy: .cancelPrevious) {
                    try await list.scroll(to: 0, alignment: .start)
                }
                Button("Row 500", policy: .cancelPrevious) {
                    try await list.scroll(to: 500, alignment: .start)
                }
                Button("Clear selection") { selected = [] }
            }
            ItemsView(0..<1_000) { Text("Row \($0)") }
                .selection($selected)
                .control(list)
                .height(260)
        }
    }
}

// MARK: - A conversation scrolled as it opens, and at each new message

private struct Conversation: View {
    @State private var messageIDs = Array(101...150)
    @State private var list = Control<ItemsView<Int>>()

    var body: some View {
        VStack {
            ItemsView(messageIDs) { Text("Message \($0)").accessibilityIdentifier("message.\($0)") }
                .control(list)
                .height(260)
                .onCreated { try await revealLast() }
                .onChanged(messageIDs.count, policy: .cancelPrevious) {
                    try await revealLast()
                }
            Button("Append", action: append)
                .accessibilityIdentifier("conversation.append")
        }
    }

    private func append() {
        messageIDs.append((messageIDs.last ?? 100) + 1)
    }

    private func revealLast() async throws {
        if let id = messageIDs.last {
            try await list.scroll(to: id, alignment: .end)
        }
    }
}

// MARK: - A map, and the way back to its city

private struct CityMap: View {
    private let city = MapRegion(
        center: MapLocation(latitude: 50.0617, longitude: 19.9373),
        radiusMeters: 1_500
    )
    @State private var map = Control<Map>()

    var body: some View {
        VStack {
            Map(region: city).control(map).height(300)
            Button("Return to Kraków", policy: .cancelPrevious) {
                try await map.show(city)
            }
        }
    }
}

// MARK: - A web view: history, reload, and what a script answers

private struct BrowserPage: View {
    @State private var canGoBack = false
    @State private var canGoForward = false
    @State private var title = ""
    @State private var browser = Control<WebView>()

    var body: some View {
        VStack {
            WebView("https://example.com")
                .control(browser)
                .canGoBack(into: $canGoBack)
                .canGoForward(into: $canGoForward)
                .height(300)
            Text(title)
            Button("Read title", policy: .ignoreWhileRunning) {
                title = try await browser.evaluateJavaScript("document.title")
            }
        }
        .toolbar {
            Button("Back", policy: .ignoreWhileRunning) {
                try await browser.goBack()
            }.isEnabled(canGoBack)
            Button("Forward", policy: .ignoreWhileRunning) {
                try await browser.goForward()
            }.isEnabled(canGoForward)
            Button("Reload", policy: .ignoreWhileRunning) {
                try await browser.reload()
            }
        }
    }
}

// MARK: - Geometry: one reading while a view moves

private struct MovingCard: View {
    @State private var large = false
    @State private var liveFrame = Rect(x: 0, y: 0, width: 0, height: 0)
    @State private var reading = ""
    @State private var card = Control<Rectangle>()

    var body: some View {
        VStack {
            Rectangle().control(card).width(80).height(48)
                .scale(large ? 1.4 : 1)
                .motionLaw(.eased(.milliseconds(900)))
                .samples(\.presentationFrame, into: $liveFrame)
            Button("Resize") { large.toggle() }
            Button("Read now", policy: .ignoreWhileRunning) {
                let sample = try await card.presentationSample()
                reading = "Width \(sample.presentationFrame.width), scale \(sample.scaleX)"
            }
            Text("Live width \(liveFrame.width)")
            Text(reading)
        }
    }
}

// MARK: - A change of a panel's presentation, and of the whole board's

private struct BoardPage: View {
    @State private var dimmed = false
    @State private var shifted = false
    @State private var status = ""
    @State private var board = Control<Stack>()

    var body: some View {
        VStack {
            VStack {
                Text("Draft").translationX(shifted ? 36 : 0)
            }
            .control(board)
            .opacity(dimmed ? 0.4 : 1)
            .motionLaw(.eased(.milliseconds(600)))
            Button("Move and dim", policy: .cancelPrevious) {
                try await observe {
                    shifted.toggle()
                    dimmed.toggle()
                }
            }
            Text(status)
        }
    }

    private func observe(_ writes: () -> Void) async throws {
        let change = try board.presentationChange(writes)
        guard try await change.applied() == .applied else {
            status = "Not presented"
            return
        }
        status = "Moving"
        switch try await change.settled() {
        case .settled: status = "Settled"
        case .interrupted(let reasons): status = "Interrupted: \(reasons)"
        case .notPresented: status = "Not presented"
        }
    }
}

// MARK: - An application's own control: a rating, and one flash (`Control<RatingBar>.flash()`, RatingBar.swift)

private struct RatingPage: View {
    @State private var score = 3.0
    @State private var rating = Control<RatingBar>()

    var body: some View {
        VStack {
            RatingBar($score).control(rating)
            Button("Flash", policy: .ignoreWhileRunning) {
                try await rating.flash()
            }
        }
    }
}

// MARK: - A model keeps a field's words and its handle

@MainActor
private final class SearchForm {
    @State var query = ""
    @State private var editor = Control<SearchField>()

    var queryField: Control<SearchField> { editor }

    func beginEditing() async throws -> Bool {
        try await editor.focus()
    }
}

private struct SearchFormPage: View {
    let form: SearchForm

    var body: some View {
        SearchField(form.$query).control(form.queryField)
    }
}

// MARK: - A model called from outside, with a window's field each

@MainActor
private final class EditorActions {
    enum Failure: Error { case noEditor }

    private var fields: [ObjectIdentifier: Control<TextField>] = [:]

    /// How many windows' fields it keeps.
    var attached: Int { fields.count }

    func attach(_ field: Control<TextField>, to window: WindowSession) {
        fields[ObjectIdentifier(window)] = field
    }

    func detach(_ field: Control<TextField>, from window: WindowSession) {
        let key = ObjectIdentifier(window)
        if fields[key] === field {
            fields.removeValue(forKey: key)
        }
    }

    func focusEditor(in window: WindowSession) async throws -> Bool {
        guard let field = fields[ObjectIdentifier(window)] else { throw Failure.noEditor }
        return try await field.focus()
    }
}

private struct WindowEditor: View {
    let actions: EditorActions
    @Environment(\.window) private var window
    @State private var draft = ""
    @State private var editor = Control<TextField>()

    var body: some View {
        TextField($draft).control(editor)
            .onCreated { [editor, window] in actions.attach(editor, to: window) }
            .onChanged(ObjectIdentifier(editor)) { [editor, window] in
                actions.attach(editor, to: window)
            }
            .onDestroying { [editor, window] in actions.detach(editor, from: window) }
    }
}

// MARK: - An application's test: a field found and typed into

private struct LookupPage: View {
    @Binding var name: String
    @State private var editor = Control<TextField>()

    var nameField: Control<TextField> { editor }

    var body: some View {
        TextField($name)
            .control(editor)
            .accessibilityIdentifier("editor.name")
    }
}
