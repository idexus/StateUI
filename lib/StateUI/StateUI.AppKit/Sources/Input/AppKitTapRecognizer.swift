// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// AppKit's click recognizer for a view counting a run of taps, each click told with its place in a quick run of
/// clicks: how many clicks in a run make a tap is the host layer's to count. A single tap is the press's
/// (`AppKitPressRecognizer`).
/// Design: docs/design/platforms/appkit/input.md#what-the-user-does
@MainActor
final class AppKitTapRecognizer: NSClickGestureRecognizer, NSGestureRecognizerDelegate {
    private let onHeard: (HeardInput) -> Void

    init(onHeard: @escaping (HeardInput) -> Void) {
        self.onHeard = onHeard
        super.init(target: nil, action: nil)
        target = self
        action = #selector(recognized(_:))
        delegate = self
    }

    /// A click begun on a control inside the view, or on a view inside it hearing its own taps, is that one's: the
    /// recognizer takes no part in it, and AppKit hands the control the click it held back.
    func gestureRecognizer(_ recognizer: NSGestureRecognizer, shouldAttemptToRecognizeWith event: NSEvent) -> Bool {
        event.type != .leftMouseDown || AppKitPressRecognizer.isOwn(event, on: view)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitTapRecognizer is created in code")
    }

    /// Whether the view counts a run of taps.
    var countsRuns = false

    /// A click let go where no point lands in the view, flattened by its drawing, is no tap.
    @objc private func recognized(_ sender: NSClickGestureRecognizer) {
        guard let view, view.drawnPoint(fromWindow: sender.location(in: nil)) != nil else { return }
        clicked(run: NSApp.currentEvent.map { max(1, $0.clickCount) } ?? 1)
    }

    /// A click, the `run`th of a quick run, where the view counts runs.
    func clicked(run: Int) {
        if countsRuns { onHeard(.tap(run: run)) }
    }
}

#endif
