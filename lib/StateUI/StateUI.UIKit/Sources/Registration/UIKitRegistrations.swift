// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple

/// The elements UIKit realizes, each with its view and the members it takes, and what every view shares.
@MainActor
enum UIKitRegistrations {
    static let registry: Registry<UIView> = {
        let registry = Registry<UIView>()
        text(registry)
        buttons(registry)
        links(registry)
        fields(registry)
        pictures(registry)
        toggles(registry)
        values(registry)
        indicators(registry)
        toolbars(registry)
        items(registry)
        pickers(registry)
        shapes(registry)
        canvas(registry)
        layouts(registry)
        scrolling(registry)
        WebKitView.register(in: registry)
        MapKitView.register(in: registry) { UIKitMapView() }
        shared(registry)
        return registry
    }()

    /// What every view takes the same way: whether it shows and is enabled, how opaque it is, what VoiceOver meets of
    /// it, its place, how it is drawn over it, the user's gestures, drags and drops and dropped files, and its focus.
    static func shared(_ registry: Registry<UIView>) {
        registry.everyElementRealizes(VisualElementContract.opacity)
        registry.everyElementRealizes(VisualElementContract.isVisible)
        registry.everyElementRealizes(EnabledElementContract.isEnabled)
        registry.everyElementMeetsAssistiveTechnology()
        registry.everyElementTakesAccessibilityActions()
        registry.everyElementTakesItsPlace()
        registry.everyElementIsDrawnOverItsPlace()
        registry.everyElementEntersByItsTransition()
        registry.everyElementHearsTheUser()
        registry.everyElementTakesItsKeys()
        registry.everyElementDragsAndDrops()
        registry.everyElementTakesDroppedFiles()
        registry.everyElementRaises(FocusElementContract.isFocusedChanged)
    }
}
#endif
