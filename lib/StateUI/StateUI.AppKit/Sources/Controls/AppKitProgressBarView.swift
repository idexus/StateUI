// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUIHost

/// AppKit's determinate rendering of StateUI's unit progress value.
@MainActor
final class AppKitProgressBarView: NSProgressIndicator, AppKitHidingContents {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        style = .bar
        isIndeterminate = false
        minValue = 0
        maxValue = 1
        controlSize = .regular
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitProgressBarView is created in code")
    }

    func apply(progress: Double) {
        doubleValue = RangeArithmetic.share(progress)
    }
}

/// AppKit's indeterminate indicator, visible exactly while work is running.
@MainActor
final class AppKitSpinnerView: NSProgressIndicator, AppKitHidingContents {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    private(set) var isSpinning = false

    /// A stopped indicator keeps its place and draws nothing, natively, so
    /// whether it is hidden stays the view's visibility alone.
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        style = .spinning
        isIndeterminate = true
        isDisplayedWhenStopped = false
        controlSize = .regular
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitSpinnerView is created in code")
    }

    func apply(running: Bool) {
        guard running != isSpinning else { return }
        isSpinning = running
        if running {
            startAnimation(nil)
        } else {
            stopAnimation(nil)
        }
    }
}

#endif
