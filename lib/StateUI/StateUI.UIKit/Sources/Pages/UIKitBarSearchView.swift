// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// The search on a bar (`ToolbarSearchField`): the search bar of the search controller the page's navigation item
/// holds, which the system stands on the page's top bar or on a phone's at its foot; on another toolbar a view of the
/// toolbar's own (`UIKitBarSearchHolder`). What the user types is told as it changes, and the search key told as
/// pressed; the program's words are put in unheard.
/// Design: docs/design/platforms/uikit/pages.md#the-bars-search
@MainActor
final class UIKitBarSearchView: UISearchBar, UISearchBarDelegate, UISearchControllerDelegate {
    var onTextChanged: ((String) -> Void)?
    var onSubmitted: (() -> Void)?

    /// The words it holds with nobody editing them came or went, which a search that always folds stands open for.
    var onRested: (() -> Void)?

    /// The search controller standing it on the page's bar, which tells it as the search ends; its element keeps it.
    weak var controller: UIKitBarSearchController?

    /// What stands it on a toolbar the system stands no search in, which its element keeps; nil until one does.
    weak var holder: UIKitBarSearchHolder?

    /// Whether such a toolbar holds it.
    private var isHeld: Bool { superview is UIKitBarSearchHolder }

    /// The words it last told or was given: UIKit empties the bar as the user cancels the search, telling its delegate
    /// nothing, so the search ending tells what it holds.
    private var told = ""

    /// Whether its element says it takes input: its field's, and the button the system stands for it in a phone's
    /// toolbar. The system enables the field once as it stands the search there, so the field takes it again as it
    /// is laid out to be shown.
    var takesInput = true {
        didSet { takeInputAsSaid() }
    }

    /// The navigation item holding its controller, which stands the button for it.
    weak var item: UINavigationItem? {
        didSet { takeInputAsSaid() }
    }

    private func takeInputAsSaid() {
        searchTextField.isEnabled = takesInput
        item?.searchBarPlacementBarButtonItem.isEnabled = takesInput
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitBarSearchView is made in code")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if searchTextField.isEnabled != takesInput { searchTextField.isEnabled = takesInput }
    }

    /// The program's words, put in unheard.
    func show(_ words: String) {
        told = words
        let turns = words.isEmpty != (text ?? "").isEmpty
        if text != words { text = words }
        if isHeld { holder?.wordsWritten() } else if turns, controller?.isActive != true { onRested?() }
    }

    // UIKit focuses the field after didPresent returns. A newer focus request cancels the pending resignation.
    // Design: docs/design/platforms/uikit/pages.md#the-bars-search
    var resignsAfterPresentation = false

    func didPresentSearchController(_ searchController: UISearchController) {
        guard resignsAfterPresentation else { return }
        Task { @MainActor [weak self] in
            guard let self, resignsAfterPresentation else { return }
            resignsAfterPresentation = false
            searchTextField.resignFirstResponder()
        }
    }

    private weak var outside: UITapGestureRecognizer?

    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        watchOutside()
    }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        if !isHeld, searchTextField.clearButtonMode == .never { searchTextField.clearButtonMode = .whileEditing }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        watchOutside()
    }

    private func watchOutside() {
        if let outside { outside.view?.removeGestureRecognizer(outside) }
        guard let window = searchTextField.window, searchTextField.isFirstResponder else { return }
        let tap = UITapGestureRecognizer(target: self, action: #selector(tappedOutside))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        window.addGestureRecognizer(tap)
        outside = tap
    }

    @objc private func tappedOutside() {
        guard searchTextField.isFirstResponder else { return }
        searchTextField.resignFirstResponder()
        if !isHeld, text?.isEmpty != false { controller?.isActive = false }
    }

    func closeBarSearch() {
        if text?.isEmpty == false {
            show("")
            onTextChanged?("")
        }
        searchTextField.resignFirstResponder()
        if isHeld { holder?.letKeyboardGo() } else { controller?.isActive = false }
    }

    func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
        if let outside { outside.view?.removeGestureRecognizer(outside) }
        resignsAfterPresentation = false
        if isHeld { holder?.letKeyboardGo() }
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        told = searchText
        onTextChanged?(searchText)
    }

    func didDismissSearchController(_ searchController: UISearchController) {
        resignsAfterPresentation = false
        defer { onRested?() }
        let words = text ?? ""
        guard words != told else { return }
        told = words
        onTextChanged?(words)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        onSubmitted?()
    }
}

extension UIKitBarSearchView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        let area: UIView = isHeld ? superview ?? self : searchTextField
        return !area.bounds.contains(touch.location(in: area))
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool { true }
}

#endif
