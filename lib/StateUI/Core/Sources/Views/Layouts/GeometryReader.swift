// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Measuring what a layout decided: `.onFrameChanged` on any view, and
// `GeometryReader`, a composed view whose content is built from its frame.
// Design: docs/design/views/measured-layouts.md#frame-reports

/// Which coordinates a measurement is answered in.
public enum CoordinateSpace: Sendable {
    /// The frame as the parent placed it: `x` and `y` are offsets inside the
    /// parent. The default.
    case parent

    /// The same rectangle with its origin converted to the window, ancestor
    /// offsets and scroll positions accounted for - and no transform, the
    /// view's or a layout's above it.
    case global

    /// Measured from where content can safely sit - past the status bar, the
    /// notch and any bar drawn above the page - so a view at the very top of
    /// its page's content reads zero on every platform. With no platform, in a
    /// test, it agrees with `.global`.
    case safeArea
}

extension View {
    /// Reports this view's own frame as layout settles it - the first layout
    /// included - and again when an ancestor's frame or a scroll moves it.
    ///
    ///     VStack {
    ///         …
    ///     }
    ///     .onFrameChanged { frame in height = frame.height }
    ///     .onFrameChanged(in: .global) { frame in anchor = frame }
    ///
    /// Each handler hears only changes in its own space. At `.layout` it hears
    /// where the view's layout puts it: a transform - `.translationX`,
    /// `.rotation`, `.scale` - moves what is drawn and not that frame, and a view
    /// traveling to a new place is reported there once. At `.presentation` it
    /// hears the rectangle around what is drawn: every step of the way, and the
    /// view's own transform.
    ///
    /// - Parameters:
    ///   - space: Which coordinates to answer in - the parent's unless said.
    ///   - stage: Which rectangle - the layout's unless said.
    ///   - handler: What to run with each frame.
    public func onFrameChanged(
        in space: CoordinateSpace = .parent,
        stage: ViewFrameStage = .layout,
        _ handler: @escaping @MainActor (Rect) throws -> Void
    ) -> Modified {
        // One report serves every space; each handler stays quiet while its
        // own answer is unchanged.
        let last = LastFrame()

        return onEvent(Self.frameEvent(of: stage)) { numbers in
            if let frame = last.changed(numbers, in: space) { try handler(frame) }
        }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onFrameChanged(
        in space: CoordinateSpace = .parent,
        stage: ViewFrameStage = .layout,
        policy: GatePolicy,
        _ handler: @escaping ValueEventHandler<Rect>
    ) -> Modified {
        let last = LastFrame()

        return onEvent(Self.frameEvent(of: stage), policy: policy) { numbers in
            if let frame = last.changed(numbers, in: space) { try await handler(frame) }
        }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onFrameChanged(
        in space: CoordinateSpace = .parent,
        stage: ViewFrameStage = .layout,
        gate: Gate,
        _ handler: @escaping ValueEventHandler<Rect>
    ) -> Modified {
        let last = LastFrame()

        return onEvent(Self.frameEvent(of: stage), gate: gate) { numbers in
            if let frame = last.changed(numbers, in: space) { try await handler(frame) }
        }
    }

    /// The event of a view's frame at `stage`.
    static func frameEvent(of stage: ViewFrameStage) -> ElementEvent<ViewContract, [Double]> {
        stage == .layout ? ViewContract.layoutFrameChanged : ViewContract.presentationFrameChanged
    }
}

/// What a frame handler last handed over, remembered across reports; a
/// rebuilt view starts it afresh, costing one repeated report.
@MainActor
private final class LastFrame {
    /// The rectangle the handler last ran with.
    var rect: Rect?

    /// The frame `numbers` report in `space`, where it is not the last one told.
    func changed(_ numbers: [Double], in space: CoordinateSpace) -> Rect? {
        guard let report = FrameReport(numbers) else { return nil }

        let frame = report.frame(in: space)
        guard frame != rect else { return nil }

        rect = frame
        return frame
    }
}

/// A container whose content is built from where it stands: its size, its frame in its parent and in the window.
///
///     GeometryReader { geometry in
///         Text("half of \(Int(geometry.size.width)) is \(Int(geometry.size.width / 2))")
///             .width(geometry.size.width / 2)
///     }
///
/// The closure runs again whenever a fact it read settles somewhere new; before
/// the first layout it does not run, and the reader holds nothing. Several views stack on top of
/// each other, as in a `Grid`. To report a frame rather than build from it,
/// write `.onFrameChanged` on the view.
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
            .onFrameReported { report in
                if size != report.size { size = report.size }
                if frame != report.frame { frame = report.frame }
                if global != report.global { global = report.global }
                if safeArea != report.safeArea { safeArea = report.safeArea }
                if !measured { measured = true }
            }
    }
}

extension View {
    /// Every space of this view's frame as its layout settles it, in one report.
    fileprivate func onFrameReported(_ handler: @escaping @MainActor (FrameReport) -> Void) -> Modified {
        onEvent(Self.frameEvent(of: .layout)) { numbers in
            if let report = FrameReport(numbers) { handler(report) }
        }
    }
}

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
