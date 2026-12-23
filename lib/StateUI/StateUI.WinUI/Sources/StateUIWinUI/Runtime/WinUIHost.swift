// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI
import StateUIFoundation

/// Runs a StateUI application as native WinUI 3 controls in the application's own process.
///
/// An application's WinUI head names the application to the host and hands it
/// the thread:
///
///     import HelloWorldUI
///     import StateUIWinUI
///
///     HelloWorldApp.register()
///     WinUIHost.run()
///
/// `stateui run --host winui` builds the head and lays the Windows App SDK
/// beside it. A control this host does not present yet shows its name in red
/// where it belongs.
public enum WinUIHost {
    /// Starts WinUI on this thread, runs the application until its last window closes, and ends the process with
    /// 0 - or with the failure WinUI started with.
    ///
    ///     WinUIHost.run(linkSchemes: ["notes"])
    ///
    /// - Parameter linkSchemes: the schemes of the links the application opens - `notes://` - which it registers
    ///   for the user as it starts, under its name, taking them from another copy of it; naming any makes it its one
    ///   instance, a second start handing its link to the first.
    public static func run(linkSchemes: [String] = []) -> Never {
        var callbacks = WinUICallbacks.table
        // The thread that starts the host is the one WinUI runs on.
        let application = MainActor.assumeIsolated { WinUIEnvironment.application() }
        let stale = WinUILinks.takingOver(
            for: application.map { $0.packageName.isEmpty ? $0.name : $0.packageName } ?? "", schemes: linkSchemes)
        let (schemes, name) = (linkSchemes.joined(separator: "\n"), application?.name ?? "")
        exit(schemes.withCString { schemes in
            name.withCString { name in
                stale.joined(separator: "\n").withCString { stale in stateui_winui_run(&callbacks, schemes, name, stale) }
            }
        })
    }
}

