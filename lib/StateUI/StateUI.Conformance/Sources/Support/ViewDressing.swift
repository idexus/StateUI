// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a case puts on a specimen that only a view of a known kind takes - a state its frame lands in, the states a
/// pan carries, a handle - put on whatever kind the specimen is.
@MainActor
enum ViewDressing {
    /// `view`, its frame read by its key into `room`: where its layout puts it, or where it is `drawn`.
    static func framed<V: View>(_ view: V, into room: Binding<Rect>, drawn: Bool = false) -> some View {
        let key: KeyPath<SampleKeys<V>, SampleKey<Rect>> = drawn ? \.presentationFrame : \.layoutFrame
        return view.samples(key, into: room)
    }

    /// `view`, the hand moving `x` across it a point a point, left where the hand leaves it.
    static func moved<V: View>(_ view: V, across x: Binding<Double>) -> some View {
        view.interaction(.value(x, gesture: .translation(.horizontal)).release(.stay))
    }

    /// `view`, drawn twelve points across while a press stands on it.
    static func pressed<V: View>(_ view: V) -> some View {
        view.interaction(.press(values: .translation) { _ in PresentationOffset(translation: Point(x: 12, y: 0)) })
    }

    /// `view`, taken by the hand any way as soon as the press moves.
    static func taken<V: View>(_ view: V) -> some View {
        view.interaction(.drag(.all))
    }

    /// `view`, taken by the hand any way and dismissed thrown thirty points up.
    static func thrown<V: View>(_ view: V) -> some View {
        view.interaction(.drag(.all).dismissal(directions: .up, threshold: 30))
    }

    /// `view`, wearing the handle `focus` acts through.
    static func wearing<V: View>(_ view: V, _ focus: FocusHandle) -> some View {
        let handle = Control<V>()
        focus.hold(handle)
        return view.control(handle)
    }
}

extension ViewDressing {
    /// `view`, wearing the handle `reading` asks through.
    static func wearing<V: View>(_ view: V, _ reading: PresentationHandle) -> some View {
        let handle = Control<V>()
        reading.hold(handle)
        return view.control(handle)
    }
}

/// How one view stands, asked by a case's button: whatever kind the view is.
final class PresentationHandle: @unchecked Sendable {
    private var reading: (@MainActor () async throws -> PresentationSample)?

    /// Reads the view `handle` is pinned on.
    func hold<V: View>(_ handle: Control<V>) {
        reading = { try await handle.call(ViewContract.presentationSample) }
    }

    /// How the view stands now.
    @MainActor func presentation() async throws -> PresentationSample? {
        try await reading?()
    }
}

/// The keyboard's acts on one view, which a case's buttons call: whatever kind the view is.
final class FocusHandle: @unchecked Sendable {
    private var focusing: (@MainActor () async throws -> Bool)?
    private var unfocusing: (@MainActor () async throws -> Void)?

    /// Acts on the view `handle` is pinned on.
    func hold<V: View>(_ handle: Control<V>) {
        focusing = { try await handle.call(FocusElementContract.focus) }
        unfocusing = { try await handle.call(FocusElementContract.unfocus) }
    }

    /// Puts the keyboard on the view; whether it took it.
    @MainActor func focus() async throws -> Bool {
        try await focusing?() ?? false
    }

    /// Takes the keyboard off the view.
    @MainActor func unfocus() async throws {
        try await unfocusing?()
    }
}
