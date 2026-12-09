// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// The page's search on its bar (`ToolbarSearchField`): the search bar of the search controller the page's navigation
/// item holds, standing where the system stands a page's search. What the user types is told as it changes, and the
/// search key told as pressed; the program's words are put in unheard.
/// Design: docs/design/platforms/uikit/pages.md#the-bars-search
@MainActor
final class UIKitBarSearchView: UISearchBar, UISearchBarDelegate, UISearchControllerDelegate {
    var onTextChanged: ((String) -> Void)?
    var onSubmitted: (() -> Void)?

    /// The search controller standing it on the page's bar, which tells it as the search ends.
    private(set) lazy var controller: UIKitBarSearchController = {
        let controller = UIKitBarSearchController(bar: self)
        controller.delegate = self
        return controller
    }()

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
        if text != words { text = words }
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        told = searchText
        onTextChanged?(searchText)
    }

    func didDismissSearchController(_ searchController: UISearchController) {
        let words = text ?? ""
        guard words != told else { return }
        told = words
        onTextChanged?(words)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        onSubmitted?()
    }
}

#endif
