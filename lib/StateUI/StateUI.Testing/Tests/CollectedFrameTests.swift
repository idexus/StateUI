// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI
import StateUITesting
import XCTest

@MainActor final class CollectedFrameTests: XCTestCase {
    func testScrollTargetsUseLocalFrameAlignmentAndDisappearWithTheView() async throws {
        enum Target { case row }
        let shown = State(wrappedValue: true)
        var frames: FrameSet<Target>?
        let room = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: room)) {
            ScrollView {
                VStack {
                    Rectangle().height(160)
                    if shown.wrappedValue { Rectangle().height(20).frameKey(Target.row) }
                    Rectangle().height(200)
                }.spacing(0)
            }.onFramesChanged(for: Target.self) { frames = $0 }
        }
        let first = try XCTUnwrap(frames)
        XCTAssertEqual(first.scrollOffset(for: .row, alignment: .start, inset: 8), Point(x: 0, y: 152))
        XCTAssertEqual(first.scrollOffset(for: .row, alignment: .center)?.y, 120)
        XCTAssertEqual(first.scrollOffset(for: .row, alignment: .end)?.y, 80)
        XCTAssertEqual(first.scrollOffset(for: .row)?.y, 80)
        XCTAssertNil(first.scrollOffset(for: .row, inset: 50))
        try await window.resize(to: Size(width: 200, height: 130))
        XCTAssertEqual(frames?.scrollOffset(for: .row)?.y, 50)
        shown.wrappedValue = false
        try await window.flush()
        XCTAssertNil(frames?.scrollOffset(for: .row))
        try await window.close()
    }

    func testFramesAreScopedCoherentAndRemoved() async throws {
        let shows = State(wrappedValue: true)
        var reports: [FrameSet<Int>] = []
        let layout = TestLayout(size: Size(width: 200, height: 100))
        let window = try await TestWindow(configuration: .init(layout: layout)) {
            HStack {
                Text("One").width(60).height(30).frameKey(1)
                if shows.wrappedValue { Text("Two").width(80).height(30).frameKey(2) }
            }
            .spacing(0)
            .onFramesChanged(for: Int.self) { reports.append($0) }
        }
        let first = try XCTUnwrap(reports.last)
        let second = try XCTUnwrap(first.visible(2))
        XCTAssertEqual(second.width, 80)
        XCTAssertTrue(first.contains(Point(x: second.x + 1, y: second.y + 1), in: 2))
        let count = reports.count
        try await window.flush()
        XCTAssertEqual(reports.count, count)
        shows.wrappedValue = false
        try await window.flush()
        let next = try XCTUnwrap(reports.last)
        XCTAssertGreaterThan(next.revision, first.revision)
        XCTAssertNil(next[2])
        try await window.close()
    }

    func testComposedKeySurvivesAChangeOfContent() async throws {
        let title = State(wrappedValue: "A")
        var frames: FrameSet<String>?
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 180, height: 70)))) {
            ZStack {
                Caption(title: title.wrappedValue).frameKey("label")
            }.onFramesChanged(for: String.self) { frames = $0 }
        }
        XCTAssertNotNil(frames?["label"])
        title.wrappedValue = "B"
        try await window.flush()
        XCTAssertNotNil(frames?["label"])
        try await window.close()
    }

    func testReusingTheSameKeyAfterRemovalGivesANewRevision() async throws {
        let shows = State(wrappedValue: true)
        var frames: FrameSet<String>?
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 180, height: 70)))) {
            ZStack {
                if shows.wrappedValue {
                    Text("Item").frameKey("port").id("item")
                }
            }.onFramesChanged(for: String.self) { frames = $0 }
        }
        let first = try XCTUnwrap(frames)
        shows.wrappedValue = false
        try await window.flush()
        XCTAssertNil(frames?.visible("port"))
        shows.wrappedValue = true
        try await window.flush()
        XCTAssertEqual(first.visible("port"), frames?.visible("port"))
        XCTAssertGreaterThan(try XCTUnwrap(frames?.revision), first.revision)
        try await window.resize(to: Size(width: 70, height: 180))
        XCTAssertEqual(frames?.visible("port")?.width, 70)
        try await window.close()
    }

    func testDuplicateKeysAreNotTargets() async throws {
        var seen: FrameSet<String>?
        let window = try await TestWindow(configuration: .init(layout: TestLayout(size: Size(width: 180, height: 70)))) {
            ZStack {
                Text("A").frameKey("same")
                Text("B").frameKey("same")
            }.onFramesChanged(for: String.self) { seen = $0 }
        }
        XCTAssertNil(try XCTUnwrap(seen)["same"])
        try await window.close()
    }
}

private struct Caption: View {
    let title: String
    var body: some View { Text(title) }
}
