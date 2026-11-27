// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a canvas draws with: each setting holds until the next of its kind, `saveGraphics` remembers them all and
/// `restoreGraphics` puts them back - the same on every host drawing in Swift.
/// Design: docs/design/types/drawing.md#settings-hold-until-changed
@_spi(Host) public struct CanvasSettings: Equatable, Sendable {
    /// The color fills are drawn in: black until set.
    public var fill: MemberValue = .color(red: 0, green: 0, blue: 0, alpha: 255)

    /// The color outlines are drawn in: black until set.
    public var stroke: MemberValue = .color(red: 0, green: 0, blue: 0, alpha: 255)

    /// The color text is drawn in: black until set.
    public var text: MemberValue = .color(red: 0, green: 0, blue: 0, alpha: 255)

    /// An outline's width, never below nothing: one until set.
    public var lineWidth = 1.0

    /// The text's size in points; the platform's own until set.
    public var fontSize: Double?

    /// How opaque everything is drawn, from nothing to whole: whole until set.
    public var alpha = 1.0

    private var saved: [CanvasSettings] = []

    /// The settings a drawing starts with: black, one wide, whole.
    public init() {}

    /// Takes `instruction` where it is a setting or a state's saving or putting back: whether it was one.
    public mutating func take(_ instruction: CanvasInstruction) -> Bool {
        switch instruction {
        case .fillColor(let color): fill = color
        case .strokeColor(let color): stroke = color
        case .textColor(let color): text = color
        case .lineWidth(let width): lineWidth = max(0, width)
        case .fontSize(let size): fontSize = max(0, size)
        case .opacity(let value): alpha = min(max(value, 0), 1)
        case .saveGraphics: saved.append(self)
        case .restoreGraphics:
            guard let last = saved.popLast() else { return true }
            let stack = saved
            self = last
            saved = stack
        default: return false
        }
        return true
    }

    /// How many states are saved and not yet put back.
    public var savedDepth: Int { saved.count }

    /// Replays `instructions` in order with the settings from their start: each setting taken into them, each state
    /// saved told to `save` and each put back to `restore` - one with none saved does nothing - and every other
    /// instruction drawn by `draw` with the settings as they stand; a state left saved is put back as the drawing ends.
    public static func replay(
        _ instructions: [CanvasInstruction], save: () -> Void, restore: () -> Void,
        draw: (CanvasInstruction, CanvasSettings) -> Void
    ) {
        var settings = CanvasSettings()
        for instruction in instructions {
            let depth = settings.savedDepth
            guard settings.take(instruction) else {
                draw(instruction, settings)
                continue
            }
            if settings.savedDepth > depth { save() } else if settings.savedDepth < depth { restore() }
        }
        for _ in 0..<settings.savedDepth { restore() }
    }
}
