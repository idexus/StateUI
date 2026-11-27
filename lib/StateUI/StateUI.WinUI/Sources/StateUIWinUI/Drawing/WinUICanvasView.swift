// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

/// A Canvas: the relay's panel, which replays the drawing with Direct2D; the whole drawing crosses in one call.
/// Design: docs/design/platforms/winui/drawing.md#a-canvas
@MainActor
final class WinUICanvasView: WinUIView {
    init() {
        super.init { number in stateui_winui_canvas_make(number) }
    }

    /// What the canvas is filled with under its drawing: a color, or a brush's first color; nil for nothing. Its
    /// panel's own background is the surface its drawing is replayed on, so the ground is painted there.
    /// Design: docs/design/platforms/winui/drawing.md#a-views-background
    override func setBackground(_ value: MemberValue?) {
        stateui_winui_canvas_set_ground(handle, WinUIBrush(value).colors.first ?? 0)
    }

    /// The drawing, its instructions in the order they were written - its words at the size of body text until it
    /// sets one; nil draws nothing.
    func draw(_ drawing: [DrawCommand]?) {
        let flat = HostDrawing(drawing ?? [], wordsSize: TextStyle.body.winUISize)
        let words = flat.strings.flatMap { $0.utf8.map { CChar(bitPattern: $0) } }
        let lengths = flat.strings.map { Int32($0.utf8.count) }
        flat.ints.withUnsafeBufferPointer { ints in
            flat.numbers.withUnsafeBufferPointer { numbers in
                words.withUnsafeBufferPointer { words in
                    lengths.withUnsafeBufferPointer { lengths in
                        stateui_winui_canvas_draw(
                            handle, ints.baseAddress, Int32(ints.count), numbers.baseAddress, Int32(numbers.count),
                            words.baseAddress, lengths.baseAddress, Int32(lengths.count))
                    }
                }
            }
        }
    }
}
