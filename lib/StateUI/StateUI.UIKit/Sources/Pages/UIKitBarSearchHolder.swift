// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The search on a toolbar the system stands no search in - an iPad's at a page's foot, one standing in content: the
/// element's search bar in the free room the toolbar gives it, or the magnifier it folds into (`BarSearchFold`),
/// which opens it across the toolbar.
/// Design: docs/design/platforms/uikit/pages.md#the-bars-search
@MainActor
final class UIKitBarSearchHolder: UIView {
    /// The narrowest a toolbar's search stands as a field.
    static let least = 120.0

    private let bar: UIKitBarSearchView
    private let button = UIButton(configuration: .plain())
    private var fold = BarSearchFold()

    /// The current toolbar's item. Reusing the item as its neighbors change keeps the keyboard in place.
    /// Design: docs/design/platforms/uikit/pages.md#the-bars-search
    weak var item: UIBarButtonItem? {
        didSet { dressItem() }
    }

    /// Whether its toolbar's items stand on no ground of the system's: its magnifier is one of them.
    var standsPlain = false {
        didSet {
            guard standsPlain != oldValue else { return }
            dressItem()
            dressMeasuring()
        }
    }

    /// Stands its magnifier on the ground the buttons beside it stand on; a field draws its own.
    private func dressItem() {
        let hides = standsPlain || standing != .folded
        if item?.hidesSharedBackground != hides { item?.hidesSharedBackground = hides }
    }

    /// Whether it always stands as its magnifier until it is opened.
    var collapses = false {
        didSet { if collapses != oldValue { stand() } }
    }

    /// How it stands.
    private(set) var standing = BarSearchFold.Standing.field

    /// Whether it stands across its toolbar, the other items off it.
    var isOpened: Bool { standing == .opened }

    /// Has the toolbar show its items again, as the search opens across it or folds.
    var onOpened: (() -> Void)?

    init(_ bar: UIKitBarSearchView) {
        self.bar = bar
        super.init(frame: .zero)
        button.configuration?.contentInsets = .zero
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if isOpened { bar.closeBarSearch() } else { open() }
        }, for: .primaryActionTriggered)
        addSubview(button)
        translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitBarSearchHolder is made in code")
    }

    /// Takes the search bar in, and the words and the state its magnifier shows.
    func take() {
        if bar.superview !== self {
            bar.searchBarStyle = .minimal
            bar.isHidden = standing == .folded
            addSubview(bar)
        }
        labelButton()
        button.isEnabled = bar.takesInput
    }

    /// The toolbar's items as they are measured, the search's narrowest room among them; and how wide they stand.
    var measuring: [UIBarButtonItem] = [] {
        didSet { dressMeasuring() }
    }
    private var natural: CGFloat?

    /// Stands the items measured on the ground those shown stand on, which UIKit counts: the search's own stand-in is a
    /// field, which draws its own, unless it always folds.
    private func dressMeasuring() {
        natural = nil
        for item in measuring {
            let hides = standsPlain || item.customView is UIKitBarLabel || (item.customView != nil && !collapses)
            if item.hidesSharedBackground != hides { item.hidesSharedBackground = hides }
        }
    }

    /// The room the toolbar's other items leave the search.
    private var room = 0.0

    /// Takes the room `toolbar`'s other items leave, and stands in it. A page's foot is in its stack's `window`: UIKit
    /// shows it by a view of its own, the toolbar in none.
    func fit(in toolbar: UIToolbar, window: UIWindow?) {
        self.toolbar = toolbar
        guard let window, toolbar.bounds.width > 0 else { return }
        if natural == nil { natural = UIKitToolbarView.width(of: measuring, height: toolbar.bounds.height, in: window) }
        guard let natural else { return }
        let margins = toolbar.layoutMargins.left + toolbar.layoutMargins.right
        across = Double(toolbar.bounds.width - margins)
        room = Double(toolbar.bounds.width - natural) + (collapses ? Self.folded : Self.least)
        stand()
    }

    /// The room across the whole toolbar, which an opened search takes.
    private var across = 0.0

    /// The toolbar it was last given room in.
    private weak var toolbar: UIToolbar?

    /// A view as wide as the search asks at least, measured for it: UIKit keeps room around a view it keeps none around
    /// a space.
    static func measured(collapses: Bool) -> UIBarButtonItem {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.widthAnchor.constraint(equalToConstant: collapses ? folded : least).isActive = true
        view.heightAnchor.constraint(equalToConstant: folded).isActive = true
        return UIBarButtonItem(customView: view)
    }

    /// How wide the magnifier stands, a bar button's own.
    static let folded = 44.0

    /// The search's own size: UIKit stands a toolbar's view as large as it says, and none that does not fit.
    override var intrinsicContentSize: CGSize {
        let width = switch standing {
        case .field: room
        case .folded: Self.folded
        case .opened: across
        }
        return CGSize(width: max(0, width), height: Self.folded)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if isOpened {
            let edge: CGRectEdge = effectiveUserInterfaceLayoutDirection == .rightToLeft ? .minXEdge : .maxXEdge
            let parts = bounds.divided(atDistance: Self.folded, from: edge)
            button.frame = parts.slice
            bar.frame = parts.remainder
        } else {
            button.frame = bounds
            bar.frame = bounds
        }
    }

    private func labelButton() {
        let words = CoreLink().chromeWords
        button.accessibilityLabel = isOpened ? words.close : words.search
        button.configuration?.image = UIImage(systemName: isOpened ? "xmark.circle.fill" : "magnifyingglass")
        if bar.superview === self { bar.searchTextField.clearButtonMode = isOpened ? .never : .whileEditing }
    }

    /// Stands the search in its room.
    private func stand() {
        let before = standing
        standing = fold.standing(
            room: room, least: Self.least, holdingWords: !(bar.text ?? "").isEmpty,
            isEdited: !letsKeyboardGo && bar.searchTextField.isEditing, collapses: collapses)
        bar.isHidden = standing == .folded
        button.isHidden = standing == .field
        if standing != before {
            labelButton()
            setNeedsLayout()
            dressItem()
        }
        if intrinsicContentSize != bounds.size { invalidateIntrinsicContentSize() }
        if (standing == .opened) != (before == .opened) { onOpened?() }
    }

    private func open() {
        fold.open()
        stand()
        // The toolbar stands it anew, alone: the keyboard goes to it where it then stands.
        toolbar?.layoutIfNeeded()
        bar.searchTextField.becomeFirstResponder()
    }

    /// Whether the field lets the keyboard go now, which UIKit may still call editing.
    private var letsKeyboardGo = false

    /// The field let the keyboard go: it folds again where it holds no words.
    func letKeyboardGo() {
        guard window != nil else { return }
        letsKeyboardGo = true
        defer { letsKeyboardGo = false }
        fold.letKeyboardGo(holding: bar.text ?? "")
        stand()
    }

    /// The program wrote the search's words: one holding words stands in sight.
    func wordsWritten() {
        if !bar.searchTextField.isEditing { fold.letKeyboardGo(holding: bar.text ?? "") }
        stand()
    }
}
#endif
