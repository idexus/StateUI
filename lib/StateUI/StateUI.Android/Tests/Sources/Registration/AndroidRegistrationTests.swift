// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
import XCTest

final class AndroidRegistrationTests: XCTestCase {
    static var allTests: [(String, (AndroidRegistrationTests) -> () throws -> Void)] {
        [
            ("testTheRegistryRealizesWhatTheHostPresents", testTheRegistryRealizesWhatTheHostPresents),
        ]
    }

    /// What the host presents is what its registry says it realizes, member by member.
    func testTheRegistryRealizesWhatTheHostPresents() {
        onMainActor {
            let realization = AndroidRegistrations.registry.realization

            XCTAssertEqual(
                realization.elements,
                [
                    "Spinner", "Button", "Canvas", "Capsule", "CheckBox", "DatePicker", "Separator", "Ellipse",
                    "Surface",
                    "Grid", "Stack", "Image", "ItemsView", "Link", "MotionLayout", "Text", "Line", "Path", "Polygon",
                    "Polyline",
                    "Rectangle",
                    "Picker", "ProgressBar", "ScrollView", "SearchField", "Slider", "Spacer",
                    "SplitView", "SplitDivider", "SplitWorkspace", "Stepper", "Switch", "TextEditor", "TextField", "TimePicker", "WebView",
                    "ZStack",
                ])
            for member in [
                HostRealizedMember(element: "Button", owner: "ClickElement", member: "clicked"),
                HostRealizedMember(element: "Text", owner: "TextElement", member: "text"),
                HostRealizedMember(element: "Switch", owner: "ToggleElement", member: "toggled"),
                HostRealizedMember(element: "CheckBox", owner: "ToggleElement", member: "toggled"),
                HostRealizedMember(element: "CheckBox", owner: "TintElement", member: "tint"),
                HostRealizedMember(element: "Slider", owner: "RangeElement", member: "valueChanged"),
                HostRealizedMember(element: "Slider", owner: "PressElement", member: "released"),
                HostRealizedMember(element: "TextField", owner: "TextInput", member: "textChanged"),
                HostRealizedMember(element: "TextField", owner: "SubmitElement", member: "submitted"),
                HostRealizedMember(element: "Grid", owner: "Grid", member: "rows"),
                HostRealizedMember(element: "Text", owner: "View", member: "gridRow"),
                HostRealizedMember(element: "Text", owner: "View", member: "area"),
                HostRealizedMember(element: "ZStack", owner: "BorderElement", member: "shape"),
                HostRealizedMember(element: "Image", owner: "Image", member: "source"),
                HostRealizedMember(element: "Rectangle", owner: "Rectangle", member: "cornerRadius"),
            ] {
                XCTAssertTrue(realization.members.contains(member), "\(member)")
            }
        }
    }
}
