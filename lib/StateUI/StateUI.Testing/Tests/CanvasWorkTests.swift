// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class CanvasWorkTests: XCTestCase {
    private final class Work {
        var builds = 0
        var sizes: [Size] = []
        var samples: [Double] = []

        func curve(_ size: Size, _ value: Double, count: Int) -> DrawCommand {
            sizes.append(size)
            samples.append(value)
            let path = PathGeometry(from: .zero) { p in
                for index in 1..<count {
                    p.line(to: Point(x: Double(index) / Double(count - 1) * size.width, y: value * size.height))
                }
            }
            return Draw.strokePath(path)
        }
    }

    func testAFrameDrawsOnceAtAnySeriesLengthAndLeavesTheBodyAlone() async throws {
        for count in [8, 128, 1024] {
            let progress = State(wrappedValue: 0.0)
            let work = Work()
            let clock = TestClock()
            let room = TestLayout(size: Size(width: 512, height: 88))
            func chart() -> some View {
                work.builds += 1
                return Canvas(sampling: progress.projectedValue) { size, position in
                    work.curve(size, position.value, count: count)
                }
                .motionLaw(.eased(.milliseconds(320), curve: .linear), for: progress.projectedValue)
            }
            let window = try await TestWindow(configuration: .init(layout: room), clock: clock) { chart() }
            let builds = work.builds
            progress.wrappedValue = 1
            try await window.flush()
            var times: [Duration] = []
            for _ in 0..<20 {
                let prior = work.samples.count
                let start = ContinuousClock.now
                try await clock.advance(by: .milliseconds(16), step: .milliseconds(16))
                times.append(start.duration(to: .now))
                XCTAssertEqual(work.samples.count, prior + 1, "one projection for one changed frame")
            }
            XCTAssertEqual(work.builds, builds)
            XCTAssertEqual(work.samples.last, 1)
            XCTAssertEqual(work.sizes.last, Size(width: 512, height: 88))
            try await window.close()
            #if !DEBUG
            times.sort()
            print("Canvas \(count) points, 20 model frames, p50 \(times[9]), p95 \(times[18])")
            #endif
        }
    }
}
