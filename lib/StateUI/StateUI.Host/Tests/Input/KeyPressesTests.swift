// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// How every host routes a pressed key: to the field holding the keyboard where it takes it - no view around it, and
/// none while nothing holds the keyboard.
@MainActor
final class KeyPressesTests: XCTestCase {
    private func element(_ id: String, _ type: NodeType, takes keys: [Key], enabled: Bool = true) -> HostPatch {
        var element = HostPatch(id: .named(id), type: type)
        if !keys.isEmpty { element.properties[.keysTaken] = keys.memberValue }
        if !enabled { element.properties[.isEnabled] = .bool(false) }
        return element
    }

    func testEscapeEndsOnlyTheFocusedBarSearch() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(element("search", .toolbarSearchField, takes: []), complete: true)
        let field = try XCTUnwrap(runtime.tree.root)
        XCTAssertEqual(KeyPresses.taken(focused: field, page: nil), [.escape])
        XCTAssertTrue(KeyPresses.target(of: .escape, modifiers: [], focused: field, page: nil) === field)
        XCTAssertNil(KeyPresses.target(of: .escape, modifiers: [], focused: field, page: nil, typing: .composing))
        XCTAssertNil(KeyPresses.target(of: .escape, modifiers: [.primary], focused: field, page: nil))
        XCTAssertNil(KeyPresses.target(of: .return, modifiers: [], focused: field, page: nil))
    }

    /// A page holding a list taking Escape, a field in it taking the arrows, a disabled field taking Return and a
    /// button beside them taking "x".
    private func page() throws -> (runtime: HostRuntime, page: MountedElement) {
        var list = element("list", .stack, takes: [.escape])
        list.children = .arranged([
            element("field", .textField, takes: [.upArrow, .downArrow]),
            element("off", .textField, takes: [.return], enabled: false),
            element("button", .button, takes: ["x"]),
        ])
        var page = element("page", .page, takes: [])
        page.children = .arranged([list])
        let runtime = HostRuntime.still()
        runtime.tree.apply(page, complete: true)
        return (runtime, try XCTUnwrap(runtime.tree.root))
    }

    private func named(_ id: String, in root: MountedElement) -> MountedElement? {
        root.id == .named(id) ? root : root.children.lazy.compactMap { self.named(id, in: $0) }.first
    }

    /// A navigation stack in a window: a page in it, and a sheet over it holding a page with a field taking the up
    /// arrow and following its focus - a sheet the stack keeps apart from its pages, as a slot.
    private func arranged() throws -> (runtime: HostRuntime, stack: MountedElement, field: MountedElement, front: MountedElement) {
        var field = element("field", .textField, takes: [.upArrow])
        field.events = .replace([.isFocusedChanged: 5])
        var body = element("body", .stack, takes: [])
        body.children = .arranged([field])
        var presented = element("presented", .page, takes: [])
        presented.children = .arranged([body])
        var sheet = element("sheet", .sheet, takes: [])
        sheet.children = .arranged([presented])
        var under = element("under", .page, takes: [])
        under.children = .arranged([])
        var stack = element("stack", .navigationStack, takes: [])
        stack.children = .arranged([under, sheet])
        var window = element("window", .window, takes: [])
        window.children = .arranged([stack])
        let runtime = HostRuntime.still()
        runtime.tree.apply(window, complete: true)
        let mounted = try XCTUnwrap(runtime.tree.root?.first(id: .named("stack")))
        return (
            runtime, mounted, try XCTUnwrap(mounted.first(id: .named("field"))),
            try XCTUnwrap(mounted.first(id: .named("presented"))))
    }

    /// The view holding the keyboard is found among everything an arrangement holds - the sheet it keeps apart from
    /// its pages included - and a key reaches it from there.
    func testTheHolderIsFoundInAnArrangementsSlot() throws {
        let (runtime, stack, field, front) = try arranged()
        XCTAssertEqual(stack.slots.map(\.type), [.sheet], "the stack keeps the sheet apart from its pages")
        let holder = KeyPresses.holder(under: stack) { $0 === field }
        XCTAssertTrue(holder === field, "the field in the sheet holds the keyboard")
        XCTAssertTrue(KeyPresses.target(of: .upArrow, modifiers: [], focused: holder, page: front) === field)
        withExtendedLifetime(runtime) {}
    }

    /// Where the focus stands is told to every element following it, in the sheet an arrangement keeps apart too.
    func testTheFocusIsReportedIntoAnArrangementsSlot() throws {
        let (runtime, stack, field, _) = try arranged()
        stack.reportFocus(in: runtime) { $0 === field }
        XCTAssertTrue(field.reportedFocus, "the field in the sheet heard where the focus stands")
    }

    /// A KEY REACHES THE FIELD HOLDING THE KEYBOARD ALONE: the stack around it naming Escape and the button beside it
    /// naming "x" hear neither.
    func testAKeyReachesTheFieldHoldingTheKeyboardAlone() throws {
        let (_, page) = try page()
        let field = named("field", in: page)
        XCTAssertEqual(KeyPresses.target(of: .upArrow, modifiers: [], focused: field, page: page)?.id, .named("field"))
        XCTAssertNil(KeyPresses.target(of: .escape, modifiers: [], focused: field, page: page), "no view around it")
        XCTAssertEqual(KeyPresses.target(of: .upArrow, modifiers: [.shift], focused: field, page: page)?.id,
                       .named("field"), "Shift is the key's")
        XCTAssertNil(KeyPresses.target(of: "x", modifiers: [], focused: field, page: page), "a view beside it hears none")
        XCTAssertNil(KeyPresses.target(of: .upArrow, modifiers: [.primary], focused: field, page: page),
                     "held with the platform's own key, a shortcut's")
        XCTAssertNil(KeyPresses.target(of: .upArrow, modifiers: [.alt], focused: field, page: page))
    }

    /// WHILE AN INPUT METHOD COMPOSES WORDS THE FIELD HEARS NONE OF ITS KEYS: they are the method's; the words
    /// committed, the field takes them again.
    func testAFieldComposingWordsTakesNoKey() throws {
        let (_, page) = try page()
        let field = named("field", in: page)
        XCTAssertNil(KeyPresses.target(of: .upArrow, modifiers: [], focused: field, page: page, typing: .composing))
        XCTAssertEqual(KeyPresses.taken(focused: field, page: page, typing: .composing), [])
        XCTAssertEqual(KeyPresses.target(of: .upArrow, modifiers: [], focused: field, page: page, typing: .words)?.id,
                       .named("field"))
        XCTAssertNotEqual(KeyPresses.taken(focused: field, page: page, typing: .words), [])
    }

    /// WITH NOTHING HOLDING THE KEYBOARD NO VIEW HEARS: the key is a shortcut's.
    func testWithNothingHoldingTheKeyboardNoViewHears() throws {
        let (_, page) = try page()
        XCTAssertNil(KeyPresses.target(of: .escape, modifiers: [], focused: nil, page: page))
        XCTAssertNil(KeyPresses.target(of: .upArrow, modifiers: [], focused: nil, page: page))
        XCTAssertEqual(KeyPresses.taken(focused: nil, page: page), [])
    }

    func testADisabledViewTakesNoKey() throws {
        let (_, page) = try page()
        XCTAssertNil(KeyPresses.target(of: .return, modifiers: [], focused: named("off", in: page), page: page))
    }

    /// The element holding the keyboard is the deepest the toolkit says holds it; the keys a press would take are its
    /// own.
    func testTheHolderIsTheDeepestAndTheKeysTakenAreItsOwn() throws {
        let (_, page) = try page()
        let holds: Set<ElementID> = [.named("page"), .named("list"), .named("field")]
        let holder = KeyPresses.holder(under: page) { holds.contains($0.id) }
        XCTAssertEqual(holder?.id, .named("field"))
        XCTAssertEqual(KeyPresses.taken(focused: holder, page: page), [.upArrow, .downArrow])
        XCTAssertEqual(KeyPresses.taken(focused: nil, page: page), [], "none while nothing holds the keyboard")
        XCTAssertNil(KeyPresses.holder(under: page) { _ in false })
    }

    /// A field dropped from the tree takes no key, though a reference kept from before it left still names it: the
    /// key goes on to whatever else would take it.
    func testAFieldDroppedTakesNoKey() throws {
        let runtime = HostRuntime.still()
        var stack = element("stack", .stack, takes: [])
        stack.children = .arranged([element("field", .textField, takes: [.escape])])
        runtime.tree.apply(stack, complete: true)
        let root = try XCTUnwrap(runtime.tree.root)
        let former = try XCTUnwrap(root.first(id: .named("field")))
        XCTAssertEqual(KeyPresses.taken(focused: former, page: root), [.escape], "standing, it takes Escape")

        stack.children = .arranged([])
        runtime.tree.apply(stack, complete: false)

        XCTAssertEqual(KeyPresses.taken(focused: former, page: root), [])
        XCTAssertNil(KeyPresses.target(of: .escape, modifiers: [], focused: former, page: root))
        XCTAssertFalse(KeyPresses.press(.escape, modifiers: [], focused: former, page: root, in: runtime))
    }

    /// A field kept as it leaves holds no keyboard and takes no key, though its view may hold the platform's focus
    /// until its exit ends.
    func testAFieldKeptAsItLeavesTakesNoKey() throws {
        let runtime = HostRuntime.still()
        var stack = element("stack", .stack, takes: [])
        stack.children = .arranged([element("field", .textField, takes: [.escape])])
        runtime.tree.apply(stack, complete: true)
        let root = try XCTUnwrap(runtime.tree.root)
        let leaving = try XCTUnwrap(root.first(id: .named("field")))

        leaving.deactivate(kept: true)
        defer { leaving.release() }

        XCTAssertEqual(leaving.lifecycle, .exiting)
        XCTAssertNil(KeyPresses.holder(under: root) { $0 === leaving }, "nobody's keyboard holder")
        XCTAssertEqual(KeyPresses.taken(focused: leaving, page: root), [])
        XCTAssertFalse(KeyPresses.press(.escape, modifiers: [], focused: leaving, page: root, in: runtime))
    }

    /// The keys a view takes cross once each, in StateUI's order, whatever order they were named in.
    func testTheKeysTakenCrossInOneOrder() {
        let keys: [Key] = ["b", .escape, "a", .upArrow, "b"]
        XCTAssertEqual(Key.ordered(keys), [.escape, .upArrow, "a", "b"])
    }

    /// ESCAPE LETS GO OF A DIVIDER IN ITS OWN WINDOW ALONE.
    func testEscapeStaysInTheWindowThatReceivedIt() throws {
        let left = element("left", .rectangle, takes: [])
        let right = element("right", .rectangle, takes: [])
        var handle = element("divider", .splitDivider, takes: [])
        handle.properties[SplitDividerContract.after.token] = left.id.memberValue
        var split = element("split", .splitView, takes: [])
        split.children = .arranged([left, handle, right])
        var desk = element("desk", .page, takes: [])
        desk.children = .arranged([split])
        var first = element("first", .window, takes: [])
        first.children = .arranged([desk])

        var editor = element("editor", .page, takes: [])
        editor.children = .arranged([
            element("field", .textField, takes: [.escape])
        ])
        var second = element("second", .window, takes: [])
        second.children = .arranged([editor])
        var root = element("application", .application, takes: [])
        root.children = .arranged([first, second])

        let runtime = HostRuntime.still()
        runtime.tree.apply(root, complete: true)
        let tree = try XCTUnwrap(runtime.tree.root)
        let owner = try XCTUnwrap(tree.first(type: .splitView))
        let divider = try XCTUnwrap(owner.first(type: .splitDivider))
        let plan = try XCTUnwrap(owner.splitPresentation)
        _ = plan.places(in: Rect(x: 0, y: 0, width: 208, height: 60))
        XCTAssertTrue(plan.hear(.drag(.began, x: 0, y: 0, from: .zero),
                                on: divider, in: runtime))

        let field = try XCTUnwrap(tree.first(id: .named("field")))
        let page = try XCTUnwrap(tree.first(id: .named("editor")))
        XCTAssertIdentical(KeyPresses.target(
            of: .escape, modifiers: [], focused: field, page: page), field,
            "another window's divider took Escape")
    }
}
