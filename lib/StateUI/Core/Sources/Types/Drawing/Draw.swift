// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Everything a drawing can tell the canvas to do.
///
///     Canvas {
///         Draw.fillColor(.cornflowerBlue)
///         Draw.fillRoundedRectangle(x: 0, y: 0, width: 120, height: 40, cornerRadius: 8)
///
///         Draw.textColor(.white)
///         Draw.fontSize(14)
///         Draw.text(
///             "Hello",
///             x: 0, y: 0, width: 120, height: 40,
///             horizontalAlignment: .center, verticalAlignment: .center)
///     }
///
/// The instructions run in the order they are written, and a setting holds
/// until the next of its kind: a `fillColor` paints every `fill…` after it
/// until another `fillColor` says otherwise.
public enum Draw {
    // MARK: - What the canvas draws with

    /// The color the `fill…` instructions paint with.
    public static func fillColor(_ value: Color) -> DrawCommand {
        DrawCommand(.fillColor, [value.memberValue])
    }

    /// The color the `stroke…` instructions outline with.
    public static func strokeColor(_ value: Color) -> DrawCommand {
        DrawCommand(.strokeColor, [value.memberValue])
    }

    /// The color `Draw.text` writes in.
    public static func textColor(_ value: Color) -> DrawCommand {
        DrawCommand(.textColor, [value.memberValue])
    }

    /// How wide the `stroke…` outline is, in device units.
    public static func lineWidth(_ value: Double) -> DrawCommand {
        DrawCommand(.lineWidth, [.number(value)])
    }

    /// How big `Draw.text` writes.
    public static func fontSize(_ value: Double) -> DrawCommand {
        DrawCommand(.fontSize, [.number(value)])
    }

    /// How opaque everything after this is, from 0 to 1.
    public static func opacity(_ value: Double) -> DrawCommand {
        DrawCommand(.opacity, [.number(value)])
    }

    // MARK: - Outlines

    /// A straight line.
    ///
    /// - Parameters:
    ///   - x1: where it starts, across.
    ///   - y1: where it starts, down.
    ///   - x2: where it ends, across.
    ///   - y2: where it ends, down.
    public static func strokeLine(x1: Double, y1: Double, x2: Double, y2: Double) -> DrawCommand {
        DrawCommand(.strokeLine, [.number(x1), .number(y1), .number(x2), .number(y2)])
    }

