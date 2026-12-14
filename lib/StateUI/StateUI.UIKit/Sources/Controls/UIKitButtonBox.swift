// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A button's own box - its fill, outline and shape (`BoxArithmetic`) - on the configuration of the button it stands
/// for, a `Button`'s and a toggle's button alike: the configuration's background, but for an oval, which its corners
/// cannot draw - a face of the button's own then. A capsule's corners are half its shorter side, as everywhere. What
/// the tree leaves unsaid is the platform's configuration's own.
/// Design: docs/design/host/layout.md#a-box
@MainActor
struct UIKitButtonBox {
    /// The outline the box follows, its corners rounded as the button is laid out; nil where the tree says none,
    /// the platform's own corners standing.
    private(set) var shape: BoxShape?

    /// `configuration` wearing the box the tree gives, over `own` - the platform configuration it stands on.
    mutating func dress(
        _ configuration: inout UIButton.Configuration, own: UIButton.Configuration, fill: MemberValue?,
        stroke: MemberValue?, width: Double?, shape: MemberValue?, in bounds: CGRect
    ) {
        let fill = fill.flatMap(UIColor.init(stateUI:))
        let outline = BoxArithmetic.outlineWidth(stroke: stroke, width: width)
        let line = outline > 0 ? UIKitBrush(stroke).lineColor : nil
        let outlined = BoxArithmetic.outline(shape)
        var box = own.background
        if outlined == .ellipse {
            box.customView = UIKitOvalFace(fill: fill, stroke: line, width: outline)
            box.backgroundColor = .clear
        } else {
            if let fill { box.backgroundColor = fill }
            if let line {
                box.strokeWidth = outline
                box.strokeColor = line
            }
        }
        self.shape = shape == nil ? nil : outlined
        configuration.background = box
        configuration.cornerStyle = self.shape == nil ? own.cornerStyle : .fixed
        if let radius = cornerRadius(in: bounds) { configuration.background.cornerRadius = radius }
    }

    /// The box's corners as its outline says in `bounds`; nil where the tree gives it no outline.
    func cornerRadius(in bounds: CGRect) -> CGFloat? {
        shape.map { CGFloat(BoxArithmetic.cornerRadius(of: $0, width: bounds.width, height: bounds.height)) }
    }

    /// `standing` moved onto `own` - another platform configuration - keeping all the button set on it.
    static func rebased(_ standing: UIButton.Configuration, on own: UIButton.Configuration) -> UIButton.Configuration {
        var next = own
        next.title = standing.title
        next.image = standing.image
        next.imagePlacement = standing.imagePlacement
        next.imagePadding = standing.imagePadding
        next.titleLineBreakMode = standing.titleLineBreakMode
        next.titleAlignment = standing.titleAlignment
        next.titleTextAttributesTransformer = standing.titleTextAttributesTransformer
        next.imageColorTransformer = standing.imageColorTransformer
        next.contentInsets = standing.contentInsets
        next.baseForegroundColor = standing.baseForegroundColor
        return next
    }
}
#endif
