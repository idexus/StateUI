// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit

/// A view holding one native control and nothing else, which stands for that control in all the host reads and
/// does with it: its value, its presses, its words for a reader.
@MainActor
protocol AppKitHoldingControl: AppKitAccessibilityPresenting {}

extension NSView {
    /// The control this view stands for: the one it holds, else the view itself.
    var standingControl: NSView { (self as? AppKitHoldingControl)?.presentedControl ?? self }
}

/// A control AppKit presents through its cell - a slider, a stepper, a date's or a time's picker, a segmented
/// picker, a search field - standing in a view of the host's, so that a reader can lose it whole and meet it again.
/// The view answers its children itself, which an override on the control cannot, and measures as the control.
/// One that floats over what scrolls under it stands on the system's glass.
/// Design: docs/design/platforms/appkit/views.md#contents-left-out-of-a-readers-way
@MainActor
final class AppKitControlHolder<Control: NSControl>: NSView, AppKitHoldingControl, AppKitHidingContents {
    let control: Control

    /// The glass it stands on, `rim` out from it on each side; nil for one standing on nothing of its own.
    /// Design: docs/design/platforms/appkit/views.md#a-bar-of-tabs
    private let glass: NSGlassEffectView?
    private var rim: CGFloat { glass == nil ? 0 : 4 }

    init(_ control: Control, onGlass: Bool = false) {
        self.control = control
        glass = onGlass ? NSGlassEffectView() : nil
        super.init(frame: control.frame)
        guard let glass else {
            addSubview(control)
            return
        }
        let ground = NSView()
        ground.addSubview(control)
        glass.contentView = ground
        addSubview(glass)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitControlHolder is created in code")
    }

    var presentedControl: NSView { control }

    override var isFlipped: Bool { true }

    // What the host gives the element's view the control itself draws, opens and lays out by.
    override var userInterfaceLayoutDirection: NSUserInterfaceLayoutDirection {
        didSet { control.userInterfaceLayoutDirection = userInterfaceLayoutDirection }
    }

    override var toolTip: String? {
        get { control.toolTip }
        set { control.toolTip = newValue }
    }

    override var menu: NSMenu? {
        get { control.menu }
        set { control.menu = newValue }
    }

    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }

    // The control stands on the whole view, whatever frame it takes itself - a segmented control resizes as its
    // segments change.
    override func resizeSubviews(withOldSize oldSize: NSSize) { stand() }

    override func layout() {
        super.layout()
        stand()
    }

    private func stand() {
        glass?.frame = bounds
        glass?.cornerRadius = bounds.height / 2
        control.frame = bounds.insetBy(dx: rim, dy: rim)
    }

    override var fittingSize: NSSize { rimmed(control.fittingSize) }
    override var intrinsicContentSize: NSSize { rimmed(control.intrinsicContentSize) }
    override var firstBaselineOffsetFromTop: CGFloat { control.firstBaselineOffsetFromTop + rim }
    override var lastBaselineOffsetFromBottom: CGFloat { control.lastBaselineOffsetFromBottom + rim }

    private func rimmed(_ size: NSSize) -> NSSize {
        NSSize(width: size.width + 2 * rim, height: size.height + 2 * rim)
    }
}
#endif
