// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidSheetFocusTests: XCTestCase {
    static var allTests: [(String, (AndroidSheetFocusTests) -> () throws -> Void)] {
        [("testAnEditorInAnArrangementSheetKeepsFocusWhenSqueezed", testAnEditorInAnArrangementSheetKeepsFocusWhenSqueezed)]
    }

    func testAnEditorInAnArrangementSheetKeepsFocusWhenSqueezed() throws {
        try onMainActor {
            let driver = AndroidDriver()
            defer { driver.close() }
            let shows = State(wrappedValue: false)
            let height = State(wrappedValue: 80.0)
            let focused = State(wrappedValue: false)
            let tree = driver.start(clock: nil, reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Under")
                } destination: { _ in Text("Next") }
                .sheet(isPresented: shows.projectedValue) {
                    VStack {
                        Button("Other") {}
                        TextEditor("Draft").height(height.wrappedValue)
                            .isFocused(into: focused.projectedValue).id("draft")
                    }.width(240).height(200)
                }
            }
            shows.wrappedValue = true
            for _ in 0..<50 {
                guard tree.root?.first(id: .named("draft")) == nil else { break }
                driver.step()
            }
            let stack = try XCTUnwrap(tree.root?.first(type: .navigationStack))
            let sheet = try XCTUnwrap(stack.slots.first { $0.type == .sheet })
            let draft = try XCTUnwrap(sheet.first(id: .named("draft")))
            let editor = try XCTUnwrap((draft.native as? AndroidElement)?.view as? AndroidTextInputView)
            for _ in 0..<50 {
                guard editor.frame.height <= 0 else { break }
                driver.step()
            }
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            for _ in 0..<10 { driver.step() }
            XCTAssertTrue(focused.wrappedValue)
            height.wrappedValue = 0
            for _ in 0..<10 { driver.step() }
            XCTAssertEqual(editor.frame.height, 0)
            XCTAssertTrue(focused.wrappedValue, "An incidental loss must stay silent in a sheet too")
            height.wrappedValue = 80
            for _ in 0..<10 { driver.step() }
            XCTAssertGreaterThan(editor.frame.height, 0)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.hasFocus))
        }
    }
}
