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

    /// A SOURCE TURNED OFF AS IT IS DRAGGED HEARS ITS END, and can be turned on by it.
    func testTurningOffATextSourceDoesNotLoseItsEnd() throws {
        let available = State(wrappedValue: true)
        var events: [String] = []

        let host = WebRuntime.running(reducesMotion: true) {
            Text("Letter")
                .dragText("Letter")
                .isDraggable(available.projectedValue)
                .onDragStarting {
                    events.append("start")
                    available.wrappedValue = false
                }
                .onDragEnded {
                    events.append("end")
                    available.wrappedValue = true
                }
                .accessibilityIdentifier("source")
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }

        try WebBrowser.run("""
            const source = document.querySelector(
                '[data-identifier=source]');
            window.textTransfer = new DataTransfer();
            source.dispatchEvent(new DragEvent('dragstart', {
                bubbles: true, cancelable: true,
                dataTransfer: window.textTransfer
            }));
            """)
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(events, ["start"])
        XCTAssertFalse(available.wrappedValue)

        try WebBrowser.run("""
            const source = document.querySelector(
                '[data-identifier=source]');
            source.dispatchEvent(new DragEvent('dragend', {
                bubbles: true, dataTransfer: window.textTransfer
            }));
            delete window.textTransfer;
            """)
        for _ in 0..<4 { host.step() }

        XCTAssertEqual(events, ["start", "end"],
                       "the source lost the end of its first drag")
        XCTAssertTrue(available.wrappedValue,
                      "the next drag is permanently disabled")
    }

    /// A CARD DRAWN ASIDE FROM WHERE IT IS LAID OUT IS DROPPED UNDER THE POINTER.
    func testADragFromATranslatedCardLandsUnderThePointer() throws {
        let area = LocalDrag<Int>()
        var endings: [Point] = []

        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                ZStack { Text("Card") }
                    .width(40).height(40)
                    .area(.absolute(Rect(
                        x: 0, y: 0, width: 40, height: 40)))
                    .translationX(80)
                    .dragValue(1, in: area)
                    .accessibilityIdentifier("source")
            }
            .width(200).height(80)
            .layoutDirection(.leftToRight)
            .onLocalDropUpdated(in: area) {
                if $0.phase == .ended { endings.append($0.at) }
            }
            .accessibilityIdentifier("surface")
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }

        try WebBrowser.run("""
            const source = document.querySelector('[data-identifier=source]');
            const surface = document.querySelector('[data-identifier=surface]');
            const room = surface.getBoundingClientRect();
            const card = source.getBoundingClientRect();
            if (Math.abs(card.left - room.left - 80) > 1)
                throw new Error('the card was not translated');

            const data = {
                types: [], dropEffect: 'none',
                setData(type) { this.types.push(type); },
                setDragImage() {}
            };
            const send = (node, type, x) => {
                const e = new Event(type, {
                    bubbles: true, cancelable: true
                });
                for (const [name, value] of [
                    ['dataTransfer', data],
                    ['clientX', room.left + x],
                    ['clientY', room.top + 10]
                ]) Object.defineProperty(e, name, { value });
                node.dispatchEvent(e);
            };
            send(source, 'dragstart', 90);
            send(surface, 'dragover', 150);
            send(surface, 'drop', 150);
            send(source, 'dragend', 150);
            """)
        host.step()

        XCTAssertEqual(endings.count, 1)
        XCTAssertEqual(try XCTUnwrap(endings.last).x, 150,
                       accuracy: 1, "the drop lost the card's translation")
    }

    /// WORDS CHANGED AS A CARD IS DRAGGED leave its drag as it was.
    func testChangingTheOfferKeepsThePrivateDragsMoves() throws {
        let area = LocalDrag<Int>()
        let words = State(wrappedValue: "Before")
        var phases: [GesturePhase] = []

        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                Rectangle().width(40).height(40)
                    .dragText(words.projectedValue)
                    .dragValue(1, in: area)
                    .accessibilityIdentifier("source")
            }
            .width(200).height(100)
            .onLocalDropUpdated(in: area) {
                phases.append($0.phase)
            }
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
                setData(type) { this.types.push(type); },
                setDragImage() {}
            };
            window.movePart = (type) => {
                const e = new Event(type, {
                    bubbles: true, cancelable: true
                });
                for (const [name, value] of [
                    ['dataTransfer', data],
                    ['clientX', box.left + 5],
                    ['clientY', box.top + 5]
                ]) Object.defineProperty(e, name, { value });
                const node = type === 'dragstart' || type === 'dragend'
                    ? source : surface;
                node.dispatchEvent(e);
            };
            window.movePart('dragstart');
            """)
        host.step()
        XCTAssertEqual(phases, [.began])

        words.wrappedValue = "After"
        host.frame()
        host.step()

        try WebBrowser.run("""
            window.movePart('dragover');
            window.movePart('drop');
            window.movePart('dragend');
            delete window.movePart;
            """)
        host.step()

        XCTAssertEqual(phases, [.began, .changed, .ended],
                       "the replacement offer silenced the move")
    }

    /// A START THE VIEW'S OWN HAND TAKES IS NO DRAG: the browser owes it no end, so nothing began and nothing is kept.
    func testAStartTakenByTheHandKeepsNoDragOffer() throws {
        for local in [false, true] {
            let area = LocalDrag<Int>()
            let other = LocalDrag<Int>()
            let available = State(wrappedValue: true)
            var starts = 0
            var phases: [GesturePhase] = []

            let host = WebRuntime.running(reducesMotion: true) {
                ZStack {
                    Text("Card")
                        .width(100).height(40)
                        .interaction(.drag(.vertical, begins: .directional))
                        .dragText("Before")
                        .dragValue(7, in: area)
                        .isDraggable(available.wrappedValue)
                        .onDragStarting { starts += 1 }
                        .accessibilityIdentifier("card")
                }
                .width(200).height(80)
                .onLocalDropUpdated(in: local ? area : other) {
                    phases.append($0.phase)
                }
            }
            defer { host.finish() }
            for _ in 0..<4 { host.step() }

            let card = "document.querySelector('[data-identifier=card]')"
            let cancelled = try WebBrowser.truth("""
                (() => {
                    const node = \(card);
                    const r = node.getBoundingClientRect();
                    const p = {
                        pointerId: 7, pointerType: 'mouse',
                        isPrimary: true, button: 0,
                        clientX: r.left + 20, clientY: r.top + 10,
                        bubbles: true, cancelable: true
                    };
                    node.dispatchEvent(new PointerEvent('pointerdown', p));
                    const start = new DragEvent('dragstart', {
                        ...p, dataTransfer: new DataTransfer()
                    });
                    node.dispatchEvent(start);
                    node.dispatchEvent(new PointerEvent('pointerup', p));
                    return start.defaultPrevented;
                })()
                """, on: 0)

            XCTAssertTrue(cancelled, "the hand must take the browser's start")
            XCTAssertEqual(starts, 0, "a cancelled start opened a drag")
            XCTAssertEqual(phases, [])

            available.wrappedValue = false
            for _ in 0..<4 { host.step() }

            XCTAssertFalse(try WebBrowser.truth(
                "\(card).draggable", on: 0),
                "a drag that never began kept its offer, local \(local)")
        }
    }

    /// A CARD THAT GIVES UNDER THE POINTER IS DROPPED UNDER IT, however far it gave.
    func testACardThatGivesIsDroppedUnderThePointer() throws {
        let area = LocalDrag<Int>()
        var heard: [Point] = []
        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                Rectangle().interaction(.press(values: .translation) { _ in PresentationOffset(translation: Point(x: 16, y: 0)) })
                    .area(.absolute(Rect(x: 0, y: 0, width: 100, height: 40)))
                    .dragValue(7, in: area).accessibilityIdentifier("card")
            }
            .width(200).height(80).layoutDirection(.leftToRight)
            .onLocalDropUpdated(in: area) { heard.append($0.at) }
            .accessibilityIdentifier("board")
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }
        let (card, board) = ("document.querySelector('[data-identifier=card]')", "document.querySelector('[data-identifier=board]')")
        try WebBrowser.run("""
            const room = \(board).getBoundingClientRect();
            const press = { pointerId: 7, pointerType: 'mouse', isPrimary: true, button: 0, buttons: 1,
                clientX: room.left + 75, clientY: room.top + 20, bubbles: true, cancelable: true };
            \(card).dispatchEvent(new PointerEvent('pointerdown', press));
            """)
        let gave = "\(card).getBoundingClientRect().left - \(board).getBoundingClientRect().left === 16"
        host.settle { (try? WebBrowser.truth(gave, on: 0)) == true }
        XCTAssertTrue(try WebBrowser.truth(gave, on: 0), "the press moved nothing")
        try drag("card", across: "board", from: Point(x: 75, y: 20), to: Point(x: 95, y: 20))
        host.step()
        XCTAssertEqual(heard.map(\.x), [75, 95, 95], "what the press moved was counted")
    }

    /// A VALUE DRAGGED ON A SHEET IS DROPPED UNDER THE POINTER, whatever moves the view the sheet is shown from.
    func testAValueOnASheetIsDroppedUnderThePointer() throws {
        let area = LocalDrag<Int>()
        var heard: [Point] = []
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Text("Card").translationX(50).sheet(isPresented: State(wrappedValue: true).projectedValue) {
                    ZStack { Rectangle().width(60).height(60).dragValue(7, in: area).accessibilityIdentifier("card") }
                        .width(200).height(80).layoutDirection(.leftToRight)
                        .onLocalDropUpdated(in: area) { heard.append($0.at) }
                        .accessibilityIdentifier("board")
                }
            }
        }
        defer { host.finish() }
        host.settle { (try? WebBrowser.truth("!!document.querySelector('[data-identifier=card]')?.draggable", on: 0)) == true }
        for _ in 0..<4 { host.step() }
        try drag("card", across: "board", from: Point(x: 80, y: 20), to: Point(x: 150, y: 30))
        host.step()
        XCTAssertEqual(heard, [Point(x: 80, y: 20), Point(x: 150, y: 30), Point(x: 150, y: 30)])
    }

    /// Drags `card` as the browser tells it: lifted at `start` and let go at `end` of `board` as it is drawn.
    private func drag(_ card: String, across board: String, from start: Point, to end: Point) throws {
        try WebBrowser.run("""
            const card = document.querySelector('[data-identifier=\(card)]');
            const board = document.querySelector('[data-identifier=\(board)]'), room = board.getBoundingClientRect();
            const data = { types: [], dropEffect: 'none', setData(type) { this.types.push(type); }, setDragImage() {} };
            const send = (node, type, x, y) => {
                const event = new Event(type, { bubbles: true, cancelable: true });
                for (const [name, value] of [['dataTransfer', data], ['clientX', room.left + x], ['clientY', room.top + y]]) {
                    Object.defineProperty(event, name, { value });
                }
                node.dispatchEvent(event);
            };
            send(card, 'dragstart', \(start.x), \(start.y));
            for (const type of ['dragover', 'drop']) send(board, type, \(end.x), \(end.y));
            send(card, 'dragend', \(end.x), \(end.y));
            """)
    }

    /// A PICTURE FILLING ITS ROOM IS DROPPED UNDER THE POINTER, though its element reaches past its frame.
    func testAFillingPictureIsDroppedUnderThePointer() throws {
        let area = LocalDrag<Int>()
        var heard: [LocalDropUpdate<Int>] = []
        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                Image("test_dot.png").contentMode(.fill).width(60).height(40)
                    .dragValue(7, in: area).accessibilityIdentifier("photo")
            }
            .width(100).height(80)
            .onLocalDropUpdated(in: area) { heard.append($0) }
            .accessibilityIdentifier("board")
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }
        try drag("photo", across: "board", from: Point(x: 40, y: 40), to: Point(x: 99, y: 30))
        host.step()
        let last = try XCTUnwrap(heard.last)
        XCTAssertEqual(last.phase, .ended)
        XCTAssertEqual(last.at.x, 99, accuracy: 0.1)
        XCTAssertEqual(last.at.y, 30, accuracy: 0.1)
    }

    /// A CARD TAKEN AWAY AS IT IS DRAGGED IS DRAGGED NO MORE by the page either: its surface takes nothing of it.
    func testARemovedSourceLeavesNoPrivateDragInTheRelay() throws {
        let area = LocalDrag<Int>()
        let showing = State(wrappedValue: true)
        var phases: [GesturePhase] = []

        let host = WebRuntime.running(reducesMotion: true) {
            ZStack {
                if showing.wrappedValue {
                    Text("Card").width(60).height(40)
                        .dragValue(7, in: area)
                        .accessibilityIdentifier("source")
                }
            }
            .width(200).height(100)
            .onLocalDropUpdated(in: area) { phases.append($0.phase) }
            .accessibilityIdentifier("surface")
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }

        try WebBrowser.run("""
            const node = document.querySelector('[data-identifier=source]');
            const r = node.getBoundingClientRect();
            window.releasedTransfer = new DataTransfer();
            node.dispatchEvent(new DragEvent('dragstart', {
                bubbles: true, cancelable: true,
                clientX: r.left + 5, clientY: r.top + 5,
                dataTransfer: window.releasedTransfer
            }));
            """)
        host.step()
        XCTAssertEqual(phases, [.began])

        showing.wrappedValue = false
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(phases, [.began, .cancelled])
        XCTAssertTrue(try WebBrowser.truth(
            "!document.querySelector('[data-identifier=source]')", on: 0))

        let accepted = try WebBrowser.truth("""
            (() => {
                const board = document.querySelector('[data-identifier=surface]');
                const over = new DragEvent('dragover', {
                    bubbles: true, cancelable: true,
                    dataTransfer: window.releasedTransfer
                });
                board.dispatchEvent(over);
                delete window.releasedTransfer;
                return over.defaultPrevented;
            })()
            """, on: 0)
        XCTAssertFalse(accepted, "the relay still carries the removed card")
    }

    /// NOR IS ONE THAT FADES OUT AS IT LEAVES, while the page draws it still.
    func testAnExitingSourceLeavesNoPrivateDragInTheRelay() throws {
        let area = LocalDrag<Int>()
        let showing = State(wrappedValue: true)
        var phases: [GesturePhase] = []

        let clock = DriverClock()
        let host = WebRuntime.running(clock: clock) {
            ZStack {
                if showing.wrappedValue {
                    Text("Card").width(60).height(40)
                        .dragValue(7, in: area)
                        .accessibilityIdentifier("source")
                        .motionLaw(.eased(.milliseconds(300), curve: .linear))
                        .transition(Transition(enter: .identity, exit: .opacity))
                }
            }
            .width(200).height(100)
            .onLocalDropUpdated(in: area) { phases.append($0.phase) }
            .accessibilityIdentifier("surface")
        }
        defer { host.finish() }
        for _ in 0..<4 { host.step() }

        try WebBrowser.run("""
            const node = document.querySelector('[data-identifier=source]');
            const r = node.getBoundingClientRect();
            window.releasedTransfer = new DataTransfer();
            node.dispatchEvent(new DragEvent('dragstart', {
                bubbles: true, cancelable: true,
                clientX: r.left + 5, clientY: r.top + 5,
                dataTransfer: window.releasedTransfer
            }));
            """)
        host.step()
        XCTAssertEqual(phases, [.began])

        showing.wrappedValue = false
        for _ in 0..<4 { host.step() }
        XCTAssertEqual(phases, [.began, .cancelled])
        XCTAssertTrue(try WebBrowser.truth(
            "document.querySelector('[data-identifier=source]')?.inert === true", on: 0))

        let accepted = try WebBrowser.truth("""
            (() => {
                const board = document.querySelector('[data-identifier=surface]');
                const over = new DragEvent('dragover', {
                    bubbles: true, cancelable: true,
                    dataTransfer: window.releasedTransfer
                });
                board.dispatchEvent(over);
                delete window.releasedTransfer;
                return over.defaultPrevented;
            })()
            """, on: 0)
        XCTAssertFalse(accepted, "the relay still carries the removed card")
    }
}
