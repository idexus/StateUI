// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

@MainActor
final class WebLocalDropOwnerTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    func testOuterDropSurfaceCannotOverrideInnerRefusal() throws {
        let outer = LocalDrag<Int>(), inner = LocalDrag<Int>()
        let preview = State<Int?>(wrappedValue: nil)
        let host = WebRuntime.running {
            ZStack {
                ZStack {
                    Rectangle().width(40).height(40).dragValue(17, in: inner)
                        .accessibilityIdentifier("source")
                }
                .width(100).height(80).accessibilityIdentifier("inner")
                .onLocalDrop(in: inner, proposing: { _ in nil }, preview: preview.projectedValue) { _ in }
            }
            .width(200).height(160).onLocalDropUpdated(in: outer) { _ in }
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }
        let source = "document.querySelector('[data-identifier=source]')"
        let target = "document.querySelector('[data-identifier=inner]')"
        try WebBrowser.run("""
            const node = \(source), box = node.getBoundingClientRect();
            // A stand-in that keeps what is written: Chromium ignores dropEffect written on a DataTransfer made by
            // a script, so the candidate's test read "none" whatever the handlers wrote.
            const dataTransfer = { types: [], effectAllowed: 'none', dropEffect: 'none', writes: [],
                setData(kind) { this.types.push(kind); } };
            let effect = 'none';
            Object.defineProperty(dataTransfer, 'dropEffect', {
                get() { return effect; }, set(value) { effect = value; dataTransfer.writes.push(value); } });
            window.codexDrag = (to, type) => {
                const drag = new Event(type, { bubbles: true, cancelable: true });
                for (const [name, value] of [['dataTransfer', dataTransfer], ['clientX', box.left + 5], ['clientY', box.top + 5]]) {
                    Object.defineProperty(drag, name, { value });
                }
                return to.dispatchEvent(drag);
            };
            window.codexEffect = () => dataTransfer.dropEffect + ' after ' + dataTransfer.writes.join(',');
            window.codexDrag(node, 'dragstart');
            """)
        for _ in 0..<12 {
            guard try !WebBrowser.truth("\(target).stateuiRefusesParts === true", on: 0) else { break }
            host.step()
        }
        XCTAssertTrue(try WebBrowser.truth("\(target).stateuiRefusesParts === true", on: 0))
        try WebBrowser.run("window.codexDrag(\(target), 'dragover')")
        let result = try WebBrowser.evaluate("window.codexEffect()", on: 0)
        try WebBrowser.run("window.codexDrag(\(source), 'dragend'); delete window.codexDrag; delete window.codexEffect")
        XCTAssertEqual(result, "none after none", "The outer surface does not own the inner drag")
    }
}
