// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The contracts this host realizes through the core's registry: how each element's view is made, which of its
/// members the view takes, and what it reports.
@MainActor
enum WebRegistrations {
    /// The registry, built once.
    static let registry: Registry<WebDOMView> = {
        let registry = Registry<WebDOMView>()

        words(registry)
        toolbars(registry)
        toggles(registry)
        values(registry)
        indicators(registry)
        pickers(registry)
        dates(registry)
        colors(registry)
        shapes(registry)
        canvas(registry)
        items(registry)
        web(registry)
        fields(registry)
        layouts(registry)
        pictures(registry)
        shared(registry)

        return registry
    }()

    /// What `WebElement` puts on every view wearing each member's contract, and what the host layer's rules realize on
    /// every element the page shows: whether it shows and is enabled, its focus, its place, its drawing over it, its
    /// words for assistive technology, the way its words run, where it stands, the user's taps, presses, pinches and
    /// swipes and the pointer over it, and drags and drops and dropped files.
    static func shared(_ registry: Registry<WebDOMView>) {
        registry.everyElementRealizes(VisualElementContract.opacity)
        registry.everyElementRealizes(VisualElementContract.isVisible)
        registry.everyElementRealizes(EnabledElementContract.isEnabled)
        registry.everyElementRaises(FocusElementContract.isFocusedChanged)
        registry.everyElementRealizes(BackgroundElementContract.background)
        registry.everyElementRealizes(VisualElementContract.ignoresInput)
        registry.everyElementRealizes(VisualElementContract.layoutDirection)
        registry.everyElementTakesItsPlace()
        registry.everyElementIsDrawnOverItsPlace()
        registry.everyElementEntersByItsTransition()
        registry.everyElementMeetsAssistiveTechnology(identifying: true)
        registry.everyElementShowsItsTooltip()
        registry.everyElementHearsTheUser()
        registry.everyElementTakesOneTapPerRun()
        registry.everyElementTakesItsKeys()
        registry.everyElementDragsAndDrops()
        registry.everyElementTakesDroppedFiles()
    }
}