    /// The outline of a rectangle.
    ///
    /// - Parameters:
    ///   - x: the left edge.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    public static func strokeRectangle(
        x: Double, y: Double, width: Double, height: Double
    ) -> DrawCommand {
        DrawCommand(.strokeRectangle, [.number(x), .number(y), .number(width), .number(height)])
    }

    /// The outline of a rectangle with rounded corners.
    ///
    /// - Parameters:
    ///   - x: the left edge.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    ///   - cornerRadius: how far the corners are rounded.
    public static func strokeRoundedRectangle(
        x: Double, y: Double, width: Double, height: Double, cornerRadius: Double
    ) -> DrawCommand {
        DrawCommand(.strokeRoundedRectangle, [
            .number(x), .number(y), .number(width), .number(height), .number(cornerRadius),
        ])
    }

    /// The outline of an oval filling the rectangle given.
    ///
    /// - Parameters:
    ///   - x: the left edge of the rectangle it fits in.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    public static func strokeEllipse(
        x: Double, y: Double, width: Double, height: Double
    ) -> DrawCommand {
        DrawCommand(.strokeEllipse, [.number(x), .number(y), .number(width), .number(height)])
    }

    /// Part of the outline of an oval.
    ///
    /// - Parameters:
    ///   - x: the left edge of the rectangle the oval fits in.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    ///   - startAngle: where the arc begins, in degrees clockwise from the right: -90 is the top.
    ///   - endAngle: where it ends.
    ///   - clockwise: which way round it goes between the two.
    ///   - closed: whether the two ends are joined back up.
    public static func strokeArc(
        x: Double, y: Double, width: Double, height: Double,
        startAngle: Double, endAngle: Double, clockwise: Bool, closed: Bool
    ) -> DrawCommand {
        DrawCommand(.strokeArc, [
            .number(x), .number(y), .number(width), .number(height),
            .number(startAngle), .number(endAngle), .bool(clockwise), .bool(closed),
        ])
    }

    /// Strokes an outline in canvas coordinates using the current stroke color and line width.
    ///
    ///     Draw.strokePath(PathGeometry(from: .zero) { path in
    ///         path.line(to: Point(x: 40, y: 20))
    ///     })
    public static func strokePath(_ geometry: PathGeometry) -> DrawCommand {
        DrawCommand(.strokePath, [geometry.memberValue])
    }

    // MARK: - Solid shapes

    /// A filled rectangle.
    ///
    /// - Parameters:
    ///   - x: the left edge.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    public static func fillRectangle(
        x: Double, y: Double, width: Double, height: Double
    ) -> DrawCommand {
        DrawCommand(.fillRectangle, [.number(x), .number(y), .number(width), .number(height)])
    }

    /// A filled rectangle with rounded corners.
    ///
    /// - Parameters:
    ///   - x: the left edge.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    ///   - cornerRadius: how far the corners are rounded.
    public static func fillRoundedRectangle(
        x: Double, y: Double, width: Double, height: Double, cornerRadius: Double
    ) -> DrawCommand {
        DrawCommand(.fillRoundedRectangle, [
            .number(x), .number(y), .number(width), .number(height), .number(cornerRadius),
        ])
    }

    /// A filled oval.
    ///
    /// - Parameters:
    ///   - x: the left edge of the rectangle it fits in.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    public static func fillEllipse(
        x: Double, y: Double, width: Double, height: Double
    ) -> DrawCommand {
        DrawCommand(.fillEllipse, [.number(x), .number(y), .number(width), .number(height)])
    }

    /// A filled wedge of an oval - what a pie chart is made of.
    ///
    /// - Parameters:
    ///   - x: the left edge of the rectangle the oval fits in.
    ///   - y: the top edge.
    ///   - width: how wide.
    ///   - height: how tall.
    ///   - startAngle: where the wedge begins, in degrees, 0 being to the right.
    ///   - endAngle: where it ends.
    ///   - clockwise: which way round it goes between the two.
    public static func fillArc(
        x: Double, y: Double, width: Double, height: Double,
        startAngle: Double, endAngle: Double, clockwise: Bool
    ) -> DrawCommand {
        DrawCommand(.fillArc, [
            .number(x), .number(y), .number(width), .number(height),
            .number(startAngle), .number(endAngle), .bool(clockwise),
        ])
    }

    /// Fills an outline in canvas coordinates using the nonzero rule. Open contours are closed for this fill only.
    public static func fillPath(_ geometry: PathGeometry) -> DrawCommand {
        DrawCommand(.fillPath, [geometry.memberValue])
    }

    // MARK: - Text

    /// A piece of text, inside a box.
    ///
    ///     Draw.text("42", x: 0, y: 100, width: 32, height: 16,
    ///                     horizontalAlignment: .center)
    ///
    /// Text goes in a box rather than at a point: the box is what the two
    /// alignments place it in, and what clips it.
    ///
    /// - Parameters:
    ///   - text: what to write.
    ///   - x: the left edge of the box.
    ///   - y: its top edge - not the baseline.
    ///   - width: how wide the box is. Text that does not fit is clipped.
    ///   - height: how tall.
    ///   - horizontalAlignment: where the text sits across the box - `.start`
    ///     against its left edge, `.end` against its right: a canvas draws in
    ///     its own coordinates, not in a reading direction.
    ///   - verticalAlignment: and down it - `.top`, `.center` or `.bottom`.
    public static func text(
        _ text: String,
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        horizontalAlignment: TextAlignment = .start,
        verticalAlignment: VerticalTextAlignment = .top
    ) -> DrawCommand {
        DrawCommand(.text, [
            .number(x), .number(y), .number(width), .number(height),
            .enumeration(horizontalAlignment.rawValue), .enumeration(verticalAlignment.rawValue),
            .string(text),
        ])
    }

    // MARK: - Where the canvas draws

    /// Moves everything drawn after it, as a view's `ViewTransform.translate` moves the view.
    ///
    /// - Parameters:
    ///   - x: how far across.
    ///   - y: how far down.
    public static func translate(_ x: Double, _ y: Double) -> DrawCommand {
        DrawCommand(.translate, [.number(x), .number(y)])
    }

    /// Turns everything drawn after it, in degrees clockwise about the origin.
    public static func rotate(_ degrees: Double) -> DrawCommand {
        DrawCommand(.rotate, [.number(degrees)])
    }

    /// Resizes everything drawn after it by `factor` both ways, 1 being unchanged, as a view's
    /// `ViewTransform.scale` resizes the view.
    public static func scale(_ factor: Double) -> DrawCommand {
        DrawCommand(.scale, [.number(factor), .number(factor)])
    }

    /// Resizes everything drawn after it across, 1 being unchanged.
    public static func scaleX(_ factor: Double) -> DrawCommand {
        DrawCommand(.scale, [.number(factor), .number(1)])
    }

    /// Resizes everything drawn after it down, 1 being unchanged.
    public static func scaleY(_ factor: Double) -> DrawCommand {
        DrawCommand(.scale, [.number(1), .number(factor)])
    }

    /// Remembers the colors, sizes and transforms in force - the graphics, not a
    /// state of the application - for a later `restoreGraphics` to put back.
    ///
    ///     Draw.saveGraphics()
    ///     Draw.translate(40, 0)
    ///     Draw.rotate(45)
    ///     Draw.fillRectangle(x: 0, y: 0, width: 20, height: 20)
    ///     Draw.restoreGraphics()
    ///
    /// Everything after this line inherits what was in force, so the pair is
    /// what keeps one rotated shape from turning the rest of the drawing.
    public static func saveGraphics() -> DrawCommand {
        DrawCommand(.saveGraphics)
    }

    /// Puts back what the last `saveGraphics` remembered.
    public static func restoreGraphics() -> DrawCommand {
        DrawCommand(.restoreGraphics)
    }
}
