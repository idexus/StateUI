// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// An Image: a WinUI `Image` showing a picture from the application's folder or bytes at its own size, or a
/// `FontIcon` showing an icon, filling the room it is given as the aspect says.
/// Design: docs/design/platforms/winui/controls.md#pictures
@MainActor
final class WinUIImageView: WinUIView {
    /// The picture shown, and whether it was found.
    private(set) var picture: HostPicture?
    private(set) var found = false

    /// How the picture fills its room.
    private var aspect = ContentMode.fit

    /// The size an SVG declares, in DIPs; nil for a bitmap, whose size WinUI knows once it has read it.
    private var declared: Size?

    /// The drawings of an SVG by their DIPs: the one shown and the one on its way.
    private var rasters = PictureRasters()

    /// The color an icon of the platform's is drawn in, as packed ARGB; nil for the words' color.
    var tint: UInt32? {
        didSet { if tint != oldValue { showTint() } }
    }

    init() {
        super.init { _ in stateui_winui_image_make() }
    }

    /// Draws the icon shown in its tint, or in the words' color.
    private func showTint() {
        stateui_winui_image_tint(handle, tint ?? 0, tint != nil)
    }

    /// Whether a picture with frames runs them; standing, it stands on the one it reached.
    var isAnimating = HostPicture.runsFrames(nil) {
        didSet { if isAnimating != oldValue { showFrames() } }
    }

    /// Whether the bitmap shown runs its frames, as WinUI holds it.
    var playing: Bool { stateui_winui_image_playing(handle) }

    /// Tells each bitmap shown whether to run its frames: a new picture is a new bitmap.
    private func showFrames() {
        stateui_winui_image_play(handle, isAnimating)
    }

    /// Shows `picture`, filling its room as `aspect` says. Its layout is told itself: WinUI hears nothing from a
    /// picture that asks it for no room.
    func apply(picture: HostPicture?, aspect: ContentMode) {
        self.picture = picture
        self.aspect = aspect
        var size = [0.0, 0.0]
        let lines = WinUIPictures.lines(picture)
        found = WinUIStrings.withCStrings(lines) { names in
            stateui_winui_image_set(handle, names, Int32(lines.count), aspect.rawValue, &size)
        }
        if !found { WinUIRuntime.log.error("no picture \(picture?.identity ?? "") among the application's pictures") }
        declared = size[0] > 0 && size[1] > 0 ? Size(width: size[0], height: size[1]) : nil
        rasters = PictureRasters()
        if let placed { draw(in: placed) }
        placingLayout?.invalidateMeasurements()
        showTint()
        showFrames()
    }

    /// The picture's own size, whatever the room offered: an SVG's declared, a bitmap's once read. WinUI is asked
    /// for no room, so the picture is drawn in the place its layout gives it.
    /// Design: docs/design/platforms/winui/controls.md#pictures
    override func measure(width: Double?, height: Double?) -> Size {
        _ = super.measure(width: 0, height: 0)
        if let declared { return declared }
        var size = [0.0, 0.0]
        stateui_winui_image_size(handle, &size)
        return Size(width: size[0], height: size[1])
    }

    override func layout(_ place: Rect) {
        super.layout(place)
        draw(in: place)
    }

    /// Draws an SVG at the size it shows at in `room` - in its own proportions, or, stretched, at the room's - so
    /// WinUI fills the room from it; again only as it crosses a step of its pixels, so a size in motion does not
    /// draw it every frame (`PictureArithmetic.vectorPixels`, `PictureRasters`). A later drawing is made under the
    /// one shown, which stays until it is: WinUI stands an image blank through each drawing it is given.
    /// Design: docs/design/platforms/winui/controls.md#pictures
    private func draw(in room: Rect) {
        guard let declared, room.width > 0, room.height > 0 else { return }

        let wanted = PictureArithmetic.vectorPixels(
            declared, in: Size(width: room.width, height: room.height), aspect: aspect, scale: 1)
        guard wanted.width > 0, wanted.height > 0, let size = rasters.asks(for: wanted) else { return }

        // A source given inside a layout pass ends it there: the page would take a pass for each of its pictures.
        // Design: docs/design/platforms/winui/controls.md#drawn-once-the-pass-is-over
        guard Self.arranging > 0, WinUIRuntime.shared != nil else { return start(size) }
        WinUIRuntime.afterLayout { [weak self] in self?.start(size) }
    }

    /// Has the drawing at `size` made, where it is still the one asked for.
    private func start(_ size: Size) {
        guard rasters.coming == size else { return }
        if stateui_winui_image_draw(handle, number, size.width, size.height) { _ = rasters.landed(size) }
    }

    /// The drawing asked at `size` was `made`, or cannot be: shown where it is still the one on its way.
    func drawn(_ size: Size, made: Bool) {
        guard made else { return rasters.lost(size) }
        if rasters.landed(size) { stateui_winui_image_take(handle) }
    }
}
