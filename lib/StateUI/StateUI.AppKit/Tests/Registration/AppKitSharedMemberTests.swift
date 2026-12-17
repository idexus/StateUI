// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A member many controls share reaches, through the host, the native
/// control of every entry that realizes it.
@MainActor
final class AppKitSharedMemberTests: XCTestCase {
    /// The member a toggle is made in a form by.
    private static let kind = ToggleContract.kind.token

    /// Every control a user operates is disabled by `isEnabled(false)` and
    /// enabled again by `isEnabled(true)`.
    @MainActor
    func testEveryOperableControlFollowsIsEnabled() throws {
        let controls: [(NodeType, [PropertyKey: MemberValue], @MainActor (NSView) -> Bool?)] = [
            (.button, [.text: .string("Save")], { ($0 as? NSControl)?.isEnabled }),
            (.toggle, [Self.kind: ToggleKind.checkbox.memberValue], { ($0 as? NSControl)?.isEnabled }),
            (.toggle, [Self.kind: ToggleKind.switch.memberValue], { ($0 as? AppKitSwitchView)?.control.isEnabled }),
            (.slider, [:], { ($0.standingControl as? NSControl)?.isEnabled }),
            (.stepper, [:], { ($0.standingControl as? NSControl)?.isEnabled }),
            (.datePicker, [:], { ($0.standingControl as? NSControl)?.isEnabled }),
            (.timePicker, [:], { ($0.standingControl as? NSControl)?.isEnabled }),
            (.searchField, [:], { ($0.standingControl as? NSControl)?.isEnabled }),
            (.textField, [:], { ($0 as? AppKitTextFieldView)?.textField.isEnabled }),
            (.textEditor, [:], { ($0 as? AppKitTextEditorView)?.textView.isSelectable }),
            (.picker, [.options: .strings(["One"])], { ($0 as? AppKitPickerView)?.isEnabled }),
        ]

        for (type, properties, isEnabled) in controls {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var disabled = HostPatch(id: .named("control"), type: type)
            disabled.properties = properties
            disabled.properties[.isEnabled] = .bool(false)
            host.applyForTesting(tree(disabled))
            let native = try XCTUnwrap(host.viewForTesting(id: .named("control")), type.name)
            XCTAssertEqual(isEnabled(native), false, type.name)

            var enabled = HostPatch(id: .named("control"), type: type)
            enabled.properties[.isEnabled] = .bool(true)
            host.applyForTesting(changedTree(enabled))
            XCTAssertEqual(isEnabled(native), true, type.name)
        }
    }

    /// A control that sets text sets it in the size, the family, and the
    /// weight and slant that `fontSize`, `fontFamily`, `fontWeight` and `fontAttributes` say.
    @MainActor
    func testEveryTextControlSetsItsTextInTheWrittenFont() throws {
        let controls: [(NodeType, [PropertyKey: MemberValue], @MainActor (NSView) -> NSFont?)] = [
            (.text, [.text: .string("Text")], {
                ($0 as? AppKitTextView)?.attributedStringValue
                    .attribute(.font, at: 0, effectiveRange: nil) as? NSFont
            }),
            (.button, [.text: .string("Text")], { ($0 as? NSButton)?.font }),
            (.textField, [.text: .string("Text")], { ($0 as? AppKitTextFieldView)?.textField.font }),
            (.textEditor, [.text: .string("Text")], { ($0 as? AppKitTextEditorView)?.textView.font }),
            (.searchField, [.text: .string("Text")], { ($0.standingControl as? NSSearchField)?.font }),
            (.picker, [.options: .strings(["Text"])], { ($0 as? AppKitPickerView)?.font }),
            (.datePicker, [:], { ($0.standingControl as? NSDatePicker)?.font }),
            (.timePicker, [:], { ($0.standingControl as? NSDatePicker)?.font }),
        ]

        for (type, properties, nativeFont) in controls {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var control = HostPatch(id: .named("control"), type: type)
            control.properties = properties.merging([
                .fontSize: .number(21),
                .fontFamily: .name("Menlo"),
                .fontWeight: FontWeight.bold.memberValue,
                .fontAttributes: FontAttributes.italic.memberValue,
            ]) { $1 }
            host.applyForTesting(tree(control))

            let native = try XCTUnwrap(host.viewForTesting(id: .named("control")), type.name)
            let font = try XCTUnwrap(nativeFont(native), type.name)
            let traits = NSFontManager.shared.traits(of: font)
            XCTAssertEqual(font.pointSize, 21, type.name)
            XCTAssertEqual(font.familyName, "Menlo", type.name)
            XCTAssertTrue(traits.contains(.boldFontMask), type.name)
            XCTAssertTrue(traits.contains(.italicFontMask), type.name)
        }
    }

