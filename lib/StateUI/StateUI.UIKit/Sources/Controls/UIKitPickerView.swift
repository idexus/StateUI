// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A Picker: UIKit's own pop-up button - its menu the options, each its words after its picture, the selected one ticked and
/// shown on the button, the picker's title there while none is selected. The user's selection is reported; the program's is
/// only shown.
@MainActor
final class UIKitPickerView: UIButton {
    /// What the picker does when the user selected an option, handed its place.
    var onSelectionChanged: ((Int) -> Void)?

    /// What the picker does when its menu opens, and when it closes.
    var onOpened: (() -> Void)?
    var onClosed: (() -> Void)?

    /// How tall the selected option's picture stands on the button.
    static let pictureHeight = 20.0

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    /// The selected option, as the tree wrote it or the user made it; nil for none.
    private(set) var selectedIndex: Int?

    /// What the button says while nothing is selected.
    private(set) var title: String?

    var options: [ShownChoice] { written.options }

    init() {
        super.init(frame: .zero)
        var configuration = UIButton.Configuration.plain()
        configuration.indicator = .popup
        self.configuration = configuration
        followTextSize()
        showsMenuAsPrimaryAction = true
        contentHorizontalAlignment = .leading
        addAction(UIAction { [weak self] _ in self.map { _ = $0.tapMenu.tapped($0) } }, for: .primaryActionTriggered)
    }

    /// Whether the picker is dragged: its tap then opens its options as it ends, leaving its long press to the drag.
    var isDragged = false {
        didSet { if isDragged != oldValue { showMenu() } }
    }

    /// The options its tap opens (`UIKitTapMenu`).
    private(set) var tapMenu = UIKitTapMenu()

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitPickerView is made in code")
    }

    /// The options, the tree's selection - written only where the tree changed it or the options - and the title.
    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String?) {
        let write = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        if write.writesSelection { self.selectedIndex = write.selectedIndex }
        self.title = title
        if write.options != nil || write.writesSelection { showMenu() }
        showCaption()
    }

    /// The user selected the option at `place` in the menu.
    func userSelected(_ place: Int) {
        guard isEnabled, written.options.indices.contains(place) else { return }
        selectedIndex = place
        showMenu()
        showCaption()
        onSelectionChanged?(place)
    }

    /// The words' look - the button's own where it says nothing - and where they stand across it.
    func setLook(_ look: TextLook, alignment: TextAlignment) {
        configuration?.titleTextAttributesTransformer = look.titleTransformer(color: tintColor)
        contentHorizontalAlignment = switch alignment {
        case .start: .leading
        case .center: .center
        case .end: .trailing
        }
    }

    /// The color of the arrow beside the words; nil for the button's own.
    func setTint(_ tint: UIColor?) {
        configuration?.indicatorColorTransformer = tint.map { tint in UIConfigurationColorTransformer { _ in tint } }
    }

    private func showMenu() {
        // A list is read: its rows say their words whatever the button shows.
        tapMenu.offer(UIMenu(children: options.enumerated().map { place, option in
            UIAction(
                title: option.words, image: option.picture.flatMap(UIKitRuntime.image), state: place == selectedIndex ? .on : .off
            ) { [weak self] _ in
                // UIKit keeps an open menu as it was opened: a row chooses the value it was made for, where that stands now.
                if let self, let place = options.firstIndex(where: { $0.number == option.number }) { userSelected(place) }
            }
        }), on: self, dragged: isDragged)
    }

    private func showCaption() {
        let selected = selectedIndex.map { written.options[$0] }
        let picture = selected?.image(height: Self.pictureHeight, onABar: false)
        configuration?.title = selected?.words(beside: picture != nil) ?? title ?? ""
        configuration?.image = picture
        configuration?.imagePlacement = UIKitButtonView.placement(of: selected?.side() ?? .start)
        configuration?.imagePadding = 6
    }

    override func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction, willDisplayMenuFor configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        super.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: animator)
        onOpened?()
    }

    override func contextMenuInteraction(
        _ interaction: UIContextMenuInteraction, willEndFor configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
        tapMenu.closed(self, animator: animator)
        onClosed?()
    }
}
#endif
