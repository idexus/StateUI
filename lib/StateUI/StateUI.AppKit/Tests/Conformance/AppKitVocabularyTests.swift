// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
import XCTest

/// The AppKit driver whose host says one line as each start's page steps the `saying`th time - the first the specimen
/// standing wearing none, the second the first case written - its log, as every driver's, the lines since the host
/// started: an older one held before the first.
@MainActor
private final class SayingOnceEachStart: HostDriver {
    let driver = AppKitDriver()
    private let saying: Int
    private var lines = ["a line from before"]
    private var steps = 0

    init(saying: Int) {
        self.saying = saying
    }
    var host: String { driver.host }
    var register: HostRegister { driver.register }
    var cannot: [String: String] { driver.cannot }

    func start(
        clock: DriverClock?, reducesMotion: Bool, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> MountedTree {
        (lines, steps) = ([], 0)
        return driver.start(clock: clock, reducesMotion: reducesMotion, page)
    }

    func step() {
        driver.step()
        steps += 1
        if steps == saying { lines.append("said") }
    }

    func logged() throws -> [String] { lines }
    func perform(_ act: DriverAction, on element: MountedElement) throws { try driver.perform(act, on: element) }
    func held(_ property: PropertyKey, on element: MountedElement) throws -> MemberValue? { try driver.held(property, on: element) }
    func place(of element: MountedElement) throws -> Rect { try driver.place(of: element) }
    func close() { driver.close() }
    func turn() { driver.turn() }
    func frame() { driver.frame() }
    func served() throws -> String { try driver.served() }
    func heldRequests() throws -> (taken: Int, stopped: Int) { try driver.heldRequests() }
}

final class AppKitVocabularyTests: XCTestCase {
    /// Every case of every closed vocabulary, written to each element wearing it, is taken: the page stands and the
    /// log says nothing.
    @MainActor
    func testEveryCaseOfEveryClosedVocabularyIsTaken() throws {
        let driver = AppKitDriver()
        defer { driver.runtime?.finish() }
        XCTAssertEqual(try ClosedVocabularyWalk.untaken(on: driver), [])
    }

    /// What each element's host says is heard, the log counted from its own start: a line said after every start
    /// is one line an element, the first element's after a line held from before.
    @MainActor
    func testEachStartsLogIsHeardFromItsStart() throws {
        let driver = SayingOnceEachStart(saying: 2)
        defer { driver.driver.runtime?.finish() }
        let elements = Array(ClosedVocabularyWalk.walked.prefix(2))
        let untaken = try ClosedVocabularyWalk.untaken(on: driver, elements)

        XCTAssertEqual(untaken.filter { $0.hasSuffix(": said") }.map { $0.prefix { $0 != ":" } },
                       elements.map { Substring($0) })
    }

    /// What the host says of a specimen wearing no case - once a process, whichever page says it first - is no case's.
    @MainActor
    func testWhatTheHostSaysOfTheSpecimenAloneIsNoCases() throws {
        let driver = SayingOnceEachStart(saying: 1)
        defer { driver.driver.runtime?.finish() }
        let untaken = try ClosedVocabularyWalk.untaken(on: driver, Array(ClosedVocabularyWalk.walked.prefix(2)))
        XCTAssertEqual(untaken.filter { $0.hasSuffix(": said") }, [], "the specimen's own words")
    }
}

#endif
