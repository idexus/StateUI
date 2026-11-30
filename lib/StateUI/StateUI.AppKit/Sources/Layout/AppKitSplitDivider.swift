// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class AppKitSplitDivider: AppKitZStackView {
    weak var element: MountedElement?
    weak var runtime: HostRuntime?
    private var geometry: SplitDividerInfo?

    func refresh() {
        let info = element?.splitDividerInfo
        if geometry != info {
            geometry = info
            window?.invalidateCursorRects(for: self)
        }
        isHidden = info == nil
        setAccessibilityElement(info?.isAdjustable == true)
        setAccessibilityRole(.splitter)
        if let info {
            setAccessibilityOrientation(info.orientation == .vertical ? .vertical : .horizontal)
            setAccessibilityMinValue(info.minimum)
            setAccessibilityMaxValue(info.maximum)
            super.setAccessibilityValue(info.value)
        }
        needsDisplay = true
    }

    override var acceptsFirstResponder: Bool { geometry?.isAdjustable == true }
    override var wantsUpdateLayer: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if element?.arrangedChildren.isEmpty == true, let geometry {
            NSColor.separatorColor.setFill()
            NSRect(placed: geometry.line(thickness: 1)).fill()
        }
        if window?.firstResponder === self {
            NSColor.keyboardFocusIndicatorColor.setStroke()
            NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5)).stroke()
        }
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        guard let geometry, geometry.isAdjustable else { return }
        addCursorRect(bounds, cursor: geometry.orientation == .vertical ? .resizeLeftRight : .resizeUpDown)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard acceptsFirstResponder, super.hitTest(point) != nil else { return nil }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        if acceptsFirstResponder { window?.makeFirstResponder(self) }
        super.mouseDown(with: event)
    }

    override func setAccessibilityValue(_ value: Any?) {
        guard let number = value as? NSNumber, let runtime else { return }
        element?.setSplitDividerValue(number.doubleValue, in: runtime)
    }

    override func accessibilityPerformIncrement() -> Bool { adjust(8) }
    override func accessibilityPerformDecrement() -> Bool { adjust(-8) }

    private func adjust(_ delta: Double) -> Bool {
        guard let geometry, geometry.isAdjustable, let runtime else { return false }
        element?.setSplitDividerValue(geometry.value + delta, in: runtime)
        return true
    }
}
#endif
