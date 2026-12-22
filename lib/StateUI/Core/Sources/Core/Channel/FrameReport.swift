// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One measurement as the host sends it: every space in eight numbers.
struct FrameReport {
    /// The frame in the parent's coordinates.
    let frame: Rect

    /// The same rectangle with its origin in the window's.
    let global: Rect

    /// And measured from where content can safely sit.
    let safeArea: Rect

    /// The size, the same in every space.
    var size: Size { Size(width: frame.width, height: frame.height) }

    /// Reads what a host shows of a frame: the eight numbers of one report.
    init?(memberValue: MemberValue) {
        guard case .numbers(let numbers) = memberValue else { return nil }
        self.init(numbers)
    }

    /// Reads the eight numbers of one report - x, y, width, height, windowX,
    /// windowY, safeX, safeY; any other count is nil.
    init?(_ numbers: [Double]) {
        guard numbers.count == 8 else { return nil }
        frame = Rect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
        global = Rect(x: numbers[4], y: numbers[5], width: numbers[2], height: numbers[3])
        safeArea = Rect(x: numbers[6], y: numbers[7], width: numbers[2], height: numbers[3])
    }

    /// The rectangle a space means.
    func frame(in space: CoordinateSpace) -> Rect {
        switch space {
        case .parent: return frame
        case .global: return global
        case .safeArea: return safeArea
        }
    }
}