/// What the relay calls on the UI thread, each forwarded to the host by the view's number.
/// Design: docs/design/platforms/winui/relay.md#the-callbacks
enum WinUICallbacks {
    static var table: StateUIWinUICallbacks {
        StateUIWinUICallbacks(
            launched: { WinUIRuntime.launch() },
            turn: { MainActor.assumeIsolated { WinUIDoorbell.turn() } },
            frame: { MainActor.assumeIsolated { WinUIFrameClock.current?.frame() } },
            measure: { view, width, height, size in
                // The relay's own out-parameter, written on the thread that handed it over.
                nonisolated(unsafe) let size = size
                MainActor.assumeIsolated {
                    guard let layout = WinUIView.find(view) as? WinUILayoutView, let size else { return }
                    let measured = layout.measure(width: width, height: height)
                    size[0] = measured.width
                    size[1] = measured.height
                }
            },
            arrange: { view, width, height in
                MainActor.assumeIsolated {
                    (WinUIView.find(view) as? WinUILayoutView)?.arrange(width: width, height: height)
                    WinUIRuntime.shared?.runtime.frames.laidOut()
                }
            },
            clicked: { view in
                MainActor.assumeIsolated { WinUIView.find(view)?.clicked() }
            },
            toggled: { view, on in
                MainActor.assumeIsolated { (WinUIView.find(view) as? WinUIToggleView)?.turned(on) }
            },
            valueChanged: { view, value in
                MainActor.assumeIsolated {
                    let control = WinUIView.find(view)
                    if let divider = control as? WinUISplitDividerView { divider.adjust(to: value) }
                    else { (control as? WinUIValueView)?.onValueChanged?(value) }
                }
            },
            textChanged: { view, utf8, composing in
                let text = utf8.map { String(cString: $0) } ?? ""
                MainActor.assumeIsolated { (WinUIView.find(view) as? WinUITextInputView)?.typed(text, composing: composing) }
            },
            selectionChanged: { view, start, length, composing in
                MainActor.assumeIsolated {
                    (WinUIView.find(view) as? WinUITextInputView)?
                        .selectionMoved(start: Int(start), length: Int(length), composing: composing)
                }
            },
            promptTyped: { ticket, utf8, composing in
                let words = utf8.map { String(cString: $0) } ?? ""
                MainActor.assumeIsolated { WinUIRuntime.shared?.promptTyped(ticket: ticket, words, composing: composing) }
            },
            submitted: { view in
                MainActor.assumeIsolated { (WinUIView.find(view) as? WinUITextInputView)?.onSubmitted?() }
            },
            scrolled: { view, x, y in
                MainActor.assumeIsolated {
                    (WinUIView.find(view) as? WinUIScrollerView)?.onScrolled?(Point(x: x, y: y))
                    WinUIRuntime.shared?.runtime.frames.laidOut()
                }
            },
            held: { view, holding in
                MainActor.assumeIsolated { WinUIView.find(view)?.held(holding) }
            },
            refreshPulled: { view in
                MainActor.assumeIsolated { (WinUIView.find(view) as? WinUIRefreshView)?.onPulled?() ?? false }
            },
            chosen: { view, index in
                MainActor.assumeIsolated { WinUIView.find(view)?.chose(Int(index)) }
            },
            presented: { view, open in
                MainActor.assumeIsolated { WinUIView.find(view)?.presented(open) }
            },
            environmentChanged: {
                MainActor.assumeIsolated { WinUIRuntime.shared?.environmentChanged() }
            },
            heard: { view, what, phase, x, y, scale in
                if what == .longPress {
                    return MainActor.assumeIsolated { WinUIView.find(view)?.heardLongPress() }
                }
                if what == .tap {
                    return MainActor.assumeIsolated {
                        WinUIView.find(view)?.heardTap(
                            at: Point(x: x, y: y), time: .milliseconds(Int(phase)), byFinger: scale != 0)
                    }
                }
                if what == .buttonPress {
                    guard let phase = GesturePhase(rawValue: phase) else { return }
                    return MainActor.assumeIsolated {
                        WinUIView.find(view)?.heardButtonPress(phase, at: Point(x: x, y: y), byFinger: scale != 0)
                    }
                }
                if what == .invoked {
                    return MainActor.assumeIsolated { WinUIView.find(view)?.heard(.tap(run: 0)) }
                }
                guard let heard = HeardInput(what, phase: phase, x: x, y: y, scale: scale) else { return }
                MainActor.assumeIsolated { WinUIView.find(view)?.heard(heard) }
            },
            pressed: { view, phase, x, y, inX, inY in
                guard let phase = StateUIPressPhase(rawValue: phase) else { return }
                MainActor.assumeIsolated {
                    WinUIView.find(view)?.heardPress(phase, at: Point(x: x, y: y), inView: Point(x: inX, y: inY))
                }
            },
            answered: { ticket, accepted, utf8, chosen, failure in
                let words = utf8.map { String(cString: $0) }
                let given = chosen >= 0
                    ? HostQuestion.Given(chosen: Int(chosen)) : HostQuestion.Given(accepted: accepted, words: words)
                let answer: Result<HostQuestion.Given, ActFailure> = failure.map { .failure(ActFailure(String(cString: $0))) }
                    ?? .success(given)
                MainActor.assumeIsolated { WinUIRuntime.shared?.answered(ticket: ticket, answer) }
            },
            filesChosen: { ticket, count, paths, names, failure in
                let files = (0..<Int(count)).compactMap { index -> ChosenFile? in
                    guard let path = paths?[index], let name = names?[index] else { return nil }
                    return ChosenFile(address: String(cString: path), name: String(cString: name))
                }
                let why = failure.map { String(cString: $0) }
                MainActor.assumeIsolated { WinUIRuntime.shared?.fileToolkit.chose(ticket: ticket, files: files, failure: why) }
            },
            fileRead: { ticket, bytes, length, failure in
                let read = bytes.map { Array(UnsafeBufferPointer(start: $0, count: Int(length))) } ?? []
                let why = failure.map { String(cString: $0) }
                MainActor.assumeIsolated { WinUIRuntime.shared?.fileToolkit.read(ticket: ticket, bytes: read, failure: why) }
            },
            requestAnswered: { ticket, status, headers, body, length, failure in
                let said = headers.map { String(cString: $0) } ?? ""
                let read = body.map { Array(UnsafeBufferPointer(start: $0, count: Int(length))) } ?? []
                let why = failure.map { String(cString: $0) }
                MainActor.assumeIsolated {
                    WinUIRuntime.shared?.network.answered(
                        ticket: ticket, status: Int(status), headers: said, body: read, failure: why)
                }
            },
            launchAnswered: { ticket, taken in
                MainActor.assumeIsolated { WinUIRuntime.shared?.fileToolkit.launched(ticket: ticket, taken: taken) }
            },
            dragHeard: { view, heard, words in
                let said = words.map { String(cString: $0) } ?? ""
                MainActor.assumeIsolated { WinUIView.find(view)?.heardDrag(heard, words: said) }
            },
            filesDragged: { view, count, paths, names in
                let files = (0..<Int(count)).compactMap { index -> ChosenFile? in
                    guard let path = paths?[index], let name = names?[index] else { return nil }
                    return ChosenFile(address: String(cString: path), name: String(cString: name))
                }
                MainActor.assumeIsolated { WinUIView.find(view)?.heardDrag(.filesDropped(files)) }
            },
            partDragged: { view, phase, x, y, inX, inY in
                let told: GesturePhase = switch phase {
                case StateUIGesturePhaseBegan: .began
                case StateUIGesturePhaseChanged: .changed
                case StateUIGesturePhaseEnded: .ended
                default: .cancelled
                }
                MainActor.assumeIsolated { WinUIView.find(view)?.heardPart(told, at: Point(x: x, y: y), from: Point(x: inX, y: inY)) }
            },
            picked: { view, first, second, third in
                MainActor.assumeIsolated { WinUIView.find(view)?.picked(first, second, third) }
            },
            colorChosen: { view, argb in
                MainActor.assumeIsolated { WinUIView.find(view)?.colorChosen(argb) }
            },
            menuRetain: { pointer in
                _ = Unmanaged<WinUIMenuActions>.fromOpaque(pointer!).retain()
            },
            menuRelease: { pointer in
                Unmanaged<WinUIMenuActions>.fromOpaque(pointer!).release()
            },
            menuChosen: { view, pointer, index in
                let actions = Unmanaged<WinUIMenuActions>.fromOpaque(pointer!).takeUnretainedValue()
                MainActor.assumeIsolated {
                    if WinUIView.find(view)?.acceptsMenuActions == true { actions.choose(Int(index)) }
                }
            },
            focused: { view, focused in
                MainActor.assumeIsolated { WinUIView.find(view)?.focusChanged(focused) }
            },
            focusMoved: {
                MainActor.assumeIsolated { WinUIRuntime.shared?.focusMoved() }
            },
            windowStateChanged: { window, inBackground, activated in
                MainActor.assumeIsolated {
                    WinUIRuntime.shared?.windowStateChanged(number: window, inBackground: inBackground, activated: activated)
                }
            },
            windowClosed: { window in
                MainActor.assumeIsolated { WinUIRuntime.shared?.windowClosed(number: window) }
            },
            windowCloseRequested: { window in
                MainActor.assumeIsolated { WinUIRuntime.shared?.windowCloseRequested(number: window) ?? true }
            },
            windowLaidOut: { window in
                MainActor.assumeIsolated { WinUIRuntime.shared?.windowLaidOut(number: window) == true }
            },
            itemCell: { view, kind, cell in
                // The relay's own out-parameter, and the panel it takes a reference of.
                nonisolated(unsafe) let cell = cell
                nonisolated(unsafe) var panel: StateUIObjectRef?
                MainActor.assumeIsolated {
                    guard let made = WinUIItemsListView.owner(of: view)?.makeCell(item: kind == .item) else { return }
                    cell?.pointee = made.number
                    panel = made.handle
                }
                return panel
            },
            itemHeld: { view, cell, utf8 in
                let identity = utf8.map { String(cString: $0) } ?? ""
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.held(identity, in: cell) }
            },
            itemLetGo: { view, cell in
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.letGo(cell) }
            },
            itemsSelected: { view, count, identities in
                let selected = (0..<Int(count)).compactMap { index -> String? in
                    guard let identity = identities?[index] else { return nil }
                    return String(cString: identity)
                }
                MainActor.assumeIsolated {
                    WinUIItemsListView.owner(of: view)?.selected(selected)
                }
            },
            itemInvoked: { view, utf8 in
                let identity = utf8.map { String(cString: $0) } ?? ""
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.invoked(identity) }
            },
            itemsReturn: { view in
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.returnPressed() }
            },
            itemTapped: { view, cell, run in
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.tapped(cell: cell, run: Int(run)) }
            },
            itemsUserScrolled: { view in
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.holders.userScrolled() }
            },
            itemsBrought: { view in
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.brought() }
            },
            itemsShowing: { view, first, last in
                MainActor.assumeIsolated { WinUIItemsListView.owner(of: view)?.showing(Int(first)...Int(last)) }
            },
            itemsColumns: { width, minimum, spacing, columns, column in
                let count = ItemsGridArithmetic.columns(width: width, minimumItemWidth: minimum, spacing: spacing)
                columns?.pointee = Int32(count)
                column?.pointee = ItemsGridArithmetic.columnWidth(width: width, columns: count, spacing: spacing)
            },
            keyTaken: { view, key, modifiers in
                MainActor.assumeIsolated {
                    (WinUIView.find(view) as? WinUITitleBarView)?.takesKey(key: key, modifiers: modifiers) == true
                }
            },
            hand: { view, phase, x, y, time, velocityX, velocityY in
                MainActor.assumeIsolated {
                    let velocity = velocityX.isNaN || velocityY.isNaN ? nil : Point(x: velocityX, y: velocityY)
                    return WinUIView.find(view)?.heardHand(phase: phase, moved: Point(x: x, y: y), at: time,
                        velocity: velocity)
                        == true
                }
            },
            finger: { view, phase, pointer, x, y, inX, inY, time in
                MainActor.assumeIsolated {
                    WinUIView.find(view)?.heardFinger(
                        phase: phase, pointer: Int(pointer), at: Point(x: x, y: y), inView: Point(x: inX, y: inY),
                        time: time) ?? .left
                }
            },
            wheel: { view, x, y in
                MainActor.assumeIsolated { WinUIView.find(view)?.heardWheel(moved: Point(x: x, y: y)) == true }
            },
            mirrored: { view, phase, x, y, middleX, middleY in
                MainActor.assumeIsolated {
                    guard let phase = GesturePhase(rawValue: phase) else { return }
                    WinUIView.find(view)?.heard(.mirrored(phase, at: Point(x: x, y: y), middle: Point(x: middleX, y: middleY)))
                }
            },
            linkOpened: { address in
                guard let address else { return }
                let opened = String(cString: address)
                MainActor.assumeIsolated { WinUIRuntime.shared?.openLinks([opened]) }
            },
            layoutDidNotSettle: { Complaints.say(LayoutComplaint.didNotSettle(on: "Windows")) },
            pictureDrawn: { view, width, height, made in
                MainActor.assumeIsolated {
                    (WinUIView.find(view) as? WinUIImageView)?.drawn(Size(width: width, height: height), made: made)
                }
            })
    }
}
