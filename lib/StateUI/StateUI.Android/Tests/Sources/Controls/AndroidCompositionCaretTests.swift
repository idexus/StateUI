// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidCompositionCaretTests: XCTestCase {
    static var allTests: [(String, (AndroidCompositionCaretTests) -> () throws -> Void)] {
        [("testFinishingNothingDoesNotReportTheProgramsCaret", testFinishingNothingDoesNotReportTheProgramsCaret)]
    }

    func testFinishingNothingDoesNotReportTheProgramsCaret() throws {
        try onMainActor {
            let words = State(wrappedValue: "A")
            var reported: [TextSelection] = []
            let host = AndroidRuntime.running {
                TextField(words.projectedValue).onSelectionChanged { reported.append($0) }
            }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            let finish = Java.method(AndroidDriver.inputConnection, "finishComposingText", "()Z")
            Java.frame {
                let info = Java.new(AndroidDriver.editorInfo, AndroidDriver.newEditorInfo)
                guard let input = Java.callObject(
                    field.reference, AndroidDriver.onCreateInputConnection, .object(info.reference))
                else { return XCTFail("Missing input connection") }
                reported.removeAll()
                words.wrappedValue = "Updated"
                host.runtime.pump.turn()
                XCTAssertEqual(field.text, "Updated")
                XCTAssertEqual(reported, [])
                _ = Java.callBool(input, finish)
                host.runtime.pump.turn()
                XCTAssertEqual(reported, [], "No composition was started and the user never moved the caret")
                _ = Java.callBool(input, AndroidDriver.setSelection, .int(1), .int(1))
                host.runtime.pump.turn()
                XCTAssertEqual(reported, [TextSelection(start: 1)])
            }
        }
    }
}
