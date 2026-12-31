// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a view knows of where it stands, as its layout last settled it - what a `GeometryReader` hands its content.
///
///     GeometryReader { geometry in
///         Text("\(Int(geometry.size.width)) wide")
///     }
///
/// Each fact is read where it is asked: content reading the size alone is built again when the size changes, not
/// when a scroll moves the view in the window. The geometry stays tied to its reader: a rectangle taken from it is
/// the measurement of that moment, the geometry itself - kept in an action, handed to a view - answers with the
/// latest, and whoever reads it is that fact's reader.
@MainActor
public struct ViewGeometry {
    private let sizeState: Binding<Size>
    private let frameState: Binding<Rect>
    private let globalState: Binding<Rect>
    private let safeAreaState: Binding<Rect>

    /// The geometry whose facts stand in these states.
    init(size: Binding<Size>, frame: Binding<Rect>, global: Binding<Rect>, safeArea: Binding<Rect>) {
        (sizeState, frameState, globalState, safeAreaState) = (size, frame, global, safeArea)
    }

    /// The view's size.
    public var size: Size { sizeState.wrappedValue }

    /// The view's frame in its parent's coordinates.
    public var frame: Rect { frameState.wrappedValue }

    /// The view's frame in `space`: its parent's coordinates, the window's, or measured from where content can
    /// safely sit.
    public func frame(in space: CoordinateSpace) -> Rect {
        switch space {
        case .parent: frame
        case .global: globalState.wrappedValue
        case .safeArea: safeAreaState.wrappedValue
        }
    }
}
