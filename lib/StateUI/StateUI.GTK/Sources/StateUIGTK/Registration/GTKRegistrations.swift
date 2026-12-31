// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// The contracts this host realizes through the core's registry: how each element's view is made, which of its
/// members the view takes, and what it reports.
@MainActor
enum GTKRegistrations {
    /// The registry, built once.
    static let registry: Registry<GTKView> = {
        let registry = Registry<GTKView>()

        text(registry)
        buttons(registry)
        toggles(registry)
        values(registry)
        indicators(registry)
        pickers(registry)
        dates(registry)
        colors(registry)
        fields(registry)
        layouts(registry)
        pictures(registry)
        shapes(registry)
        canvas(registry)
        items(registry)
        toolbars(registry)
        shared(registry)

        return registry
    }()

    /// What `GTKElement` puts on every view wearing each member's contract, and what the host layer's rules realize
    /// on every element GTK shows.
    static func shared(_ registry: Registry<GTKView>) {
        registry.everyElementRealizes(VisualElementContract.opacity)
        registry.everyElementRealizes(VisualElementContract.isVisible)
        registry.everyElementRealizes(EnabledElementContract.isEnabled)
        registry.everyElementRealizes(VisualElementContract.ignoresInput)
        registry.everyElementRealizes(BackgroundElementContract.background)
        // GTK 4 identifies no accessible made in code: it is met by its role, its label and its place.
        registry.everyElementMeetsAssistiveTechnology(identifying: false, sayingKinds: false)
        registry.everyElementShowsItsTooltip()
        registry.everyElementTakesItsPlace()
        registry.everyElementIsDrawnOverItsPlace()
        registry.everyElementEntersByItsTransition()
        registry.everyElementHearsTheUser()
        registry.everyElementTakesOneTapPerRun()
        registry.everyElementTakesItsKeys()
        registry.everyElementDragsAndDrops()
        registry.everyElementTakesDroppedFiles()
        registry.everyElementRaises(FocusElementContract.isFocusedChanged)
    }

    /// The acts this host performs: every host's (`HostActs.performed`), the files (`HostActs.files`), the requests
    /// (`HostActs.network`) and a list scrolled to an item.
    static let acts: [any ContractMember] =
        HostActs.performed + HostActs.files + HostActs.network + [ItemsViewContract.scrollTo]

}
