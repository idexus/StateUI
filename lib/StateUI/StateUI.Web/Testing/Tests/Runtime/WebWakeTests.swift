// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@testable import StateUIWeb
import XCTest

/// The page calls the program again when it asked: a browser counts a timer's delay in 32 bits, so a wait past
/// twenty-four days is asked for in parts, each woken to find its time not come and asking for the rest.
@MainActor
final class WebWakeTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A delayed first timer asks for the rest of the wait without waking the sleeper.
    func testADelayedFirstTimerAsksForTheRestOfTheWait() throws {
        let host = WebRuntime.running { Text("Waiting") }
        defer { host.finish() }
        // Design: docs/design/platforms/web/runtime.md#the-relay
        try WebBrowser.run("""
            globalThis.waitTest = { timer: setTimeout, asked: [], ended: false };
            globalThis.setTimeout = (run, delay, ...rest) => {
              const test = waitTest, timer = test.timer;
              if (delay < 1e9) return timer(run, delay, ...rest);
              test.asked.push(delay);
              if (test.ended) return timer(run, delay, ...rest);
              return timer(() => {
                test.ended = true;
                test.asked.push('ended');
                run();
              }, 250, ...rest);
            }
            """)
        defer { try? WebBrowser.run("globalThis.setTimeout = waitTest.timer; delete globalThis.waitTest") }
        var woke = false
        let sleeper = Task { @MainActor in
            try await Task.sleep(for: .seconds(30 * 86_400))
            woke = true
        }
        defer { sleeper.cancel() }

        let deadline = ContinuousClock.now + .seconds(5)
        while try !WebBrowser.truth("waitTest.asked.length > 0", on: 0), ContinuousClock.now < deadline {
            host.step()
        }
        while try !WebBrowser.truth("waitTest.ended", on: 0), ContinuousClock.now < deadline {
            WebBrowser.pause()
        }

        let asked = try XCTUnwrap(WebBrowser.evaluate("waitTest.asked.join(',')", on: 0)).split(separator: ",")
        let ended = try XCTUnwrap(asked.firstIndex(of: "ended"), "the timer never fired: \(asked)")
        XCTAssertEqual(Set(asked[..<ended]), ["2147483647"], "the first part: \(asked)")
        XCTAssertEqual(Set(asked.dropFirst(ended + 1)), ["2147483647"], "the rest: \(asked)")
        XCTAssertFalse(woke, "nothing kept for later ran before its time")
    }

    func testAWaitPastWhatATimerCountsIsAskedForInParts() throws {
        _ = try WebBrowser.evaluate("""
            (globalThis.asked = [], globalThis.timerAsBefore = setTimeout,
             globalThis.setTimeout = (run, delay, ...rest) => { asked.push(delay); return timerAsBefore(run, delay, ...rest) },
             '')
            """, on: 0)
        defer { _ = try? WebBrowser.evaluate("(globalThis.setTimeout = timerAsBefore, '')", on: 0) }

        WebRelay.wake(after: 30 * 86_400_000)
        WebRelay.wake(after: 1_000)

        XCTAssertEqual(try WebBrowser.evaluate("asked.join(',')", on: 0), "2147483647,1000")
    }
}
