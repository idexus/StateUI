// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK

typealias GTKWidget = UnsafeMutablePointer<GtkWidget>

/// The casts GTK's macros make in C.
/// Design: docs/design/platforms/gtk/c-api.md#casts
extension UnsafeMutablePointer {
    /// The same object as another of its classes.
    func of<Other>(_: Other.Type = Other.self) -> UnsafeMutablePointer<Other> {
        UnsafeMutablePointer<Other>(OpaquePointer(self))
    }

    /// The same object as a final class GTK keeps opaque.
    var opaque: OpaquePointer { OpaquePointer(self) }
}

/// A signal's handler, handed the number of the view it belongs to.
typealias GTKSignalHandler = @convention(c) (UnsafeMutableRawPointer?, gpointer?) -> Void

/// A signal's handler handed one argument by address - a changed property's description, a gesture's sequence of
/// events - and the number of the view it belongs to.
typealias GTKArgumentHandler = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, gpointer?) -> Void

/// GtkTextBuffer's mark-set passes the new location and the moved mark.
typealias GTKMarkHandler = @convention(c) (
    UnsafeMutableRawPointer?, UnsafeMutablePointer<GtkTextIter>?, UnsafeMutableRawPointer?, gpointer?
) -> Void

/// An application's `open`: the files - the links - it is asked to open, how many, and a hint.
typealias GTKOpenHandler = @convention(c) (
    UnsafeMutableRawPointer?, UnsafeMutablePointer<OpaquePointer?>?, Int32, UnsafePointer<CChar>?, gpointer?
) -> Void

/// A press's handler: its place in a quick run, and where it is in the widget.
typealias GTKPressHandler = @convention(c) (UnsafeMutableRawPointer?, Int32, Double, Double, gpointer?) -> Void

/// A handler handed a point, or how far a drag has come.
typealias GTKPointHandler = @convention(c) (UnsafeMutableRawPointer?, Double, Double, gpointer?) -> Void

/// A handler handed one number: a pinch's scale.
typealias GTKScaleHandler = @convention(c) (UnsafeMutableRawPointer?, Double, gpointer?) -> Void

/// A spin button's reading of its words: it writes the number they say, and answers whether it read them.
typealias GTKInputHandler = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutablePointer<Double>?, gpointer?) -> Int32

/// A text buffer's insertion's handler: where the words go in, the words, and their length in bytes.
typealias GTKInsertHandler = @convention(c) (
    UnsafeMutableRawPointer?, UnsafeMutablePointer<GtkTextIter>?, UnsafePointer<CChar>?, Int32, gpointer?) -> Void

/// A signal handing words going into an editable - their bytes, their count of bytes - and where they go.
typealias GTKEditableInsertHandler = @convention(c) (
    UnsafeMutableRawPointer?, UnsafePointer<CChar>?, Int32, UnsafeMutablePointer<Int32>?, gpointer?) -> Void

/// A signal naming a place in a list: a list view's item activated.
typealias GTKPositionHandler = @convention(c) (UnsafeMutableRawPointer?, UInt32, gpointer?) -> Void

/// A signal naming a run of places in a list: a selection model's changed selection.
typealias GTKRangeHandler = @convention(c) (UnsafeMutableRawPointer?, UInt32, UInt32, gpointer?) -> Void

/// A signal naming a size: a surface laid out at its width and height.
typealias GTKSizeHandler = @convention(c) (UnsafeMutableRawPointer?, Int32, Int32, gpointer?) -> Void

/// A signal whose handler answers whether it took what the signal asks: a window's request to close.
typealias GTKAnswerHandler = @convention(c) (UnsafeMutableRawPointer?, gpointer?) -> gboolean

/// A key controller's key: its key value, its hardware code and the modifiers held; whether the handler took it.
typealias GTKKeyHandler = @convention(c) (UnsafeMutableRawPointer?, guint, guint, guint, gpointer?) -> gboolean

/// A scroll controller's step: how far across and down; whether the handler took it.
typealias GTKScrollHandler = @convention(c) (UnsafeMutableRawPointer?, Double, Double, gpointer?) -> gboolean

/// Connects `handler` to `signal` of `instance`, handing it `number`; the handler answers whether it took it.
@discardableResult
func connectAnswering(
    _ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKAnswerHandler
) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

/// Connects `handler` to `signal` of `instance`, handing it `number`.
/// Design: docs/design/platforms/gtk/c-api.md#signals
@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKSignalHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKArgumentHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKOpenHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

func connectSelectionMark(_ instance: UnsafeMutableRawPointer, number: Int64, _ handler: GTKMarkHandler) {
    _ = connect(instance, "mark-set", number, unsafeBitCast(handler, to: GCallback.self))
}

/// Connects `handler` to the change notice of `instance`'s `property`, handing it `number`.
@discardableResult
func connectNotify(_ instance: UnsafeMutableRawPointer, _ property: String, number: Int64, _ handler: GTKArgumentHandler) -> gulong {
    connect(instance, "notify::" + property, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKPressHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKPointHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKScaleHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKInputHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKInsertHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(
    _ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKEditableInsertHandler
) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKPositionHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKRangeHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKSizeHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

@discardableResult
func connectSignal(_ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKKeyHandler) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

/// Connects `handler` to `signal` of `instance`, handing it `number`; the handler answers whether it took the step.
@discardableResult
func connectAnswering(
    _ instance: UnsafeMutableRawPointer, _ signal: String, number: Int64, _ handler: GTKScrollHandler
) -> gulong {
    connect(instance, signal, number, unsafeBitCast(handler, to: GCallback.self))
}

private func connect(_ instance: UnsafeMutableRawPointer, _ signal: String, _ number: Int64, _ callback: GCallback) -> gulong {
    g_signal_connect_data(instance, signal, callback, UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
}

/// `words` as a list of C strings ending in NULL, for as long as `body` runs.
func withCStrings<Result>(
    _ words: some Collection<String>, _ body: (UnsafePointer<UnsafePointer<CChar>?>) -> Result
) -> Result {
    let copies = words.map { strdup($0) }
    defer { copies.forEach { free($0) } }
    let pointers = copies.map { UnsafePointer($0) } + [nil]
    return pointers.withUnsafeBufferPointer { body($0.baseAddress!) }
}

/// The view number a signal's data carries.
func viewNumber(_ data: gpointer?) -> Int64 {
    Int64(Int(bitPattern: data))
}
