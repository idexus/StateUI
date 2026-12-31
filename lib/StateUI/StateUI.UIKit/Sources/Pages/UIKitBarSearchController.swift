// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit

/// The search controller a page's bar search stands in: its search bar is the element's own view. UIKit's controller
/// keeps the bar it is given, so the element keeps the controller and the bar knows it weakly. The page shows its own results, so the
/// controller covers nothing.
/// Design: docs/design/platforms/uikit/pages.md#the-bars-search
@MainActor
final class UIKitBarSearchController: UISearchController {
    private weak var bar: UIKitBarSearchView?

    /// A bar standing in while the element's has gone, until the page's item lets the controller go.
    private lazy var standIn = UISearchBar()

    init(bar: UIKitBarSearchView) {
        self.bar = bar
        super.init(searchResultsController: nil)
        obscuresBackgroundDuringPresentation = false
    }

    override init(nibName: String?, bundle: Bundle?) {
        super.init(nibName: nibName, bundle: bundle)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitBarSearchController is made in code")
    }

    override var searchBar: UISearchBar { bar ?? standIn }
}

#endif
