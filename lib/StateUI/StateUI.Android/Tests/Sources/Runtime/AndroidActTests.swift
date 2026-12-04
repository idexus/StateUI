// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidActTests: XCTestCase {
    static var allTests: [(String, (AndroidActTests) -> () throws -> Void)] {
        [
            ("testTheClockAndTheZoneAnswerFromThePlatform", testTheClockAndTheZoneAnswerFromThePlatform),
            ("testFocusPutsTheKeyboardOnTheFieldOfItsHandle", testFocusPutsTheKeyboardOnTheFieldOfItsHandle),
            ("testAPromptsKeyboardIsAFieldsOfItsPurpose", testAPromptsKeyboardIsAFieldsOfItsPurpose),
            ("testAPromptHoldsItsBoundInCharacters", testAPromptHoldsItsBoundInCharacters),
        ]
    }

    /// The clock's day and time of day are acts the host answers from the platform's clock, and the locale names the
    /// user's zone.
    func testTheClockAndTheZoneAnswerFromThePlatform() {
        onMainActor {
            let said = State(wrappedValue: "")
            let host = AndroidRuntime.running { ClockReading(said: said) }
            host.settle { !said.wrappedValue.isEmpty }

            let parts = said.wrappedValue.split(separator: " ")
            XCTAssertEqual(parts.count, 3, said.wrappedValue)
            XCTAssertTrue((0..<24).contains(Int(parts.first ?? "") ?? -1), said.wrappedValue)
            XCTAssertTrue((parts.count > 1 ? Int(parts[1]) ?? 0 : 0) >= 2026, said.wrappedValue)
            XCTAssertFalse(parts.last?.isEmpty ?? true)
        }
    }

    /// A prompt's field offers the keyboard a text field of its purpose offers: a number its decimal point.
    func testAPromptsKeyboardIsAFieldsOfItsPurpose() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    TextField(State(wrappedValue: "").projectedValue).inputPurpose(.numeric)
                    Button("Ask").onClicked(policy: .ignoreWhileRunning) {
                        _ = try await WindowSession().prompt("How many?", accept: "OK", cancel: "No", inputPurpose: .numeric)
                    }
                }
            }
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            let fieldType = { Java.callStaticInt(AndroidDriver.dialogs, Self.fieldInputType) }
            host.settle { fieldType() != -1 }

            XCTAssertEqual(fieldType(), Java.callInt(field.reference, Self.getInputType))
            XCTAssertTrue(Java.frame {
                Java.callStaticBool(
                    AndroidDriver.dialogs, AndroidDriver.answer, .int(AndroidQuestionAnswer.cancel.rawValue), .int(-1),
                    .object(nil))
            })
            host.settle {
                TestWindow.run(for: 10)
                return fieldType() == -1
            }
        }
    }

    /// A prompt's field holds its bound in characters, as every field does: an emoji with its skin tone is one.
    func testAPromptHoldsItsBoundInCharacters() throws {
        try onMainActor {
            let answers = Received<String>()
            let host = AndroidRuntime.running {
                Button("Ask").onClicked(policy: .ignoreWhileRunning) {
                    answers.values.append(
                        try await WindowSession().prompt("Name", accept: "OK", cancel: "No", maximumLength: 3) ?? "nothing")
                }
            }
            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            host.settle { Java.callStaticInt(AndroidDriver.dialogs, Self.fieldInputType) != -1 }

            XCTAssertTrue(Java.frame {
                Java.callStaticBool(
                    AndroidDriver.dialogs, AndroidDriver.answer, .int(AndroidQuestionAnswer.accept.rawValue), .int(-1),
                    .object(Java.string("a👍🏽bc")))
            })
            host.settle {
                TestWindow.run(for: 10)
                return !answers.values.isEmpty
            }
            XCTAssertEqual(answers.values, ["a👍🏽b"])
        }
    }

    @MainActor private static let fieldInputType = Java.staticMethod(AndroidDriver.dialogs, "fieldInputType", "()I")
    @MainActor private static let getInputType = Java.method(JavaAPI.textView, "getInputType", "()I")

    func testFocusPutsTheKeyboardOnTheFieldOfItsHandle() throws {
        try onMainActor {
            let answers = Received<Bool>()
            let host = AndroidRuntime.running { FocusPage(answers: answers) }
            host.layOut()
            let field = try XCTUnwrap(host.views(AndroidTextInputView.self).first)

            try XCTUnwrap(host.views(AndroidButtonView.self).first).click()
            host.settle { !answers.values.isEmpty }

            XCTAssertEqual(answers.values, [true])
            XCTAssertTrue(Java.callBool(field.reference, TestJava.hasFocus))
        }
    }
}

/// A field, and a button that focuses it through its handle.
private struct FocusPage: View {
    @State private var field = Control<TextField>()
    let answers: Received<Bool>

    var body: some View {
        let answers = self.answers
        let field = self.field
        return VStack {
            TextField("").control(field)
            Button("Focus").onClicked(policy: .ignoreWhileRunning) { answers.values.append(try await field.focus()) }
        }
    }
}

/// The clock's time and day and the locale's zone, written into `said` once the page stands.
private struct ClockReading: View {
    @Environment(\.application) private var application
    @Environment(\.locale) private var locale
    let said: State<String>

    var body: some View {
        Text(said.wrappedValue).onCreated {
            let (time, today) = (try await application.clock.now(), try await application.clock.today())
            said.wrappedValue = "\(time.hour) \(today.year) \(locale.timeZone?.identifier ?? "")"
        }
    }
}
