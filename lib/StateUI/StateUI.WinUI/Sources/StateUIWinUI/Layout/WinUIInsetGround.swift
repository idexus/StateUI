// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// What an inset's layer draws while content passes under it: the theme's in-app acrylic under the inset - in the
/// page's hue where it says one - and the theme's divider over it along the edge.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@MainActor
final class WinUIInsetGround {
    let acrylic = WinUIAcrylicView()
    let line = WinUISeparatorView.separator()

    /// The ground shown; nil while none is.
    private(set) var shown: InsetGround?

    init() {
        for view in [acrylic, line] as [WinUIView] { view.setIgnoresInput(true) }
        line.setZIndex(Self.front)
    }

    /// In front of any child's rank in its layout: the greatest z-index WinUI takes.
    private static let front: Int32 = 1_000_000

    /// Shows `ground`; hidden for none.
    func show(_ ground: InsetGround?) {
        shown = ground
        acrylic.setShown(ground != nil)
        line.setShown(ground?.lineFrame != nil)
        if let ground { acrylic.tint(ground.hue) }
    }

    /// Places it in the layer's arrangement.
    func place() {
        guard let shown else { return }
        acrylic.layout(shown.frame)
        if let line = shown.lineFrame { self.line.layout(line) }
    }
}

/// One in-app acrylic brush, tinted by the page or supplied by the theme.
@MainActor
final class WinUIAcrylicView: WinUIView {
    init() {
        super.init { _ in stateui_winui_acrylic_make() }
    }

    /// Tints it in `hue`; the theme's own for none.
    func tint(_ hue: MemberValue?) {
        let color = hue.flatMap { HostBrush($0).firstColor }
        let material = color.flatMap(Color.init(memberValue:)).map {
            Material.blur(Blur(InsetGround.blur).tint($0)).memberValue
        }
        let brush = WinUIGround(HostMaterial(material))
        stateui_winui_acrylic_tint(handle, brush.kind == .acrylic, brush.argb, brush.opacity, Self.share(of: color?.argb ?? 0))
    }

    /// How much of the color `argb` tints the acrylic: `InsetGround.tint`'s share of what its alpha lets through, as WinUI's
    /// brush takes a whole color and the share apart.
    static func share(of argb: UInt32) -> Float { Float(InsetGround.tint) * Float(argb >> 24) / 255 }
}
