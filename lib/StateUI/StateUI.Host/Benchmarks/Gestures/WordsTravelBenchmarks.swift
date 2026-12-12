// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Fifty captions whose words shrink, their boxes traveling to their new width on the frames.
/// Design: docs/design/host/benchmarks.md#the-gestures
@MainActor
final class WordsTravelBenchmarks: XCTestCase {
    /// WORDS ON THE WAY ARE LAID OUT ONCE: each caption's words are laid out at the size they take where its box is
    /// bound, as the box sets out, and never again on the frames it travels - nor as it lands. Words laid out at the
    /// box's every size took one layout a caption a frame.
    func testFiftyCaptionsShrinkOnTheFrames() {
        let animator = Animator()
        var now = 0.0
        let layouts = TravelingLayouts(animator: animator, now: { now }, reducesMotion: { false })
        let places = TravelingPlaces()
        places.travelingLayouts = layouts
        layouts.applicationLaw = .eased(.milliseconds(240), curve: .linear)
        let captions = (0..<50).map { _ in Caption() }
        func arrange(_ width: Double) {
            places.patchArrived()
            places.begin(width: 400, height: 1_200)
            for (index, caption) in captions.enumerated() {
                var values = LayoutValues()
                values.words = .bare
                places.place(
                    caption, mount: UInt64(index + 1), at: Rect(x: 0, y: Double(index) * 24, width: width, height: 20),
                    values: values, natural: { _ in Size(width: width, height: 20) }, enter: nil)
            }
        }
        arrange(160)
        let before = captions.reduce(0) { $0 + $1.layouts }
        arrange(80)
        let watch = ContinuousClock()
        var times: [Duration] = []
        for frame in 1...16 {
            now = Double(frame) * 16
            times.append(watch.measure { layouts.follow(animator.advance(to: now)) })
        }
        let laidOut = captions.reduce(0) { $0 + $1.layouts } - before
        let median = times.sorted()[times.count / 2]
        print("StateUI benchmark captions, fifty shrinking on the frames: 16 steps, median \(median); words laid out \(laidOut)")

        XCTAssertFalse(animator.isMoving, "every box has landed")
        XCTAssertEqual(captions.map(\.placedFrame.width), Array(repeating: 80, count: 50))
        XCTAssertEqual(laidOut, 50, "once each, where its box is bound")
    }
}

/// A caption counting how often its words are laid out: at its box's size, or at its words' frame's while it has one.
@MainActor
private final class Caption: PlacedView {
    var placedFrame = Rect(x: 0, y: 0, width: 0, height: 0) {
        didSet { layOut() }
    }
    var heldWords: Size?
    var wordsFrame: Rect? {
        didSet { layOut() }
    }
    let takesWordsFrame = true

    /// How often its words were laid out.
    private(set) var layouts = 0
    private var laidOutAt: Size?

    private func layOut() {
        let size = wordsFrame.map { Size(width: $0.width, height: $0.height) }
            ?? Size(width: placedFrame.width, height: placedFrame.height)
        guard size != laidOutAt else { return }
        layouts += 1
        laidOutAt = size
    }
}
