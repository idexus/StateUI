// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Buttons and button-shaped toggles share the layout of a native title and image or custom content.
/// Design: docs/design/platforms/uikit/controls.md#a-buttons-content
@MainActor
class UIKitLabelButton: UIButton, UIKitWordsFraming {
    let contentLayout: UIKitSingleChildView?
    var ownPadding: NSDirectionalEdgeInsets
    private(set) var padding: NSDirectionalEdgeInsets
    var arrowRoom: CGFloat { 0 }

    init(_ initial: UIButton.Configuration, holdsContent: Bool) {
        contentLayout = holdsContent ? UIKitSingleChildView() : nil
        ownPadding = initial.contentInsets
        padding = initial.contentInsets
        super.init(frame: .zero)
        if let contentLayout {
            contentLayout.isUserInteractionEnabled = false
            addSubview(contentLayout)
        }
        configuration = initial
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitLabelButton is made in code")
    }

    /// The frame its words stand in while its box travels, in its own coordinates: its content's room reaches it -
    /// insets past its edges where it is wider - so the words are laid out for the box it is bound for, cut to the
    /// box unless the button casts a shadow. Design: docs/design/host/motion.md#words-on-the-way
    var wordsFrame: CGRect? {
        didSet {
            // Given again with each frame of the box's: its reach follows the box's bounds too.
            showPadding()
            clipsToBounds = wordsFrame != nil && layer.shadowOpacity == 0
        }
    }

    /// What the words' frame adds to the content's room on each side: negative where it reaches past the box. On
    /// whole pixels, as UIKit sizes the button - its size less this reach is then its size with none - each taken
    /// toward more room, so the words never stand in less than the frame laid them out for.
    private var framedReach: NSDirectionalEdgeInsets {
        guard let wordsFrame else { return .zero }
        let scale = max(traitCollection.displayScale, 1)
        func pixels(_ value: CGFloat) -> CGFloat { (value * scale).rounded(.down) / scale }
        let (left, right) = (pixels(wordsFrame.minX), pixels(bounds.width - wordsFrame.maxX))
        let rightToLeft = effectiveUserInterfaceLayoutDirection == .rightToLeft
        return NSDirectionalEdgeInsets(
            top: pixels(wordsFrame.minY), leading: rightToLeft ? right : left,
            bottom: pixels(bounds.height - wordsFrame.maxY), trailing: rightToLeft ? left : right)
    }

    /// The reach its insets hold now: a box placed anew is measured before its frame follows it.
    private var appliedReach = NSDirectionalEdgeInsets.zero

    /// UIKit's size for its words offered `size`, as it would stand with no words' frame: the room the frame added
    /// taken back.
    private func wordsSizeThatFits(_ size: CGSize) -> CGSize {
        let reach = appliedReach
        let (across, down) = (reach.leading + reach.trailing, reach.top + reach.bottom)
        guard across != 0 || down != 0 else { return super.sizeThatFits(size) }
        let fitted = super.sizeThatFits(CGSize(width: size.width + across, height: size.height + down))
        return CGSize(width: fitted.width - across, height: fitted.height - down)
    }

    /// UIKit's own size for its words, as it would stand with no words' frame.
    private var wordsIntrinsicSize: CGSize {
        let reach = appliedReach
        let natural = super.intrinsicContentSize
        return CGSize(width: natural.width - reach.leading - reach.trailing, height: natural.height - reach.top - reach.bottom)
    }

    /// The room between the button's edge and what it shows.
    func setPadding(_ insets: Insets?) {
        padding = insets.map {
            NSDirectionalEdgeInsets(top: $0.top, leading: $0.start, bottom: $0.bottom, trailing: $0.end)
        } ?? ownPadding
        showPadding()
    }

    /// The room inside the button, a split button's arrow kept clear of its words.
    func showPadding() {
        var room = padding
        room.trailing += arrowRoom
        let reach = framedReach
        appliedReach = reach
        (room.top, room.leading, room.bottom, room.trailing) = (
            room.top + reach.top, room.leading + reach.leading, room.bottom + reach.bottom, room.trailing + reach.trailing)
        configuration?.contentInsets = room
        if contentLayout != nil {
            invalidateIntrinsicContentSize()
            setNeedsLayout()
        }
    }

    /// The room between the button's edges and its content: its padding and its arrow's.
    private var contentRoom: NSDirectionalEdgeInsets {
        configuration?.contentInsets ?? padding
    }

    /// Stands `item` as the button's content, laid out in `direction`; nil stands none.
    func setContent(_ item: UIKitLayoutChild?, direction: LayoutDirection) {
        guard let contentLayout else { return }
        contentLayout.direction = direction
        contentLayout.setItems(item.map { [$0] } ?? [])
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    /// Forgets what its content measured: something in it changed.
    func forgetContentMeasurements() {
        guard let contentLayout else { return }
        contentLayout.forgetMeasurements()
        invalidateIntrinsicContentSize()
    }

    /// The size the button's content and the room round it ask, `width` wide where one is offered; nil for a button
    /// of words.
    func contentSize(width: CGFloat?) -> CGSize? {
        guard let contentLayout else { return nil }
        let room = contentRoom
        let (across, down) = (room.leading + room.trailing, room.top + room.bottom)
        let content = contentLayout.measuredSize(width: width.map { max(0, Double($0 - across)) }, height: nil)
        return CGSize(width: content.width + across, height: content.height + down)
    }

    /// Stands the content inside the button's padding, clear of its arrow.
    func placeContent() {
        guard let contentLayout else { return }
        let room = contentRoom
        let leftToRight = effectiveUserInterfaceLayoutDirection != .rightToLeft
        let insets = UIEdgeInsets(
            top: room.top, left: leftToRight ? room.leading : room.trailing, bottom: room.bottom,
            right: leftToRight ? room.trailing : room.leading)
        contentLayout.frame = bounds.inset(by: insets)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let width = size.width.isFinite && size.width < .greatestFiniteMagnitude ? size.width : nil
        return contentSize(width: width) ?? wordsSizeThatFits(size)
    }

    override var intrinsicContentSize: CGSize {
        contentSize(width: nil) ?? wordsIntrinsicSize
    }
}
#endif
