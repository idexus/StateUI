// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A view the browser's drag lifts, as the drag takes its picture.
@MainActor
final class WebDragPictureTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    /// A VIEW LIFTED IS PICTURED AS IT IS SEEN: a chip whose background lets the panel behind it through wears, for
    /// the drag's picture, its own background over the panel's, and its own alone again after - Safari on iOS lays
    /// the picture on a white or black platter of its own, where the chip stood as a black box in the dark; a view
    /// whose background hides what is under it is left as it is.
    func testAViewLiftedIsPicturedAsItIsSeen() throws {
        let host = WebRuntime.running {
            VStack {
                Text("Alpha").padding(8).background(Color(red: 0, green: 0, blue: 0, opacity: 0.2))
                    .dragText("Alpha").accessibilityIdentifier("chip")
                Text("Beta").padding(8).background(Color(red: 255, green: 255, blue: 255))
                    .dragText("Beta").accessibilityIdentifier("solid")
            }
            .padding(20)
            .background(Color(red: 42, green: 33, blue: 84))
        }
        defer { host.finish() }
        let chip = "document.querySelector('[data-identifier=chip]')"
        let solid = "document.querySelector('[data-identifier=solid]')"
        host.settle { (try? WebBrowser.truth("!!\(chip) && \(chip).draggable", on: 0)) == true }
        let worn = { (node: String) throws -> String? in
            try WebBrowser.evaluate("""
                ((node) => [getComputedStyle(node).backgroundImage, getComputedStyle(node).backgroundColor].join(' over '))(\(node))
                """, on: 0)
        }
        let lifted = { (node: String) throws -> String? in
            try WebBrowser.evaluate("""
                ((node) => {
                  node.dispatchEvent(new DragEvent('dragstart', { bubbles: true, cancelable: true, dataTransfer: new DataTransfer() }));
                  return [getComputedStyle(node).backgroundImage, getComputedStyle(node).backgroundColor].join(' over ');
                })(\(node))
                """, on: 0)
        }

        XCTAssertEqual(
            try lifted(chip), "linear-gradient(rgba(0, 0, 0, 0.2), rgba(0, 0, 0, 0.2)) over rgb(42, 33, 84)",
            "its own background over the panel's")
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(try worn(chip), "none over rgba(0, 0, 0, 0.2)", "its own again once the picture is taken")
        XCTAssertEqual(try lifted(solid), "none over rgb(255, 255, 255)", "a background hiding what is under it")
    }

    /// ON A PLATTER OF ITS OWN A LIFTED VIEW IS PICTURED ON WHAT STANDS BEHIND IT: Safari on iOS lays a drag's
    /// picture on a white or black platter, which showed past a rounded view's corners; there the picture is a copy
    /// of the view on a square of the backgrounds behind it, as large as its box, gone once the drag has it.
    func testOnAPlatterALiftedViewIsPicturedOnWhatStandsBehindIt() throws {
        let host = WebRuntime.running {
            VStack {
                ZStack { Text("Alpha").padding(8) }
                    .background(Color(red: 255, green: 255, blue: 255)).shape(.roundedRectangle(8))
                    .dragText("Alpha").accessibilityIdentifier("chip")
            }
            .padding(20)
            .background(Color(red: 42, green: 33, blue: 84))
        }
        defer { host.finish() }
        let chip = "document.querySelector('[data-identifier=chip]')"
        host.settle { (try? WebBrowser.truth("!!\(chip) && \(chip).draggable", on: 0)) == true }

        let pictured = try WebBrowser.evaluate("""
            ((node) => {
              Object.defineProperty(navigator, 'userAgent', { configurable: true,
                get: () => 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15' });
              const transfer = new DataTransfer();
              let given = null;
              transfer.setDragImage = (picture) => { given = picture; };
              node.dispatchEvent(new DragEvent('dragstart', { bubbles: true, cancelable: true, dataTransfer: transfer }));
              delete navigator.userAgent;
              if (!given) return 'no picture';
              const box = node.getBoundingClientRect(), drawn = given.getBoundingClientRect();
              return [getComputedStyle(given).backgroundColor, Math.round(drawn.width - box.width),
                Math.round(drawn.height - box.height), given.textContent.trim(),
                document.querySelectorAll('[data-identifier=chip]').length].join(' | ');
            })(\(chip))
            """, on: 0)
        for _ in 0..<3 { host.step() }

        XCTAssertEqual(pictured, "rgb(42, 33, 84) | 0 | 0 | Alpha | 1", "the chip on the panel's color, its own size")
        XCTAssertEqual(try WebBrowser.number("document.body.lastElementChild.textContent.trim() === 'Alpha' ? 1 : 0", on: 0),
            0, "the picture gone once the drag has it")
    }

    /// A BACKGROUND THE APPLICATION WRITES AS THE DRAG STARTS STAYS once the drag's picture is taken.
    func testTheDragPictureLeavesANewBackgroundAlone() throws {
        let used = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Text("Coupon")
                    .padding(8)
                    .background(used.wrappedValue
                        ? Color(red: 10, green: 90, blue: 150)
                        : Color(red: 0, green: 0, blue: 0, opacity: 0.2))
                    .dragText("SAVE")
                    .onDragStarting { used.wrappedValue = true }
                    .accessibilityIdentifier("coupon")
            }
            .background(Color(red: 42, green: 33, blue: 84))
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }

        let chip = "document.querySelector('[data-identifier=coupon]')"
        try WebBrowser.run("""
            const chip = \(chip);
            const transfer = new DataTransfer();
            chip.dispatchEvent(new DragEvent('dragstart', {
                bubbles: true, cancelable: true, dataTransfer: transfer
            }));
            chip.dispatchEvent(new DragEvent('dragend', {
                bubbles: true, dataTransfer: transfer
            }));
            window.pictureTimerPassed = false;
            setTimeout(() => { window.pictureTimerPassed = true; }, 0);
            """)

        host.settle {
            (try? WebBrowser.truth("window.pictureTimerPassed", on: 0)) == true
        }
        XCTAssertTrue(try WebBrowser.truth("window.pictureTimerPassed", on: 0))
        try WebBrowser.run("delete window.pictureTimerPassed")

        XCTAssertTrue(used.wrappedValue)
        XCTAssertEqual(try WebBrowser.evaluate(
            "getComputedStyle(\(chip)).backgroundColor", on: 0),
            "rgb(10, 90, 150)",
            "the drag picture restored the previous background")
    }
}
