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
    /// travelling to a new place is reported there once. At `.presentation` it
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

/// A container whose content is built from the space it was given.
///
///     GeometryReader { frame in
///         Text("half of \(Int(frame.width)) is \(Int(frame.width / 2))")
///             .width(frame.width / 2)
///     }
///
/// The closure runs again whenever the frame settles somewhere new; before the
/// first layout it does not run, and the reader holds nothing. Several views stack on top of
/// each other, as in a `Grid`. To report a frame rather than build from it,
/// write `.onFrameChanged` on the view.
public struct GeometryReader: View {
    /// The last frame the layout settled on; nil until the first report.
    @State private var frame: Rect?

    /// Which coordinates the closure is handed.
    private let space: CoordinateSpace

    /// What to show, given the space it will live in.
    private let build: (Rect) -> [Node]

    /// A reader handing its content closure the frame in its parent's
    /// coordinates.
    ///
    /// - Parameter content: What to show, built again as each measurement
    ///   settles.
    public init<Content: Views>(@ViewBuilder content: @escaping (Rect) -> Content) {
        self.init(in: .parent, content: content)
    }

    /// The same, in the coordinates named - `.global` for where this sits in
    /// the window, `.safeArea` for where it sits inside what is not covered.
    ///
    /// - Parameters:
    ///   - space: Which coordinates to hand over.
    ///   - content: What to show, built again as each measurement settles.
    public init<Content: Views>(
        in space: CoordinateSpace,
        @ViewBuilder content: @escaping (Rect) -> Content
    ) {
        self.space = space
        self.build = { content($0).nodes }
    }

    /// The content, in a Grid that fills the offered space and writes its own
    /// frame into the state this body reads.
    public var body: some View {
        // An equal frame writes nothing: a rebuilt reader hears its frame once more, and a write would rebuild it
        // again for every scrolled report.
        Grid { BuiltViews(nodes: frame.map(build) ?? []) }
            .onFrameChanged(in: space) { if frame != $0 { frame = $0 } }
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
