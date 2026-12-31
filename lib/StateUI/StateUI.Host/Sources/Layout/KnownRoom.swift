// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

// The room the tree itself knows an element's content to have, before any toolkit lays it out.
// Design: docs/design/host/layout.md#a-known-height
extension MountedElement {
    /// The height of the element's content as the tree states it: its own stated height, or - a ZStack's child
    /// standing in the whole of its room - the ZStack's known height less the child's margin, no more than the most
    /// the child takes; each less the element's padding. Nil where a toolkit's pass decides it.
    var knownContentHeight: Double? {
        let padding = insets(.padding)
        let values = layoutValues
        if let stated = values.height { return max(0, stated - padding.top - padding.bottom) }
        guard values.area == nil, let holder = parent, holder.type == .zStack,
              let room = holder.knownContentHeight
        else { return nil }
        let own = min(room - values.margin.top - values.margin.bottom, values.maximumHeight ?? .infinity)
        return max(0, own - padding.top - padding.bottom)
    }

    /// A height the tree states changed on this element: its own program, and each one standing in its room through
    /// ZStacks, is measured again where it now says another size.
    func knownHeightMoved() {
        if layoutProgram != nil { measuredAgainWhereItsSizeMoved() }
        guard type == .zStack else { return }
        for child in children { child.knownHeightMoved() }
    }

    /// The size a host writes on the layout's view where its toolkit takes the size as written - the Web: as wide
    /// as the program says by itself, as tall as it says in the width the view was last laid out to, within its
    /// padding; nil where the program says none. The width it asks in is the toolkit's, never one this answer
    /// gave, so writing it moves no width. The host layer holds the program to the whole of it
    /// (`measuredAgainWhereItsSizeMoved`).
    /// Design: docs/design/host/layout.md#a-size-written-on-the-view
    public func writtenProgramSize() -> Size? {
        let written = writtenProgramSizeNow()
        saidWritten = .some(written)
        return written
    }

    /// The size to write as the program answers now, kept nowhere.
    func writtenProgramSizeNow() -> Size? {
        let padding = insets(.padding)
        let fitted = laidOutRoom.flatMap { programSizeNow(max(0, $0.width - padding.start - padding.end)) }
        guard let natural = programSizeNow(nil) else { return nil }
        return Size(width: natural.width, height: fitted?.height ?? natural.height)
    }

    /// The values a known height is worked out from.
    static let knownHeightSources: Set<PropertyKey> = [
        VisualElementContract.height.token, VisualElementContract.maximumHeight.token, .padding, .margin, .area,
    ]
}
