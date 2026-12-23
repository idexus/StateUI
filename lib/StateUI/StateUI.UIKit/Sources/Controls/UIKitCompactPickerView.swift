// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// UIKit's compact picker, of a day or of a time, as wide as the value it shows.
/// Design: docs/design/platforms/uikit/layout.md#a-compact-picker-sized-by-its-value
@MainActor
class UIKitCompactPickerView: UIDatePicker, UIKitSizedByItself {
    var onSized: (@MainActor () -> Void)?

    /// The size it asked for as it last wrote its value.
    private var asked = CGSize.zero

    init(_ mode: UIDatePicker.Mode) {
        super.init(frame: .zero)
        dressCivil(mode)
        addAction(UIAction { [weak self] _ in self?.writeValue() }, for: .valueChanged)
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: UIKitCompactPickerView, _) in
            view.writeOnceLaidOut()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitCompactPickerView is made in code")
    }

    override var date: Date {
        didSet { writeValue() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        writeOnceLaidOut()
    }

    /// Its own size, no wider than it is offered: UIKit's answer to a width is that width, endless in a row.
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let own = super.sizeThatFits(.zero)
        return CGSize(width: size.width > 0 ? min(own.width, size.width) : own.width, height: own.height)
    }

    /// Has UIKit write the value now, which it leaves to the next layout, and says a size that changed with it.
    private func writeValue() {
        guard window != nil else { return }
        subviews.forEach { $0.layoutIfNeeded() }
        let own = super.sizeThatFits(.zero)
        guard own != asked else { return }
        asked = own
        onSized?()
    }

    /// The same once the layout under way, or the first one, is over: UIKit writes nothing before.
    private func writeOnceLaidOut() {
        Task { [weak self] in self?.writeValue() }
    }
}
#endif