    /// A control that sets text sets it in the color `textColor` says.
    @MainActor
    func testEveryTextControlSetsItsTextInTheWrittenColor() throws {
        func foreground(_ text: NSAttributedString?) -> NSColor? {
            text?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        }
        let controls: [(NodeType, [PropertyKey: MemberValue], @MainActor (NSView) -> NSColor?)] = [
            (.text, [.text: .string("Text")], {
                foreground(($0 as? AppKitTextView)?.attributedStringValue)
            }),
            (.button, [.text: .string("Text")], { foreground(($0 as? NSButton)?.attributedTitle) }),
            (.toggle, [.text: .string("Text"), Self.kind: ToggleKind.checkbox.memberValue], {
                foreground(($0 as? NSButton)?.attributedTitle)
            }),
            (.toggle, [.text: .string("Text"), Self.kind: ToggleKind.switch.memberValue], {
                ($0 as? AppKitSwitchView)?.caption.textColor
            }),
            (.textField, [.text: .string("Text")], { ($0 as? AppKitTextFieldView)?.textField.textColor }),
            (.textEditor, [.text: .string("Text")], { ($0 as? AppKitTextEditorView)?.textView.textColor }),
            (.searchField, [.text: .string("Text")], { ($0.standingControl as? NSSearchField)?.textColor }),
            (.picker, [.options: .strings(["Text"])], { picker in
                let button = picker.subviews.compactMap { $0 as? NSPopUpButton }.first
                return foreground(button?.itemArray.first?.attributedTitle)
            }),
            (.datePicker, [:], { ($0.standingControl as? NSDatePicker)?.textColor }),
            (.timePicker, [:], { ($0.standingControl as? NSDatePicker)?.textColor }),
        ]

        for (type, properties, nativeColor) in controls {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var control = HostPatch(id: .named("control"), type: type)
            control.properties = properties
            control.properties[.textColor] = .color(red: 51, green: 102, blue: 153, alpha: 255)
            host.applyForTesting(tree(control))

            let native = try XCTUnwrap(host.viewForTesting(id: .named("control")), type.name)
            assertChannels(channels(nativeColor(native)), [0.2, 0.4, 0.6, 1], type.name)
        }
    }

    /// A background color paints the view it is written on: its layer, or -
    /// for a view that draws its own - its own fill, a field's, a search
    /// field's and an editor's.
    @MainActor
    func testABackgroundColorPaintsEveryView() throws {
        let layered: [NodeType] = [
            .spinner, .button, .canvas, .toggle, .datePicker,
            .ellipse, .grid, .stack, .image, .text, .line, .path, .picker, .polygon,
            .polyline, .progressBar, .rectangle, .scrollView,
            .slider, .stepper, .timePicker, .zStack,
        ]
        let layer: (NSView) -> [CGFloat]? = { channels($0.layer?.backgroundColor) }
        var fills: [(NodeType, (NSView) -> [CGFloat]?)] = layered.map { ($0, layer) }
        fills.append((NodeType.textField, { channels(($0 as? AppKitTextFieldView)?.fill) }))
        fills.append((NodeType.textEditor, { channels(($0 as? AppKitTextEditorView)?.textView.backgroundColor) }))
        fills.append((NodeType.searchField, { channels(($0.standingControl as? AppKitSearchFieldView)?.fill) }))

        for (type, fill) in fills {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var view = HostPatch(id: .named("view"), type: type)
            view.properties[.background] = .color(red: 51, green: 102, blue: 153, alpha: 255)
            host.applyForTesting(tree(view))

            let native = try XCTUnwrap(host.viewForTesting(id: .named("view")), type.name)
            assertChannels(fill(native), [0.2, 0.4, 0.6, 1], type.name)
        }

        // A toggle stands above as the Mac's own form, a check box; its switch paints alike.
        let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
        defer { host.finish() }
        var toggle = HostPatch(id: .named("view"), type: .toggle, kind: .switch)
        toggle.properties[.background] = .color(red: 51, green: 102, blue: 153, alpha: 255)
        host.applyForTesting(tree(toggle))
        assertChannels(layer(try XCTUnwrap(host.viewForTesting(id: .named("view")))), [0.2, 0.4, 0.6, 1], "a switch")
    }

