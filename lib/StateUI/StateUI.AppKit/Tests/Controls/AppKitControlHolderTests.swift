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
        for kind in [PickerKind.menu, .segmented, .radio] {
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
        XCTAssertEqual(held, ["DatePicker", "Picker(segmented)", "SearchField", "Slider", "Stepper", "TimePicker"])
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

    /// A held control measures, stands on its words' line and fills its place as it would standing bare.
    func testAHeldControlMeasuresAsItsControl() throws {
        let held = elementViews().compactMap { $0.view as? AppKitHoldingControl }
        XCTAssertEqual(held.count, 6)
        for holder in held {
            let control = holder.presentedControl
            let named = "\(type(of: control))"
            XCTAssertEqual(
                AppKitLayoutChild(view: holder).fittingSize(), AppKitLayoutChild(view: control).fittingSize(), named)
            XCTAssertEqual(AppKitLayoutChild(view: holder).firstBaseline(offered: nil),
                           AppKitLayoutChild(view: control).firstBaseline(offered: nil), named)
            XCTAssertEqual(holder.lastBaselineOffsetFromBottom, control.lastBaselineOffsetFromBottom, named)
            holder.frame = NSRect(x: 10, y: 20, width: 230, height: 40)
            holder.layoutSubtreeIfNeeded()
            XCTAssertEqual(control.frame, holder.bounds, named)
        }
    }
}
#endif
