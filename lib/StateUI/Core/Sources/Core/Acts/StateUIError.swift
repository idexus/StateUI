// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Something StateUI or the host could not do - each case a reason an application tells apart, its `description`
/// the words to show or to log.
///
///     do {
///         try await application.call(NotesContract.export, text)
///     } catch StateUIError.notPerformed(_, let reason) {
///         said = reason
///     }
///
/// A `switch` over it keeps a `default`: a later version may name another reason.
public enum StateUIError: Error, CustomStringConvertible, Equatable {
    /// The host could not perform `act`, for the `reason` it gave - a view that has gone, no window to ask the user
    /// in, a page that is not there.
    case notPerformed(act: String, reason: String)

    /// The host answered `act` with `answered`, where its contract declares `declared` - usually a native library
    /// and a runtime built from different versions.
    case unreadableAnswer(act: String, answered: String, declared: String)

    /// An aim on no view: `.aim(_:)` written on none, an act called before the view rendered, or after it left.
    case aimOnNoView

    /// An aim on two views; an aim names one.
    case aimOnTwoViews

    /// A handle pinned on no view: `.control(_:)` written on none, an act called before its view was shown, or
    /// after it left or took another handle.
    case controlOnNoView

    /// A handle pinned on several views; a handle is for one control.
    case controlOnSeveralViews

    /// An act called through a handle pinned on a control that does not take it: `control`'s contract wears no
    /// contract declaring `act`. Nothing was sent.
    case notAnAct(act: String, control: String)

    /// A list asked to scroll to an item it does not hold.
    case noItem(String)

    /// Views wrote state while being built, render after render; the pending change was dropped to stop the loop.
    case writesWhileBuilding

    /// The reason, in words.
    public var description: String {
        switch self {
        case .notPerformed(_, let reason):
            reason
        case .unreadableAnswer(let act, let answered, let declared):
            "`\(act)` answered \(answered), and its contract declares \(declared)"
        case .aimOnNoView:
            "this aim is on no view - write .aim(...) on a view, and act while it stands"
        case .aimOnTwoViews:
            "this aim is on two views - an aim names ONE; declare one for each view"
        case .controlOnNoView:
            "this Control is pinned on no view - write .control(...) on a view, and act while it stands"
        case .controlOnSeveralViews:
            "this Control is pinned on several views - a handle is for ONE control; keep one for each"
        case .notAnAct(let act, let control):
            "`\(act)` is not an act of \(control), the control this Control is pinned on - a handle performs what "
                + "its control's contract declares"
        case .noItem(let item):
            "the list holds no item \(item) to scroll to"
        case .writesWhileBuilding:
            "A view writes state while it is being built - render after render ended with the tree dirty again. "
                + "A body reads state; a handler writes it. The pending change was dropped to stop the render loop."
        }
    }
}
