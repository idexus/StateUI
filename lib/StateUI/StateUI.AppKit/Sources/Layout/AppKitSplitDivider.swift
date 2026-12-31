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
            noteFocusRingMaskChanged()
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

    /// The keyboard reaches an adjustable divider; a press does not, as AppKit's own split view takes none - the
    /// window asks this as a press comes, before the divider hears it.
    /// Design: docs/design/platforms/appkit/views.md#a-dividers-focus
    override var acceptsFirstResponder: Bool {
        geometry?.isAdjustable == true && NSApp.currentEvent.map(Self.isPress) != true
    }

    private static func isPress(_ event: NSEvent) -> Bool {
        [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type)
    }
    override var wantsUpdateLayer: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if element?.arrangedChildren.isEmpty == true, let geometry {
            NSColor.separatorColor.setFill()
            NSRect(placed: geometry.line(thickness: 1)).fill()
        }
    }

    /// The keyboard reaching the divider wears the system's focus ring round its line, not round the hand's wider reach.
    /// Design: docs/design/platforms/appkit/views.md#a-dividers-focus
    override var focusRingMaskBounds: NSRect { geometry.map { NSRect(placed: $0.line(thickness: 2)) } ?? .zero }

    override func drawFocusRingMask() {
        focusRingMaskBounds.fill()
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        guard let geometry, geometry.isAdjustable else { return }
        addCursorRect(bounds, cursor: geometry.orientation == .vertical ? .resizeLeftRight : .resizeUpDown)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard geometry?.isAdjustable == true, super.hitTest(point) != nil else { return nil }
        return self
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
