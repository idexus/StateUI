// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A toggle as a button that stays pressed while it is on - its form on a toolbar: an `android.widget.ToggleButton`,
/// its words its own both ways, where Android's would say its own "on" and "off", and the picture of its state
/// beside them or alone, as a button stands one.
/// Design: docs/design/platforms/android/controls.md#a-toggle-buttons-words
@MainActor
final class AndroidToggleButtonView: AndroidToggleView {
    init() {
        super.init(form: .button) { _ in Java.new(JavaAPI.toggleButton, JavaAPI.newToggleButton, .object(AndroidRuntime.context)) }
    }

    /// The picture it shows, as it holds it.
    private var picture: (source: HostPicture, held: AndroidPictures.Held)?

    /// Whether it shows a picture now.
    var showsPictureForTesting: Bool { picture != nil }

    /// The picture it shows now, as the tree named it.
    var pictureForTesting: HostPicture? { picture?.source }

    /// Its words as they show, the button's on and off alike - a toggle button shows its own otherwise.
    override func show(_ text: String) {
        let string = Java.string(text)
        Java.call(reference, JavaAPI.setTextOn, .object(string))
        Java.call(reference, JavaAPI.setTextOff, .object(string))
        Java.release(local: string)
        super.show(text)
        // Beside its words or alone in the middle: the words decide where it stands.
        if let picture { place(picture.held, source: picture.source) }
    }

    /// The picture of the state it stands in, at its own size: beside its words, or alone in the middle.
    override func show(picture source: HostPicture?) {
        if let picture { AndroidPictures.letGo(picture.held) }
        picture = source.flatMap { source in AndroidPictures.take(source, sample: 1).map { (source, $0) } }
        place(picture?.held, source: source)
    }

    private func place(_ held: AndroidPictures.Held?, source: HostPicture?) {
        let size = source.flatMap(AndroidPictures.size(of:)) ?? (width: 0, height: 0)
        withExtendedLifetime(held) {
            Java.callStatic(
                JavaAPI.views, JavaAPI.setIcon, .object(reference), .object(held?.bitmap.reference), .int(0), .int(-1),
                .int(size.width), .int(size.height), .int(0), .int(0), .object(nil), .bool(false), .int(0), .int(0),
                .int(0), .int(0))
        }
    }

    override func detach() {
        if let picture { AndroidPictures.letGo(picture.held) }
        picture = nil
        super.detach()
    }
}
