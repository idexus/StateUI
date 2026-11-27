// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A Slider: an `android.widget.SeekBar` over the range, in `steps` whole steps.
/// Design: docs/design/platforms/android/controls.md#a-slider-in-steps
@MainActor
final class AndroidSliderView: AndroidView {
    /// The view's click is its own - its thumb's - which a press on it leaves be.
    override var ownsClick: Bool { true }

    /// The SeekBar's whole steps across the range.
    static let steps: Int32 = 10_000

    /// What the slider does when the user moves its thumb, handed the value it stands at.
    var onValueChanged: ((Double) -> Void)?

    /// What the slider does when the user takes its thumb, and lets it go.
    var onPressed: (() -> Void)?
    var onReleased: (() -> Void)?

    /// The range's ends, the lower first.
    private(set) var minimum = 0.0
    private(set) var maximum = 1.0

    private var madeTints: (progress: JavaObject?, thumb: JavaObject?)?

    init() {
        super.init { _ in Java.new(JavaAPI.seekBar, JavaAPI.newSeekBar, .object(AndroidRenderer.context)) }
        Java.call(reference, JavaAPI.setMax, .int(Self.steps))
        // An arrow key moves a hundredth of the range, as on every host; set after the steps, which reset it.
        let key = RangeArithmetic.sliderSteps(lower: 0, upper: Double(Self.steps)).key
        Java.call(reference, JavaAPI.setKeyProgressIncrement, .int(Int32(key.rounded())))
        listen(JavaAPI.setOnSeekBarChangeListener)
    }

    /// The value the tree last wrote, kept inside the range: the SeekBar holds the step nearest to it.
    private var written: Double?

    /// The value the thumb stands at: the tree's own number while the SeekBar still stands at its step, else the
    /// value of the step the user's hand left it at.
    var value: Double {
        let progress = Java.callInt(reference, JavaAPI.getProgress)
        if let written, self.progress(of: written) == progress { return written }
        return value(at: progress)
    }

    /// The value of the step `progress`.
    func value(at progress: Int32) -> Double {
        minimum + Double(progress) / Double(Self.steps) * (maximum - minimum)
    }

    /// The range, then the value, kept inside the range.
    func apply(value: Double, minimum: Double, maximum: Double) {
        (self.minimum, self.maximum) = RangeArithmetic.range(minimum, maximum)

        let clamped = RangeArithmetic.clamped(value, lower: self.minimum, upper: self.maximum)
        written = clamped
        let progress = progress(of: clamped)
        if progress != Java.callInt(reference, JavaAPI.getProgress) {
            Java.call(reference, JavaAPI.setProgress, .int(progress), .bool(false))
        }
    }

    /// The step nearest to `value`, a value inside the range.
    private func progress(of value: Double) -> Int32 {
        let span = maximum - minimum
        let share = span > 0 ? RangeArithmetic.share((value - minimum) / span) : 0
        return Int32((share * Double(Self.steps)).rounded())
    }

    /// The color of the track's filled part and the thumb; nil puts back the platform's.
    func setTint(_ color: MemberValue?) {
        let made = madeTints ?? (
            Java.callObject(reference, JavaAPI.getProgressTintList).map(JavaObject.init),
            Java.callObject(reference, JavaAPI.getThumbTintList).map(JavaObject.init))
        madeTints = made

        guard let argb = color.flatMap(Self.argb) else {
            Java.call(reference, JavaAPI.setProgressTintList, .object(made.progress?.reference))
            Java.call(reference, JavaAPI.setThumbTintList, .object(made.thumb?.reference))
            return
        }

        let tint = Java.callStaticObject(JavaAPI.colorStateList, JavaAPI.colorStateListOf, .int(argb))
        Java.call(reference, JavaAPI.setProgressTintList, .object(tint))
        Java.call(reference, JavaAPI.setThumbTintList, .object(tint))
        Java.release(local: tint)
    }

    override func detach() {
        super.detach()
        onValueChanged = nil
        onPressed = nil
        onReleased = nil
    }
}
