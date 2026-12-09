// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Every event a library contract declares, with a payload shaped the way the
// hosts send it: each decodes through the types its member declares, and the
// table names every event member - so an event added without its payload
// fails here, and a payload its declaration refuses is found here rather than
// as a handler that never runs.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class ContractPayloadTests: XCTestCase {
    /// The events the table checked, as `Contract.member`.
    private var checked: Set<String> = []

    /// Every event member's payload, as the hosts send it, decodes through the
    /// types it declares - and the table is every event member.
    func testEveryEventMembersPayloadDecodesAsDeclared() {
        let frame: [Double] = [0, 0, 100, 40, 0, 0, 100, 40]
        let address = MemberValue.string("https://example.com")

        // What the tiers and mixins report.
        check(FocusElementContract.isFocusedChanged, [.bool(true)])
        check(ViewContract.dragExited)
        check(ViewContract.dragEntered)
        check(ViewContract.dragStarting)
        check(ViewContract.textDropped, [.string("dropped")])
        check(ViewContract.filesDropped, [[ChosenFile(address: "/Reports/Report.txt", name: "Report.txt")].memberValue])
        check(ViewContract.dragEnded)
        check(ViewContract.layoutFrameChanged, [.numbers(frame)])
        check(ViewContract.presentationFrameChanged, [.numbers(frame)])
        check(ViewContract.panUpdated, [.enumeration(1), .numbers([3, 4]), .numbers([300, -40]), .numbers([53, 24])])
        check(
            MotionLayoutContract.itemDragUpdated,
            [.enumeration(1), .numbers([75, 40]), .numbers([0, 0]), .number(500), .number(2)])
        check(ViewContract.pinchUpdated, [.enumeration(1), .number(1.5), .numbers([10, 20]), .number(2)])
        check(HoverElementContract.pointerEntered)
        check(HoverElementContract.pointerExited)
        check(ViewContract.pointerMoved, [.numbers([1, 2])])
        check(ViewContract.pointerPressed, [.numbers([1, 2])])
        check(ViewContract.pointerReleased, [])
        check(ViewContract.rotationUpdated, [.enumeration(1), .number(30), .number(90)])
        check(ViewContract.swiped, [.enumeration(1)])
        check(ViewContract.dismissed, [.enumeration(4), .numbers([0, -900])])
        check(ViewContract.heldChanged, [.bool(true)])
        check(MotionLayoutContract.itemDismissed, [.number(1), .enumeration(4), .numbers([0, -900])])
        check(MotionLayoutContract.settled, [.numbers([1.5, 0])])
        check(KeyboardElementContract.keyPressed, [Key.escape.memberValue, KeyModifiers.shift.memberValue])
        check(VisualElementContract.accessibilityActionPerformed, [.string("Clear")])
        check(VisualElementContract.accessibilityAdjusted, [AccessibilityAdjustment.decrement.memberValue])
        check(ViewContract.tapped)
        check(ViewContract.longPressed)
        check(OpenedLinkElementContract.linkOpened, [.string("notes://note/7")])
        check(TextInputContract.textChanged, [.string("typed")])
        check(ClickElementContract.clicked)
        check(HoverElementContract.pointerEntered)
        check(HoverElementContract.pointerExited)
        check(PressElementContract.pressed)
        check(PressElementContract.released)

        // The elements.
        check(ClickElementContract.clicked)
        check(PressElementContract.pressed)
        check(PressElementContract.released)
        check(ToggleElementContract.toggled, [.bool(true)])
        check(PopupElementContract.closed)
        check(DatePickerContract.dateChanged, [.numbers([2026, 9, 15])])
        check(PopupElementContract.opened)
        check(ItemsViewContract.endReached)
        check(ItemsViewContract.itemActivated, [.string("7")])
        check(ItemsViewContract.itemsReachChanged, [.strings(["3", "4"])])
        check(ItemsViewContract.selectedItemsChanged, [.strings(["7"])])
        check(ClickElementContract.clicked)
        check(ColorPickerContract.colorChanged, [Color(hex: 0x512BD4).memberValue])
        check(MapContract.locationTapped, [.numbers([52.25, 21.01])])
        check(NavigationStackContract.popped, [.number(1)])
        check(PageContract.appearing)
        check(PageContract.disappearing)
        check(PageContract.navigatedFrom)
        check(PageContract.navigatedTo)
        check(PageContract.navigatingFrom)
        check(PopupElementContract.closed)
        check(PopupElementContract.opened)
        check(ChoiceElementContract.selectedIndexChanged, [.number(-1)])
        check(MapMarkerContract.selected)
        check(ToggleElementContract.toggled, [.bool(true)])
        check(ToggleElementContract.toggled, [.bool(true)])
        check(MapMarkerContract.detailsClicked)
        check(PresentedElementContract.isPresentedChanged, [.bool(false)])
        check(PresentedElementContract.isPresentedChanged, [.bool(false)])
        check(RefreshElementContract.refreshRequested)
        check(SessionElementContract.activated)
        check(SessionElementContract.deactivated)
        check(SessionElementContract.stopped)
        check(SceneContract.windowClosed, [.string("2")])
        check(ScrollViewContract.scrollStopped)
        check(SubmitElementContract.submitted)
        check(PressElementContract.released)
        check(PressElementContract.pressed)
        check(RangeElementContract.valueChanged, [.number(0.5)])
        check(SidebarViewContract.showsSidebarChanged, [.bool(false)])
        check(SplitViewContract.resized, [.values([
            .values([.string("editor"), .number(7)]),
            .values([
                Orientation.horizontal.memberValue,
                .values([
                    .values([.string("editor"), GridLength.automatic.memberValue, GridLength.fixed(112).memberValue]),
                    .values([.number(7), GridLength.fill.memberValue, GridLength.proportional(0.75).memberValue]),
                ]),
                .number(0),
            ]),
        ])])
        check(SplitWorkspaceContract.branchResized, [.values([
            .numbers([0, 4]),
            .values([.numbers([0, 1]), .numbers([0, 2])]),
            .values([.values([.numbers([0, 1]), GridLength.fill.memberValue, GridLength.proportional(1.4).memberValue])]),
            .number(0),
        ])])
        let drop = MemberValue.values([.values([.enumeration(0), .numbers([0, 7])]),
                                       .values([.enumeration(1), .numbers([0, 3]), .enumeration(3)])])
        check(SplitWorkspaceContract.variantChanged, [.enumeration(1)])
        check(SplitWorkspaceContract.focusEntered, [.numbers([0, 3])])
        check(SplitWorkspaceContract.dropTargetChanged, [drop])
        check(SplitWorkspaceContract.dropTargetChanged, [.nothing])
        check(SplitWorkspaceContract.dropped, [.values([.values([.enumeration(1), .numbers([0, 2])]),
                                                       .values([.enumeration(3), .numbers([0, 9]), .numbers([0, 2]), .numbers([0, 4])])])])
        check(SplitDividerContract.contextChanged, [.values([
            Orientation.vertical.memberValue, .bool(true), .bool(false), .bool(true),
            .bool(true), .bool(false), .bool(true),
        ])])
        check(RangeElementContract.valueChanged, [.number(3)])
        check(ToggleElementContract.toggled, [.bool(true)])
        check(TabViewContract.selectedTabChanged, [.number(1)])
        check(TabViewContract.tabShownInstead, [.number(1)])
        check(SubmitElementContract.submitted)
        check(PopupElementContract.closed)
        check(PopupElementContract.opened)
        check(TimePickerContract.timeChanged, [.numbers([9, 30, 0])])
        check(WebViewContract.canGoBackChanged, [.bool(true)])
        check(WebViewContract.canGoForwardChanged, [.bool(false)])
        check(WebViewContract.navigated, [.enumeration(1), .enumeration(3), address])
        check(WebViewContract.navigating, [.enumeration(3), address])
        check(WebViewContract.processTerminated)
        check(SessionElementContract.activated)
        check(WindowContract.created)
        check(SessionElementContract.deactivated)
        check(WindowContract.destroying)
        check(SessionElementContract.stopped)

        var events: Set<String> = []

        for contract in LibraryContracts.all {
            for member in contract.members where (member as? any DeclaredMember)?.facts.kind == .event {
                events.insert("\(contract.name).\(member.name)")
            }
        }

        XCTAssertEqual(events.subtracting(checked).sorted(), [], "an event member with no payload in this table")
        XCTAssertEqual(checked.subtracting(events).sorted(), [], "a payload for no event member")
    }

    // MARK: - Support

    /// An event that carries nothing, and the nothing it carries.
    private func check<Owner: Contract>(
        _ event: ElementEvent<Owner, Void>,
        _ payload: [MemberValue] = [],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        checked.insert("\(Owner.name).\(event.name)")
        XCTAssertTrue(payload.isEmpty, "\(Owner.name).\(event.name) carries nothing", file: file, line: line)
    }

    /// An event that carries one value.
    private func check<Owner: Contract, Value: HostRepresentable>(
        _ event: ElementEvent<Owner, Value>,
        _ payload: [MemberValue],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        checked.insert("\(Owner.name).\(event.name)")
        XCTAssertNotNil(
            MemberValues.decode(payload, as: Value.self),
            "\(Owner.name).\(event.name) refuses \(payload)", file: file, line: line)
    }

    /// An event that carries two values.
    private func check<Owner: Contract, First: HostRepresentable, Second: HostRepresentable>(
        _ event: ElementEvent<Owner, (First, Second)>,
        _ payload: [MemberValue],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        checked.insert("\(Owner.name).\(event.name)")
        XCTAssertNotNil(
            MemberValues.decode(payload, as: First.self, Second.self),
            "\(Owner.name).\(event.name) refuses \(payload)", file: file, line: line)
    }

    /// An event that carries three values.
    private func check<Owner: Contract, First: HostRepresentable, Second: HostRepresentable, Third: HostRepresentable>(
        _ event: ElementEvent<Owner, (First, Second, Third)>,
        _ payload: [MemberValue],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        checked.insert("\(Owner.name).\(event.name)")
        XCTAssertNotNil(
            MemberValues.decode(payload, as: First.self, Second.self, Third.self),
            "\(Owner.name).\(event.name) refuses \(payload)", file: file, line: line)
    }
    /// An event that carries four values.
    private func check<
        Owner: Contract, First: HostRepresentable, Second: HostRepresentable, Third: HostRepresentable,
        Fourth: HostRepresentable
    >(
        _ event: ElementEvent<Owner, (First, Second, Third, Fourth)>,
        _ payload: [MemberValue],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        checked.insert("\(Owner.name).\(event.name)")
        XCTAssertNotNil(
            MemberValues.decode(payload, as: First.self, Second.self, Third.self, Fourth.self),
            "\(Owner.name).\(event.name) refuses \(payload)", file: file, line: line)
    }

    private func check<
        Owner: Contract, First: HostRepresentable, Second: HostRepresentable, Third: HostRepresentable,
        Fourth: HostRepresentable, Fifth: HostRepresentable
    >(
        _ event: ElementEvent<Owner, (First, Second, Third, Fourth, Fifth)>,
        _ payload: [MemberValue],
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        checked.insert("\(Owner.name).\(event.name)")
        XCTAssertNotNil(
            MemberValues.decode(payload, as: First.self, Second.self, Third.self, Fourth.self, Fifth.self),
            "\(Owner.name).\(event.name) refuses \(payload)", file: file, line: line)
    }
}
