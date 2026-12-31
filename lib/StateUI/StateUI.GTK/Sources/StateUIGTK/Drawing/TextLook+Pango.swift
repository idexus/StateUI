// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A look as the Pango attributes GTK draws words with.
/// Design: docs/design/platforms/gtk/controls.md#words
extension TextLook {
    /// The words' color as GTK draws it; nil for GTK's own.
    var rgbaColor: GdkRGBA? { color.flatMap(GTKBrush.rgba) }

    /// What stands behind the words as GTK draws it: a brush's first color; nil for nothing.
    var rgbaBackground: GdkRGBA? { GTKBrush(background).firstColor }

    /// Puts the look on the words from byte `start` to byte `end` of `list`. A size stands in typographic points,
    /// which the desktop's text scale applies to, where the words scale, and in pixels where not - the desktop's own
    /// size where the look gives none and does not scale.
    @MainActor
    func insert(into list: OpaquePointer, from start: UInt32 = 0, to end: UInt32 = UInt32.max) {
        var made: [UnsafeMutablePointer<PangoAttribute>] = []
        let (size, weight) = gtkStanding
        // Pango counts in whole units of a 1024th: a size or a spacing it cannot hold stands as none.
        if let size = size ?? (scales ? nil : GTKEnvironment.fontSize), size > 0,
           let units = GeometryArithmetic.pixels(scales ? Self.typographic(size) : size, density: Double(PANGO_SCALE)) {
            made.append(scales ? pango_attr_size_new(units) : pango_attr_size_new_absolute(units))
        }
        if let weight { made.append(pango_attr_weight_new(PangoWeight(rawValue: UInt32(weight)))) }
        if attributes.contains(.italic) || attributesGiven {
            made.append(pango_attr_style_new(attributes.contains(.italic) ? PANGO_STYLE_ITALIC : PANGO_STYLE_NORMAL))
        }
        if attributes.contains(.monospacedDigits) || attributesGiven {
            made.append(pango_attr_font_features_new(attributes.contains(.monospacedDigits) ? "tnum 1" : "tnum 0"))
        }
        if let family = GTKEnvironment.familyName(self), !family.isEmpty { made.append(pango_attr_family_new(family)) }
        if let color = rgbaColor {
            let (red, green, blue, alpha) = Self.channels(color)
            made += [pango_attr_foreground_new(red, green, blue), pango_attr_foreground_alpha_new(alpha)]
        }
        if let background = rgbaBackground {
            let (red, green, blue, alpha) = Self.channels(background)
            made += [pango_attr_background_new(red, green, blue), pango_attr_background_alpha_new(alpha)]
        }
        if letterSpacing != 0, let units = GeometryArithmetic.pixels(letterSpacing, density: Double(PANGO_SCALE)) {
            made.append(pango_attr_letter_spacing_new(units))
        }
        if let lineHeight, lineHeight > 0 { made.append(pango_attr_line_height_new(lineHeight)) }
        if decorations.contains(.underline) { made.append(pango_attr_underline_new(PANGO_UNDERLINE_SINGLE)) }
        if decorations.contains(.strikethrough) { made.append(pango_attr_strikethrough_new(1)) }

        for attribute in made {
            attribute.pointee.start_index = start
            attribute.pointee.end_index = end
            pango_attr_list_insert(list, attribute)
        }
    }

    /// A size in StateUI's points - pixels at 96 dots an inch - in the typographic points a desktop's text scale
    /// applies to.
    static func typographic(_ size: Double) -> Double {
        size * 72 / 96
    }

    /// A color's channels as Pango takes them, each 0 to 65535.
    private static func channels(_ color: GdkRGBA) -> (UInt16, UInt16, UInt16, UInt16) {
        func channel(_ value: Float) -> UInt16 { UInt16((min(max(value, 0), 1) * 65535).rounded()) }
        return (channel(color.red), channel(color.green), channel(color.blue), channel(color.alpha))
    }
}
