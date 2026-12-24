// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// An arrangement of pages with its own insets around it: a container over the arrangement's own controller, each
/// inset's view in its band - so a page pushed or a tab chosen moves none of them.
/// Design: docs/design/platforms/uikit/pages.md#an-arrangements-insets
@MainActor
final class UIKitArrangementController: UIViewController, UIKitSheetStanding {
    /// What runs once the controller has left the screen, as a sheet (`UIKitSheetStanding`).
    var leftScreen: (() -> Void)?

    private weak var element: MountedElement?
    private let arrangement: UIViewController
    private var held: [UIView] = []

    init(around arrangement: UIViewController, of element: MountedElement) {
        (self.arrangement, self.element) = (arrangement, element)
        super.init(nibName: nil, bundle: nil)
        // Its child from the start: a sidebar view's column looks for a navigation controller as it takes this one, and lays
        // a second bar over one it does not find.
        // Design: docs/design/platforms/uikit/pages.md#an-arrangements-insets
        addChild(arrangement)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitArrangementController is made in code")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(arrangement.view)
        arrangement.didMove(toParent: self)
        stand()
        // The insets stand on the keyboard as it moves, within its animation.
        // Design: docs/design/platforms/uikit/pages.md#the-keyboard
        UIKitKeyboardPlace.follow(view)
    }

    /// In its window, its safe area known: its insets stand there at once, and UIKit's slide moves it whole.
    /// Design: docs/design/platforms/uikit/layout.md#an-inset-arriving
    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        UIView.performWithoutAnimation {
            view.setNeedsLayout()
            view.layoutIfNeeded()
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        leftScreen?()
    }

    override var childForStatusBarStyle: UIViewController? { arrangement }
    override var childForStatusBarHidden: UIViewController? { arrangement }
    override var childForHomeIndicatorAutoHidden: UIViewController? { arrangement }

    /// Holds the insets' views as the arrangement holds them now, each over the one inside it: one standing already is
    /// turned in place, never taken out, so a field in it keeps the keyboard.
    func stand() {
        guard isViewLoaded else { return }
        let views = (element?.arrangementInsetsDrawn ?? []).compactMap(\.uiKit.view)
        guard !views.elementsEqual(held, by: ===) || views.contains(where: { $0.superview !== view }) else { return }
        for gone in held where gone.superview === view && !views.contains(where: { $0 === gone }) { gone.removeFromSuperview() }
        for shown in views {
            if shown.superview === view { view.bringSubviewToFront(shown) } else { view.addSubview(shown) }
        }
        held = views
        showGround()
        view.setNeedsLayout()
    }

    /// Stands the insets on what the arrangement's pages stand on (`insetsGround`), in a sheet as in a window; on what is
    /// behind it while it holds none.
    /// Design: docs/design/host/pages.md#a-pages-ground
    func showGround() {
        let ground = held.isEmpty ? nil : element.flatMap { HostBrush($0.insetsGround.painted).firstColor }
        let color = ground.flatMap(UIColor.init(stateUI:))
        if view.backgroundColor != color { view.backgroundColor = color }
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        view.setNeedsLayout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let (whole, inside) = (view.bounds, view.bounds.inset(by: view.insetsOfARoom))
        let space = LayoutSpace(
            whole: Rect(x: 0, y: 0, width: whole.width, height: whole.height),
            safe: Rect(x: inside.minX, y: inside.minY, width: inside.width, height: inside.height),
            ground: Rect(x: 0, y: 0, width: whole.width, height: whole.height))
        let places = element?.arrangementPlaces(in: space, measure: UIKitZStackView.measure)
        for (inset, frame) in places?.insets ?? [] {
            inset.uiKit.view?.frame = CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height)
        }
        let room = (places?.space ?? space).whole
        arrangement.view.frame = CGRect(x: room.x, y: room.y, width: room.width, height: room.height)
    }
}
#endif