    /// A view that ignores input is not hit, and nothing in it is; the same
    /// view that does not is hit where it stands.
    @MainActor
    func testAViewThatIgnoresInputIsNotHit() throws {
        let views: [NodeType] = [
            .canvas, .ellipse, .grid, .stack, .image,
            .text, .line, .path, .polygon, .polyline, .rectangle, .zStack,
        ]

        for type in views {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            func placed(_ id: String, ignoresInput: Bool) -> HostPatch {
                var view = HostPatch(id: .named(id), type: type)
                view.properties = [
                    VisualElementContract.width.token: .number(40),
                    VisualElementContract.height.token: .number(20),
                    .horizontalAlignment: .enumeration(HorizontalAlignment.start.rawValue),
                    .ignoresInput: .bool(ignoresInput),
                ]
                return view
            }
            var stack = HostPatch(id: .named("stack"), type: .stack)
            stack.children = .arranged([
                placed("answering", ignoresInput: false),
                placed("ignoring", ignoresInput: true),
            ])
            host.applyForTesting(tree(stack))

            let nativeStack = try XCTUnwrap(host.viewForTesting(id: .named("stack")), type.name)
            nativeStack.frame = NSRect(x: 0, y: 0, width: 200, height: 100)
            nativeStack.layoutSubtreeIfNeeded()
            let answering = try XCTUnwrap(host.viewForTesting(id: .named("answering")), type.name)
            let ignoring = try XCTUnwrap(host.viewForTesting(id: .named("ignoring")), type.name)

            XCTAssertNotNil(
                answering.hitTest(NSPoint(x: answering.frame.midX, y: answering.frame.midY)), type.name)
            XCTAssertNil(
                ignoring.hitTest(NSPoint(x: ignoring.frame.midX, y: ignoring.frame.midY)), type.name)
        }
    }

    /// A layout that lets input through is not hit on its own empty room -
    /// a point there reaches whatever stands behind it - while what it holds
    /// still is.
    @MainActor
    func testALayoutThatLetsInputThroughStillHasItsChildrenHit() throws {
        for type in [NodeType.stack, .grid, .zStack, .splitView] {
            let host = testRuntime(resourceDirectory: nil, presentsWindows: false)
            defer { host.finish() }
            var child = HostPatch(id: .named("child"), type: .rectangle)
            child.properties = [
                VisualElementContract.width.token: .number(20),
                VisualElementContract.height.token: .number(20),
                .horizontalAlignment: .enumeration(HorizontalAlignment.start.rawValue),
                .verticalAlignment: .enumeration(VerticalAlignment.top.rawValue),
            ]
            var layout = HostPatch(id: .named("layout"), type: type)
            layout.properties[.letsInputThrough] = .bool(true)
            layout.children = .arranged([child])
            host.applyForTesting(tree(layout))

            let nativeLayout = try XCTUnwrap(host.viewForTesting(id: .named("layout")), type.name)
            let nativeChild = try XCTUnwrap(host.viewForTesting(id: .named("child")), type.name)
            nativeLayout.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
            nativeLayout.layoutSubtreeIfNeeded()
            let onChild = nativeChild.convert(
                NSPoint(x: nativeChild.bounds.midX, y: nativeChild.bounds.midY),
                to: nativeLayout.superview)
            let onRoom = nativeLayout.convert(NSPoint(x: 90, y: 90), to: nativeLayout.superview)

            XCTAssertTrue(nativeLayout.hitTest(onChild) === nativeChild, type.name)
            XCTAssertNil(nativeLayout.hitTest(onRoom), type.name)
        }
    }
}

/// The four sRGB channels of `color`, or nil when there is none.
func channels(_ color: NSColor?) -> [CGFloat]? {
    guard let rgb = color?.usingColorSpace(.sRGB) else { return nil }
    return [rgb.redComponent, rgb.greenComponent, rgb.blueComponent, rgb.alphaComponent]
}

/// The four sRGB channels of a layer's `color`, or nil when there is none.
func channels(_ color: CGColor?) -> [CGFloat]? {
    channels(color.flatMap { NSColor(cgColor: $0) })
}

/// Asserts that `actual` holds the channels `expected` says, each to within a
/// fraction of one step of eight bits.
func assertChannels(
    _ actual: [CGFloat]?,
    _ expected: [CGFloat],
    _ message: String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) {
    guard let actual else {
        return XCTFail("no color. \(message)", file: file, line: line)
    }
    XCTAssertEqual(actual.count, expected.count, message, file: file, line: line)
    for (channel, wanted) in zip(actual, expected) {
        XCTAssertEqual(channel, wanted, accuracy: 0.002, message, file: file, line: line)
    }
}

#endif
