// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A picker offering its values as a bar of tabs: UIKit's own tab bar, standing by itself where the picker does - on iOS 26 the
/// floating bar a tabbed view shows. It tells only the user's selection.
/// Design: docs/design/platforms/uikit/controls.md#a-bar-of-tabs-that-picks
@MainActor
final class UIKitTabBarPickerView: UITabBar, UITabBarDelegate, UIKitChoosing {
    var onSelectionChanged: ((Int) -> Void)?
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    private(set) var title: String?

    var options: [ShownChoice] { written.options }
    var selectedIndex: Int? { selectedItem.flatMap { items?.firstIndex(of: $0) } }

    var isEnabled = true {
        didSet { for item in items ?? [] { item.isEnabled = isEnabled } }
    }

    init() {
        super.init(frame: .zero)
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitTabBarPickerView is made in code")
    }

    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String?) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if let shown = write.options {
            let standing = items ?? []
            let next = shown.enumerated().map { place, option in
                let item = standing.indices.contains(place) ? standing[place] : UITabBarItem()
                item.show(option)
                item.isEnabled = isEnabled
                return item
            }
            if next != standing { setItems(next, animated: false) }
            dress()
        }
        if write.writesSelection { selectedItem = write.selectedIndex.flatMap { items?[$0] } }
        self.title = title
    }

    func userSelected(_ place: Int) {
        guard let items, items.indices.contains(place) else { return }
        selectedItem = items[place]
        onSelectionChanged?(place)
    }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        guard let place = items?.firstIndex(of: item) else { return }
        onSelectionChanged?(place)
    }

    /// The words' look as last given, which a tab that comes later wears too.
    private var look = TextLook()

    /// The words' look on every tab, the bar's own where nothing is said.
    func setLook(_ look: TextLook, alignment: TextAlignment) {
        self.look = look
        dress()
        unselectedItemTintColor = look.color.flatMap(UIColor.init(stateUI:))
    }

    private func dress() {
        let attributes = look == TextLook() ? nil : look.attributes(color: .label, in: traitCollection)
        for item in items ?? [] { item.setTitleTextAttributes(attributes, for: .normal) }
    }

    /// The selected tab's color.
    func setTint(_ tint: UIColor?) {
        tintColor = tint
    }
}
#endif
