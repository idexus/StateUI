// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidCompositionBoundTests: XCTestCase {
    static var allTests: [(String, (AndroidCompositionBoundTests) -> () throws -> Void)] {
        [("testFinishCompositionAppliesTheBoundBeforeReportingTheCaret", testFinishCompositionAppliesTheBoundBeforeReportingTheCaret)]
    }

    func testFinishCompositionAppliesTheBoundBeforeReportingTheCaret() throws {
        try onMainActor {
            let words = State(wrappedValue: "")
            var told: [TextSelection] = []
            let host = AndroidRuntime.running {
                TextField(words.projectedValue).maximumLength(4).onSelectionChanged { told.append($0) }
            }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            let compose = Java.method(AndroidDriver.inputConnection, "setComposingText", "(Ljava/lang/CharSequence;I)Z")
            let finish = Java.method(AndroidDriver.inputConnection, "finishComposingText", "()Z")
            Java.frame {
                let info = Java.new(AndroidDriver.editorInfo, AndroidDriver.newEditorInfo)
                guard let input = Java.callObject(
                    field.reference, AndroidDriver.onCreateInputConnection, .object(info.reference))
                else { return XCTFail("Missing input connection") }
                told.removeAll()
                _ = Java.callBool(input, compose, .object(Java.string("zhongguo")), .int(1))
                host.runtime.pump.turn()
                XCTAssertEqual(field.text, "zhongguo")
                XCTAssertEqual(told, [])
                _ = Java.callBool(input, finish)
                host.runtime.pump.turn()
                XCTAssertEqual(field.text, "zhon")
                XCTAssertEqual(words.wrappedValue, "zhon")
                XCTAssertEqual(told, [TextSelection(start: 4)], "Report the accepted caret once")
            }
        }
    }
}
