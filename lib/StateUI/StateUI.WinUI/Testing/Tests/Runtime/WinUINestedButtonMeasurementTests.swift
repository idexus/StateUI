// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWinUI
@testable import StateUIWinUIDriver
import XCTest
import CStateUIWinUI

@MainActor
private final class MeasuredStrip {
    var widths: [Double] = []

    func record(_ width: Double) {
        if widths.last != width { widths.append(width) }
    }
}

@MainActor
private struct ButtonStrip: View {
    let name: String
    var body: some View {
        HStack {
            Button { } label: { Label("Zadania", icon: .checkmark) }.textColor(.green).id(name + "1")
            Button { } label: { Label("Powiadomienia", icon: .warning) }.textColor(.red).id(name + "2")
        }
        .spacing(2)
    }
}

@MainActor
private struct FittingStrip: View {
    let name: String
    let reading: MeasuredStrip
    var clips = true

    var body: some View {
        Layout([0]) { _ in
            ZStack { ButtonStrip(name: name) }.clipsContent(clips).id(name + "holder")
        } placements: { context in
            let natural = context.subviews[0].sizeThatFits()
            reading.record(natural.width)
            return [Placement(Rect(x: 0, y: 0, width: natural.width, height: max(32, natural.height)))]
        }
        .measure { context in
            let natural = context.subviews[0].sizeThatFits()
            return Size(width: context.proposal.width ?? 30, height: max(32, natural.height))
        }
    }
}

final class WinUINestedButtonMeasurementTests: XCTestCase {
    func testIndependentSplitAndCustomLayoutsUseTheNativeSizeOfBothCaptions() throws {
        try onUIThread {
            let alone = MeasuredStrip(), nested = MeasuredStrip()
            let horizontal = MeasuredStrip(), vertical = MeasuredStrip(), uncut = MeasuredStrip()
            let host = WinUIRuntime.running(reducesMotion: true, room: Size(width: 1200, height: 800)) {
                Grid {
                    ButtonStrip(name: "plain").gridRow(0)
                    FittingStrip(name: "program", reading: alone).gridRow(1)
                    SplitView(.horizontal) {
                        Rectangle().splitLength(.fixed(128))
                        SplitView(.vertical) {
                            FittingStrip(name: "nested", reading: nested)
                            Rectangle()
                        }
                        Rectangle().splitLength(.fixed(128))
                    }.gridRow(2)
                    SplitView(.horizontal) {
                        FittingStrip(name: "horizontal", reading: horizontal)
                        FittingStrip(name: "uncut", reading: uncut, clips: false)
                    }.gridRow(3)
                    SplitView(.vertical) {
                        FittingStrip(name: "vertical", reading: vertical)
                        Rectangle()
                    }.gridRow(4)
                }.rows(.automatic, .automatic, .fill, .fill, .fill)
            }
            defer { host.finish() }
            host.settle { !nested.widths.isEmpty }
            host.frame()
            @MainActor func button(_ key: String) throws -> WinUIButtonView {
                try XCTUnwrap(host.view(id: .named(key)) as? WinUIButtonView, key)
            }
            @MainActor func captionWidth(_ view: WinUIButtonView) throws -> Double {
                let value = WinUIStrings.read { stateui_winui_read(view.handle, "captionWidth", $0, $1) }
                return try XCTUnwrap(Double(value))
            }
            let reference = try [button("plain1"), button("plain2")]
            let widths = reference.map { $0.measure(width: nil, height: nil).width }
            let captions = try reference.map { try captionWidth($0) }
            XCTAssertTrue(captions.allSatisfy { $0 > 0 })
            for (name, read) in [("program", alone), ("nested", nested),
                                 ("horizontal", horizontal), ("uncut", uncut), ("vertical", vertical)] {
                let views = try [button(name + "1"), button(name + "2")]
                XCTAssertEqual(try views.map { try captionWidth($0) }, captions, name)
                XCTAssertEqual(views.map { $0.measure(width: nil, height: nil).width }, widths, name)
                XCTAssertEqual(views.map { $0.frame.width }, widths, name)
                XCTAssertEqual(try XCTUnwrap(read.widths.last), widths.reduce(2, +), accuracy: 1, name)
            }
        }
    }
}
