// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page a view presents, on a sheet: the browser's own modal `<dialog>` over the window - a card in the
/// middle, from the bottom where the page is narrow - its bar, where a stack in it brings one, the page's chrome
/// with a button closing it, the page in the room under it. Escape is the user's dismissal: the tree decides.
/// Design: docs/design/platforms/web/pages.md#sheets
@MainActor
final class WebSheet {
    private let dialog = WebDOMView(tag: "dialog")
    let bar = WebWindowBar()
    private let room = WebLayoutView(arrangement: .single)

    /// What the sheet lays over its page, each layer over the dialog whole, the first lowest; a touch beside what
    /// they hold goes on to the page.
    private let overlays = WebLayoutView(arrangement: .layers)

    /// The view the sheet shows.
    let page: WebDOMView

    /// What the sheet does when the user closes it.
    var onClosedByUser: () -> Void = {}

    /// A finger pulling the sheet down: its pointer, where it went down, and the pull once it moved down past the
    /// press's distance (`SheetPull`).
    private var pull: (pointer: Int, from: Point, reading: SheetPull?)?

    init(page: WebDOMView) {
        self.page = page
        dialog.attribute("class", "stateui-sheet")
        room.attribute("class", "stateui-sheet-room")
        overlays.attribute("class", "stateui-overlays")
        overlays.style("position", "absolute")
        overlays.style("inset", "0")
        overlays.setLetsInputThrough(true)
        WebRelay.insert(bar.node, into: dialog.node, at: 0)
        WebRelay.insert(room.node, into: dialog.node, at: 1)
        WebRelay.insert(overlays.node, into: dialog.node, at: 2)
        room.setItems([(page, { LayoutValues() })])
        bar.onClose = { [weak self] in self?.onClosedByUser() }
        dialog.hear(.dismiss) { [weak self] in self?.onClosedByUser() }
        listenForThePull()
    }

    /// A finger pulls a phone's sheet down from where nothing under it scrolls up and down: the sheet stands under
    /// the finger, and its lift closes it as the user's dismissal - pulled far enough, or thrown - or lets it back.
    /// Design: docs/design/platforms/web/pages.md#sheets
    private func listenForThePull() {
        dialog.listen("pointerdown") { [weak self] in
            guard let self, pull == nil, WebRelay.narrowPage, WebRelay.eventPointer.kind == .touch,
                  !WebRelay.eventScrollsUnder(dialog.node)
            else { return }
            pull = (WebRelay.eventPointer.id, WebRelay.eventPointer.at, nil)
        }
        dialog.listen("pointermove") { [weak self] in
            guard let self, let (pointer, from, reading) = pull, WebRelay.eventPointer.id == pointer else { return }
            let at = WebRelay.eventPointer.at
            let (across, down) = (at.x - from.x, at.y - from.y)
            var taken = reading
            if taken == nil {
                guard down > Self.pressDistance || abs(across) > Self.pressDistance || down < -Self.pressDistance
                else { return }
                // Asked again as the pull would begin: the finger may have opened a menu by holding meanwhile.
                guard down > abs(across), !WebRelay.eventScrollsUnder(dialog.node) else { return pull = nil }
                taken = SheetPull(height: WebRelay.eventSize.height)
                WebRelay.capturePointer(dialog.node)
                dialog.style("transition", "none")
            }
            guard var reading = taken else { return }
            WebRelay.takeEvent()
            let standing = reading.moved(to: down - Self.pressDistance, at: WebRelay.eventTime)
            dialog.style("translate", "0 \(standing)px")
            pull = (pointer, from, reading)
        }
        // Safari on iOS pans the page under the dialog by a touch's moves: a finger that may pull keeps them, from the
        // first.
        dialog.listen("touchmove") { [weak self] in
            if self?.pull != nil { WebRelay.takeEvent() }
        }
        for event in ["pointerup", "pointercancel"] { listenForTheLift(event) }
    }

    /// The finger pulling lifts, or is taken away by `event`: the sheet closes or comes back.
    private func listenForTheLift(_ event: String) {
        dialog.listen(event) { [weak self] in
            guard let self, let (pointer, _, reading) = pull, WebRelay.eventPointer.id == pointer else { return }
            pull = nil
            guard let reading else { return }
            dialog.style("transition", nil)
            if event == "pointerup", reading.closes(at: WebRelay.eventTime) { return onClosedByUser() }
            dialog.style("translate", nil)
        }
    }

    /// How far a finger goes before it pulls the sheet, in CSS pixels: a press's, not a tap's.
    private static let pressDistance = 10.0

    /// Shows the sheet over the window and the sheets before it.
    func present() {
        WebRelay.insert(dialog.node, into: WebRelay.body, at: 0)
        WebRelay.showModal(dialog.node)
    }

    /// Lays `layers` over the page, the first lowest.
    /// Design: docs/design/platforms/web/pages.md#overlays
    func showOverlays(_ layers: [WebDOMView]) {
        overlays.setItems(layers.map { ($0, { LayoutValues() }) })
    }

    /// Stands the sheet as large as its page where it `fits`, at the dialog's standard size otherwise
    /// (`SheetSizeArithmetic`).
    func fits(_ fits: Bool) {
        dialog.attribute("data-fits", fits ? "" : nil)
    }

    /// Shows the bar's close button where `offers`, which closes the sheet as the user's dismissal.
    func offersClose(_ offers: Bool) {
        bar.onClose = offers ? { [weak self] in self?.onClosedByUser() } : nil
    }

    /// Stands the sheet on `ground` - its window's background - laid over the sheet's own surface; on that surface
    /// alone where it is empty.
    /// Design: docs/design/platforms/web/pages.md#sheets
    func stand(on ground: HostMaterial) {
        let painted = WebCSS.fill(ground.painted)
        let opaque = ground.painted.flatMap { HostBrush($0).firstColor?.color?.alpha } == 255
        dialog.style("background-color", opaque ? painted : nil)
        dialog.style("background-image", opaque ? nil : painted.map { "linear-gradient(\($0), \($0))" })
        dialog.style("--stateui-ground-color", painted)
    }

    /// The dialog's element, which a driver reads the sheet's ground off.
    var dialogNode: Int32 { dialog.node }

    /// Moves the sheet out as it closes - below the screen on a phone, fading elsewhere - deaf meanwhile, and calls
    /// `went` once it is out.
    /// Design: docs/design/platforms/web/pages.md#sheets
    func moveOut(_ went: @escaping () -> Void) {
        onClosedByUser = {}
        bar.onBack = {}
        pull = nil
        dialog.attribute("inert", "")
        dialog.attribute("data-closing", "")
        _ = dialog.held(WebRelay.afterMotion(dialog.node, went))
    }

    /// Takes the sheet away; its page stays the tree's.
    func close() {
        WebRelay.closeModal(dialog.node)
        room.setItems([])
        overlays.setItems([])
        bar.release()
        room.release()
        overlays.release()
        dialog.release()
    }
}
