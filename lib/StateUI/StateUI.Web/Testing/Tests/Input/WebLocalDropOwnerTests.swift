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

    /// A VALUE DRAGGED IN THE APPLICATION IS NO TEXT: a view taking text from outside hears nothing of it.
    func testAPrivateDropDoesNotDeliverEmptyText() throws {
        let area = LocalDrag<Int>()
        var draft = "Unsaved words"
        var received: [String] = []

        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                HStack {
                    Text("Tab")
                        .dragValue(7, in: area)
                        .accessibilityIdentifier("source")
                    ZStack { Text("Import text") }
                        .width(140).height(60)
                        .onDropped { words in
                            received.append(words)
                            draft = words
                        }
                        .accessibilityIdentifier("well")
                }
            }
            .width(300).height(100)
            .onLocalDropUpdated(in: area) { _ in }
        }
        defer { host.finish() }

        for _ in 0..<4 { host.step() }

        try WebBrowser.run("""
            const source = document.querySelector('[data-identifier=source]');
            const well = document.querySelector('[data-identifier=well]');
            const transfer = new DataTransfer();
            const send = (node, type) => {
                const box = node.getBoundingClientRect();
                return node.dispatchEvent(new DragEvent(type, {
                    bubbles: true, cancelable: true,
                    clientX: box.left + 5, clientY: box.top + 5,
                    dataTransfer: transfer
                }));
            };
            send(source, 'dragstart');
            if (![...transfer.types].includes('application/x-stateui-local-value')
                || [...transfer.types].includes('text/plain'))
                throw new Error('the source did not begin a private drag');
            if (send(well, 'dragover'))
                throw new Error('the enclosing surface did not accept the drag');
            send(well, 'drop');
            send(source, 'dragend');
            """)
        host.step()

        XCTAssertEqual(received, [], "a private value was delivered as text")
        XCTAssertEqual(draft, "Unsaved words", "a tab erased the draft")
    }

    /// A RELEASE DOES WHAT WAS PREVIEWED LAST or nothing: a destination that changed since is refused.
    func testTheDropCannotReplaceTheLastPreview() throws {
        let area = LocalDrag<Int>()
        let destination = State(wrappedValue: 2)
        let preview = State<Int?>(wrappedValue: nil)
        var performed: [Int] = []

        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                Rectangle().width(40).height(40)
                    .dragValue(1, in: area)
                    .accessibilityIdentifier("source")
            }
            .width(200).height(100)
            .onLocalDrop(
                in: area,
                proposing: { _ in destination.wrappedValue },
                preview: preview.projectedValue
            ) { performed.append($0) }
            .accessibilityIdentifier("surface")
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }

        try WebBrowser.run("""
            const source = document.querySelector('[data-identifier=source]');
            const surface = document.querySelector('[data-identifier=surface]');
            const box = source.getBoundingClientRect();
            const data = {
                types: [], dropEffect: 'none',
                setData(type) { this.types.push(type); }
            };
            window.sendPart = (type) => {
                const node = type === 'dragstart' || type === 'dragend'
                    ? source : surface;
                const event = new Event(type, {
                    bubbles: true, cancelable: true
                });
                for (const [name, value] of [
                    ['dataTransfer', data],
                    ['clientX', box.left + 5],
                    ['clientY', box.top + 5]
                ]) Object.defineProperty(event, name, { value });
                node.dispatchEvent(event);
            };
            window.sendPart('dragstart');
            window.sendPart('dragover');
            """)
        host.step()
        XCTAssertEqual(preview.wrappedValue, 2)

        destination.wrappedValue = 3

        try WebBrowser.run("""
            window.sendPart('drop');
            window.sendPart('dragend');
            delete window.sendPart;
            """)
        host.step()

        XCTAssertNil(preview.wrappedValue)
        XCTAssertEqual(performed, [],
                       "release replaced the preview and performed 3")
    }
}
