// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A page popped from a stack never shows through the one it goes back to, nor that one through it: read off the
// page's own computed styles, frame after frame of the way back.

import StateUI
@_spi(Host) import StateUIHost
import StateUIConformance
@testable import StateUIWeb
import XCTest

@MainActor
final class WebPoppedPageTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    override func tearDown() async throws {
        WebBrowser.ask([("density", .number(1))])
    }

    /// The stack's pages as they are drawn: how many, and the top one's opacity, color and layers over the color.
    private struct Drawn: Equatable {
        var pages = 0
        var opacity = 0.0
        var color = ""
        var layers = ""

        /// Whether nothing under the top page is seen through it.
        var hidesTheRest: Bool { pages < 2 || opacity == 1 && color.hasPrefix("rgb(") }
    }

    private func drawn() throws -> Drawn {
        let read = try XCTUnwrap(WebBrowser.evaluate("""
            (() => {
              const seen = [...document.querySelectorAll('.stateui-stack > *')]
                .filter((e) => getComputedStyle(e).display !== 'none' && getComputedStyle(e).visibility !== 'hidden');
              if (!seen.length) return '0|0||';
              const top = getComputedStyle(seen.at(-1));
              return [seen.length, top.opacity, top.backgroundColor, top.backgroundImage].join('|');
            })()
            """, on: 0)).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        return Drawn(pages: Int(read[0]) ?? 0, opacity: Double(read[1]) ?? 0, color: read[2], layers: read[3])
    }

    /// A stack of a page over its root.
    private func stack(_ path: State<[Int]>, writing write: @escaping @MainActor (WindowSession) -> Void = { _ in }) -> some View {
        NavigationStack(path.projectedValue) {
            WindowSessionPage(write).pageTitle("Root")
        } destination: { _ in
            Text("Next").pageTitle("Next")
        }
    }

    /// Every frame of a pop on a page `width` across, `page` holding the stack on `path`.
    private func framesOfAPop(
        width: Double, path: State<[Int]>, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) throws -> [Drawn] {
        WebBrowser.ask([("density", .number(1)), ("width", .number(width))])
        let clock = DriverClock()
        let host = WebRuntime.running(clock: clock, page)
        defer { host.finish() }
        host.settle { (try? self.drawn().pages) == 1 }
        XCTAssertEqual(try drawn().pages, 1, "the page pushed alone")

        path.wrappedValue = []
        host.runtime.pump.turn()
        var frames = [try drawn()]
        for _ in 0..<40 {
            clock.now += 16
            host.frame()
            frames.append(try drawn())
        }
        XCTAssertEqual(frames.last?.pages, 1, "the page gone back to alone")
        return frames
    }

    /// ON A WIDE PAGE A PAGE POPPED IS GONE AS THE ONE UNDER IT RETURNS: the words of the two are never drawn
    /// together.
    func testOnAWidePageAPagePoppedIsGoneAtOnce() throws {
        let path = State(wrappedValue: [1])
        let frames = try framesOfAPop(width: 1280, path: path) { self.stack(path) }
        XCTAssertEqual(frames.filter { $0.pages > 1 }, [])
    }

    /// ON A PHONE A PAGE SLIDING OUT HIDES THE ONE UNDER IT, wherever its stack stands: opaque in every frame, in the
    /// color of what it stands on.
    func testOnAPhoneAPageSlidingOutHidesTheOneUnderIt() throws {
        let violet = Color(hex: 0x2A2154)
        let path = State(wrappedValue: [1])
        let places: [(name: String, layer: String, page: @MainActor () -> any View)] = [
            ("a window saying nothing", "", { self.stack(path) }),
            ("a window of one color", "rgb(42, 33, 84)", { self.stack(path) { $0.background = .color(violet) } }),
            ("a translucent window", "rgba(42, 33, 84, 0.5)", {
                self.stack(path) { $0.background = .color(violet.opacity(0.5)) }
            }),
            ("a sheet", "rgb(42, 33, 84)", {
                WindowSessionPage(beside: [
                    Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) { self.stack(path) },
                ]) { $0.background = .color(violet) }
            }),
            ("a sidebar", "", {
                SidebarView {
                    self.stack(path)
                } detail: {
                    Text("Detail").pageTitle("Detail")
                }
            }),
        ]
        for place in places {
            path.wrappedValue = [1]
            let frames = try framesOfAPop(width: 390, path: path, place.page)
            let sliding = frames.filter { $0.pages > 1 }
            XCTAssertGreaterThan(sliding.count, 5, "\(place.name): the page slides out")
            XCTAssertEqual(sliding.filter { !$0.hidesTheRest }.first, nil, "\(place.name): seen through")
            XCTAssertTrue(sliding.allSatisfy { $0.layers.contains(place.layer) || place.layer.isEmpty },
                          "\(place.name): \(sliding.first?.layers ?? "-")")
        }
    }

    /// A PAGE OF A BACKGROUND OF ITS OWN SLIDES OUT ON IT.
    func testAPageOfItsOwnBackgroundSlidesOutOnIt() throws {
        let path = State(wrappedValue: [1])
        let frames = try framesOfAPop(width: 390, path: path) {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root")
            } destination: { _ in
                Text("Next").pageTitle("Next").pageBackground(Color(hex: 0x0F766E))
            }
        }
        let sliding = frames.filter { $0.pages > 1 }
        XCTAssertGreaterThan(sliding.count, 5, "the page slides out")
        XCTAssertEqual(Set(sliding.map(\.color)), ["rgb(15, 118, 110)"])
        XCTAssertEqual(Set(sliding.map(\.layers)), ["none"])
    }
}
