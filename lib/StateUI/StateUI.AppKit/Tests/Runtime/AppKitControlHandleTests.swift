// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A handle's act on a real field: the keyboard goes where the handle is pinned now, and nowhere through a handle
/// the field wears no more.
@MainActor
final class AppKitControlHandleTests: XCTestCase {
    private func settle(_ host: AppKitRuntime, until done: () -> Bool) {
        for _ in 0..<150 {
            guard !done() else { break }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
        }
    }

    /// One standing field through its life with handles: focused through the first; given another, it is the same
    /// native field, the first handle throws and moves no keyboard, the second focuses it; disabled, it answers
    /// false; its handle taken off, it still takes what is typed.
    func testAStandingFieldAnswersThroughTheHandleItWearsNow() throws {
        let kept = KeptHandle()
        let host = AppKitRuntime.running { Rehandled(kept: kept) }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)
        let field = try XCTUnwrap(host.nativeViews(AppKitTextFieldView.self).first)
        let answer = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string }
        func press(_ index: Int, until said: String) {
            buttons[index].clickForTesting()
            settle(host) { answer() == said }
            XCTAssertEqual(answer(), said)
        }
        XCTAssertEqual(buttons.count, 5)

        press(0, until: "took")
        XCTAssertNotNil(field.textField.currentEditor(), "the field holds the keyboard")
        field.window?.makeFirstResponder(nil)

        press(1, until: "rehandled")
        XCTAssertTrue(host.nativeViews(AppKitTextFieldView.self).first === field, "the same native field stands")

        press(2, until: "\(StateUIError.controlOnNoView)")
        XCTAssertNil(field.textField.currentEditor(), "the first handle moved no keyboard")

        press(0, until: "took")
        XCTAssertNotNil(field.textField.currentEditor(), "the handle it wears now reaches it")
        field.window?.makeFirstResponder(nil)

        press(3, until: "disabled")
        press(0, until: "refused")
        XCTAssertNil(field.textField.currentEditor(), "a field that takes no focus answers false")

        press(4, until: "bare")
        XCTAssertTrue(host.nativeViews(AppKitTextFieldView.self).first === field)
        field.typeForTesting("Ada")
        settle(host) { kept.typed == "Ada" }
        XCTAssertEqual(kept.typed, "Ada", "the field wears no handle and still takes what is typed")
        press(0, until: "\(StateUIError.controlOnNoView)")
    }

    /// What a handle offers beyond the focus, on real controls: a field lets the keyboard go, a list brings a row
    /// far out of view to its start, and a page's script answers each call for itself - the second after the first.
    func testAHandlesActsReachTheirNativeControls() throws {
        let host = AppKitRuntime.running { Acting() }
        defer { host.finish() }
        let buttons = host.nativeViews(AppKitButtonView.self)
        let field = try XCTUnwrap(host.nativeViews(AppKitTextFieldView.self).first)
        let answer = { host.nativeViews(AppKitTextView.self).last?.textForTesting.string ?? "" }
        func press(_ index: Int, until said: @escaping (String) -> Bool) {
            buttons[index].clickForTesting()
            settle(host) { said(answer()) }
        }
        XCTAssertEqual(buttons.count, 4)

        press(0) { $0 == "took" }
        XCTAssertNotNil(field.textField.currentEditor())
        press(1) { $0 == "released" }
        XCTAssertEqual(answer(), "released")
        XCTAssertNil(field.textField.currentEditor(), "the field let the keyboard go")

        let list = try XCTUnwrap(host.nativeViews(AppKitCollectionView.self).first)
        XCTAssertEqual(list.enclosingScrollView?.contentView.bounds.origin.y ?? -1, 0, accuracy: 1)
        press(2) { $0 == "scrolled" }
        XCTAssertEqual(answer(), "scrolled")
        settle(host) { (list.enclosingScrollView?.contentView.bounds.origin.y ?? 0) > 1_000 }
        XCTAssertGreaterThan(
            list.enclosingScrollView?.contentView.bounds.origin.y ?? 0, 1_000, "the five hundredth row was brought up")

        settle(host) { host.nativeViews(AppKitTextView.self).dropLast().last?.textForTesting.string == "loaded" }
        press(3) { $0.hasPrefix("counted") }
        XCTAssertEqual(answer(), "counted 1")
        press(3) { $0 == "counted 2" }
        XCTAssertEqual(answer(), "counted 2", "the second call answers for itself, after the first")
    }
}

/// A field, a long list and a page with a counter, each wearing a handle, and what the last act answered.
private struct Acting: View {
    @State private var name = ""
    @State private var answer = "-"
    @State private var loaded = false
    @State private var editor = Control<TextField>()
    @State private var rows = Control<ItemsView<Int>>()
    @State private var browser = Control<WebView>()

    var body: some View {
        VStack {
            TextField($name).control(editor)
            ItemsView(0..<1_000) { Text("Row \($0)") }.control(rows).height(200)
            WebView(html: "<html><body><script>var count = 0</script>counter</body></html>")
                .control(browser).onNavigated { _ in loaded = true }.height(60)
            Button("Focus").onClicked(policy: .ignoreWhileRunning) {
                answer = try await editor.focus() ? "took" : "refused"
            }
            Button("Unfocus").onClicked(policy: .ignoreWhileRunning) {
                try await editor.unfocus()
                answer = "released"
            }
            Button("Row 500").onClicked(policy: .ignoreWhileRunning) {
                try await rows.scroll(to: 500, alignment: .start)
                answer = "scrolled"
            }
            Button("Count").onClicked(policy: .ignoreWhileRunning) {
                do {
                    answer = "counted " + (try await browser.evaluateJavaScript("count += 1; count"))
                } catch {
                    answer = "\(error)"
                }
            }
            Text(loaded ? "loaded" : "loading")
            Text(answer)
        }
    }
}

/// What the test keeps of the view: the handle it wore first, and the words typed into its field.
@MainActor
private final class KeptHandle {
    var first: Control<TextField>?
    var typed = ""
}

/// A field wearing the handle its view keeps, with buttons that focus it, give it another handle, focus through
/// the first, disable it and take its handle off; and what the last of them answered.
private struct Rehandled: View {
    let kept: KeptHandle
    @State private var name = ""
    @State private var answer = "-"
    @State private var enabled = true
    @State private var worn = true
    @State private var editor = Control<TextField>()

    var body: some View {
        VStack {
            if worn {
                TextField($name).id("editor").isEnabled(enabled).control(editor)
            } else {
                TextField($name).id("editor").isEnabled(enabled).onTextChanged { kept.typed = $0 }
            }
            Button("Focus").onClicked(policy: .ignoreWhileRunning) {
                do {
                    answer = try await editor.focus() ? "took" : "refused"
                } catch {
                    answer = "\(error)"
                }
            }
            Button("Another handle").onClicked {
                kept.first = editor
                editor = Control<TextField>()
                answer = "rehandled"
            }
            Button("Focus through the first").onClicked(policy: .ignoreWhileRunning) {
                do {
                    answer = try await kept.first?.focus() == true ? "took through the first" : "refused"
                } catch {
                    answer = "\(error)"
                }
            }
            Button("Disable").onClicked {
                enabled = false
                answer = "disabled"
            }
            Button("Take the handle off").onClicked {
                enabled = true
                worn = false
                answer = "bare"
            }
            Text(answer)
        }
    }
}
#endif
