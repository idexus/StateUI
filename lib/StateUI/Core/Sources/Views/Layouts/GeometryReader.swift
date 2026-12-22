// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Design: docs/design/views/measured-layouts.md#frame-reader

/// A container whose content is built from where it stands: its size, its frame in its parent and in the window.
///
///     GeometryReader { geometry in
///         Text("half of \(Int(geometry.size.width)) is \(Int(geometry.size.width / 2))")
///             .width(geometry.size.width / 2)
///     }
///
/// The closure runs again whenever a fact it read settles somewhere new; before
/// the first layout it does not run, and the reader holds nothing. Several views stack on top of
/// each other, as in a `Grid`. To read a frame rather than build from it, write `.samples(\.layoutFrame)` on the
/// view.
public struct GeometryReader: View {
    /// Whether a layout measured the reader yet; until then it holds nothing.
    @State private var measured = false

    /// Each fact of the last measurement in a state of its own, so the content reads only what it asks.
    @State private var size = Size(width: 0, height: 0)
    @State private var frame = Rect.zero
    @State private var global = Rect.zero
    @State private var safeArea = Rect.zero

    /// What to show, given where it will stand.
    private let build: (ViewGeometry) -> [Node]

    /// A reader handing its content closure the geometry its layout settled.
    ///
    /// - Parameter content: What to show, built again as a fact it read settles anew.
    public init<Content: Views>(@ViewBuilder content: @escaping (ViewGeometry) -> Content) {
        self.build = { content($0).nodes }
    }

    /// The content, in a Grid that fills the offered space and writes its measurement into the states it reads.
    public var body: some View {
        let geometry = ViewGeometry(size: $size, frame: $frame, global: $global, safeArea: $safeArea)
        // An equal fact writes nothing: a rebuilt reader hears its frame once more, and a scroll moves the window's
        // frame alone - content reading the size or the parent's frame is not built again for it.
        // Design: docs/design/views/measured-layouts.md#frame-reader
        return Grid { BuiltViews(nodes: measured ? build(geometry) : []) }
            .samples(\.layoutFrame) { settled in
                let extent = Size(width: settled.width, height: settled.height)
                if size != extent { size = extent }
                if frame != settled { frame = settled }
                if !measured { measured = true }
            }
            .samples(\.layoutFrame[in: .global], into: $global)
            .samples(\.layoutFrame[in: .safeArea], into: $safeArea)
    }
}
