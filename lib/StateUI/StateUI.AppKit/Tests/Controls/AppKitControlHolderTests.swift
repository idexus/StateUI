// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance
import XCTest

@MainActor
final class AppKitControlHolderTests: XCTestCase {
    /// The view of every element, and of every form of a picker, as the host makes it.
    private func elementViews() -> [(name: String, view: NSView)] {
        var specimens = Specimens.wearing(VisualElementContract.self).map { element in
            (element, { Specimens.view(element, []) })
        }
        for kind in PickerKind.allCases {
            specimens.append(("Picker(\(kind))", { Specimens.view("Picker", [Write(PickerContract.kind, kind)]) }))
        }
        return specimens.compactMap { name, specimen in
            Renderer.shared.setApplication(OneWindowApplication(page: { VStack { specimen() }.id("out") }))
            let host = testRuntime(resourceDirectory: TestPictures.directory, presentsWindows: false)
            host.startForTesting()
            defer { host.finish() }
            for _ in 0..<2 { host.runtime.pump.turn() }
            return host.viewForTesting(id: .named("out"))?.subviews.first.map { (name, $0) }
        }
    }

    /// A control AppKit presents through its cell stands bare only where its cell holds no part a reader meets once
    /// the cell is left out - a slider's indicator, a stepper's arrows, a picker's own stepper, segments, a search
    /// field's buttons; every other stands in a holder, which a reader loses whole. A control new here is walked out
    /// of process (`axtree`) before it joins either list: no walk in process meets what such a cell keeps.
    func testOnlyAControlWhoseCellHoldsNoPartsStandsBare() {
        let views = elementViews()
        let bare = Set(views.filter { $0.view is NSControl }.map { "\(type(of: $0.view))" })
        let held = Set(views.filter { $0.view is AppKitHoldingControl }.map(\.name))
        XCTAssertEqual(bare, [
            "AppKitButtonView", "AppKitCheckBoxView", "AppKitColorPickerView", "AppKitToggleButtonView",
        ])
        XCTAssertEqual(held, [
            "DatePicker", "Picker(segmented)", "Picker(tabBar)", "SearchField", "Slider", "Stepper", "TimePicker",
        ])
    }

    /// What the host gives an element's view - its direction, its tooltip, its context menu - the held control
    /// lays itself out by, shows and opens: the control is the element.
    func testWhatTheElementsViewIsGivenReachesItsControl() {
        let slider = NSSlider()
        let holder = AppKitControlHolder(slider)
        let menu = NSMenu()
        holder.userInterfaceLayoutDirection = .rightToLeft
        holder.toolTip = "Volume"
        holder.menu = menu
        XCTAssertEqual(slider.userInterfaceLayoutDirection, .rightToLeft)
        XCTAssertEqual(slider.toolTip, "Volume")
        XCTAssertIdentical(slider.menu, menu)
        holder.userInterfaceLayoutDirection = .leftToRight
        holder.toolTip = nil
        holder.menu = nil
        XCTAssertEqual(slider.userInterfaceLayoutDirection, .leftToRight)
        XCTAssertNil(slider.toolTip)
        XCTAssertNil(slider.menu)
    }

    /// A held control measures, stands on its words' line and fills its place as it would standing bare - a bar of tabs with
    /// its glass's rim around it.
    func testAHeldControlMeasuresAsItsControl() throws {
        let held = elementViews().compactMap { $0.view as? AppKitHoldingControl }
        XCTAssertEqual(held.count, 7)
        for holder in held {
            let control = holder.presentedControl
            let onGlass = (control as? NSSegmentedControl)?.borderShape == .capsule
            let (named, rim) = ("\(type(of: control)), on glass \(onGlass)", onGlass ? 4.0 : 0)
            let (held, bare) = (AppKitLayoutChild(view: holder), AppKitLayoutChild(view: control))
            XCTAssertEqual(held.fittingSize().width, bare.fittingSize().width + 2 * rim, named)
            XCTAssertEqual(held.fittingSize().height, bare.fittingSize().height + 2 * rim, named)
            XCTAssertEqual(held.firstBaseline(offered: nil), bare.firstBaseline(offered: nil).map { $0 + rim }, named)
            XCTAssertEqual(holder.lastBaselineOffsetFromBottom, control.lastBaselineOffsetFromBottom + rim, named)
            holder.frame = NSRect(x: 10, y: 20, width: 230, height: 40)
            holder.layoutSubtreeIfNeeded()
            XCTAssertEqual(control.frame, holder.bounds.insetBy(dx: rim, dy: rim), named)
        }
    }
}
#endif
