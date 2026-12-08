// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidAccessibilityTests: XCTestCase {
    static var allTests: [(String, (AndroidAccessibilityTests) -> () throws -> Void)] {
        [
            ("testAViewSaysWhatAssistiveTechnologyMeets", testAViewSaysWhatAssistiveTechnologyMeets),
            ("testWordsTakenAwayLeaveTheViewsOwn", testWordsTakenAwayLeaveTheViewsOwn),
            ("testATextAStateMakesAHeadingIsMetAsOne", testATextAStateMakesAHeadingIsMetAsOne),
        ]
    }

    /// The name a test finds a view by, the words read for it and its hint, a heading, and whether it - or it
    /// and everything in it - is met; a view that says nothing is as it is of itself: a text is met, a layout
    /// as Android decides.
    func testAViewSaysWhatAssistiveTechnologyMeets() {
        onMainActor {
            let host = AndroidRuntime.running {
                VStack {
                    Text("Save")
                        .accessibilityIdentifier("save")
                        .accessibilityLabel("Save the file")
                        .accessibilityHint("Writes it to disk")
                        .accessibilityHeading(.h2)
                    Text("Hidden").accessibilityPresence(.hidden)
                    Text("Met").accessibilityPresence(.element)
                    VStack { Text("Inside") }.accessibilityPresence(.hiddenWithContents)
                    Text("Plain")
                }
            }

            XCTAssertEqual(host.views(AndroidTextView.self).map(TestAccessibility.describe), [
                "id save, label Save the file, hint Writes it to disk, heading, met", "hidden", "met", "met", "met",
            ])
            XCTAssertEqual(host.views(AndroidStackView.self).map(TestAccessibility.describe), ["", "hidden with children"])
        }
    }

    /// Words taken away leave the view's own: its words read, no hint, no name, met as a text is.
    func testWordsTakenAwayLeaveTheViewsOwn() {
        onMainActor {
            let said = State(wrappedValue: true)
            let host = AndroidRuntime.running {
                if !said.wrappedValue { return Text("Save") }
                return Text("Save")
                    .accessibilityIdentifier("save")
                    .accessibilityLabel("Save the file")
                    .accessibilityHint("Writes it to disk")
                    .accessibilityPresence(.hidden)
            }

            said.wrappedValue = false
            host.runtime.pump.turn()

            XCTAssertEqual(host.views(AndroidTextView.self).map(TestAccessibility.describe), ["met"])
        }
    }

    /// A text a state makes a heading is met as one, and as words again once the state says none - the same view,
    /// what it says written again.
    func testATextAStateMakesAHeadingIsMetAsOne() {
        onMainActor {
            let heading = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                Text("Drawn large").accessibilityHeading(heading.wrappedValue ? .h1 : .none)
            }
            let text = host.views(AndroidTextView.self).first
            XCTAssertEqual(host.views(AndroidTextView.self).map(TestAccessibility.describe), ["met"], "made plain")

            heading.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(host.views(AndroidTextView.self).map(TestAccessibility.describe), ["heading, met"])
            XCTAssertTrue(host.views(AndroidTextView.self).first === text, "the same view")

            heading.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertEqual(host.views(AndroidTextView.self).map(TestAccessibility.describe), ["met"], "words again")
        }
    }
}

/// What assistive technology meets of a view, as words: `TestAccessibility.java`.
@MainActor
enum TestAccessibility {
    private static let owner = Java.findClass("stateui/android/test/TestAccessibility")
    private static let describing = Java.staticMethod(owner, "describe", "(Landroid/view/View;)Ljava/lang/String;")

    static func describe(_ view: AndroidView) -> String {
        Java.frame { Java.callStaticObject(owner, describing, .object(view.reference)).map { Java.text($0) } ?? "" }
    }

    /// One of the words assistive technology meets of `view` - "label", "hint", "id", "kind", "value" - or nothing.
    static func word(_ name: String, of view: AndroidView) -> String? {
        Java.frame {
            Java.callStaticObject(owner, wording, .object(view.reference), .object(Java.string(name))).map { Java.text($0) }
        }
    }

    private static let wording = Java.staticMethod(
        owner, "word", "(Landroid/view/View;Ljava/lang/String;)Ljava/lang/String;")

    static func setProgress(_ value: Double, on view: AndroidView) -> Bool {
        Java.callStaticBool(owner, setProgressAction, .object(view.reference), .float(Float(value)))
    }

    private static let setProgressAction = Java.staticMethod(owner, "setProgress", "(Landroid/view/View;F)Z")

    /// Performs the action of `view`'s node named `name`, as TalkBack does; whether the view took it.
    static func perform(_ name: String, on view: AndroidView) -> Bool {
        Java.frame { Java.callStaticBool(owner, performing, .object(view.reference), .object(Java.string(name))) }
    }

    private static let performing = Java.staticMethod(owner, "perform", "(Landroid/view/View;Ljava/lang/String;)Z")

    /// Performs the action of `view`'s node named `name` standing `index` among those so named; whether it took it.
    static func perform(_ name: String, at index: Int, on view: AndroidView) -> Bool {
        Java.frame {
            Java.callStaticBool(owner, performingAt, .object(view.reference), .object(Java.string(name)), .int(Int32(index)))
        }
    }

    private static let performingAt = Java.staticMethod(owner, "perform", "(Landroid/view/View;Ljava/lang/String;I)Z")

    /// The words of the actions `view`'s node offers a reader, in their order.
    static func actionWords(of view: AndroidView) -> [String] {
        Java.frame {
            guard let words = Java.callStaticObject(owner, wordsOfActions, .object(view.reference)) else { return [] }
            return Java.texts(words)
        }
    }

    private static let wordsOfActions = Java.staticMethod(owner, "actionWords", "(Landroid/view/View;)[Ljava/lang/String;")

    /// Presses `view` as TalkBack's double tap does, by the click its node offers; whether the view took it.
    static func press(_ view: AndroidView) -> Bool {
        Java.frame { Java.callStaticBool(owner, pressing, .object(view.reference)) }
    }

    private static let pressing = Java.staticMethod(owner, "press", "(Landroid/view/View;)Z")

    /// Steps `view` up or down as TalkBack steps a slider, where its node offers the step; whether the view took it.
    static func step(up: Bool, on view: AndroidView) -> Bool {
        Java.callStaticBool(owner, stepping, .object(view.reference), .bool(up))
    }

    private static let stepping = Java.staticMethod(owner, "step", "(Landroid/view/View;Z)Z")

    /// How many items a collection's node tells assistive technology the user may select - Android's
    /// `CollectionInfo` numbers, none, one, many - nil where the view's node is no collection.
    static func selectionMode(of view: AndroidView) -> Int32? {
        let mode = Java.callStaticInt(owner, readingSelectionMode, .object(view.reference))
        return mode < 0 ? nil : mode
    }

    private static let readingSelectionMode = Java.staticMethod(owner, "selectionMode", "(Landroid/view/View;)I")
}
