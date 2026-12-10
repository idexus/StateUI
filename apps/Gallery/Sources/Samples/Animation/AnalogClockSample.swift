import StateUI

/// A driven rotation, moved to real time by a plain Swift loop.
@MainActor
struct AnalogClockSample: SampleContent, ExampleContent {
    // listing: AnalogClockSample
    @Environment(\.application) private var application
    @State private var ticking = false

    /// Whether the first reading of this visit has SET the clock. Traveling
    /// there from where the hands stand - noon, on the first visit - would
    /// sweep them round in a blur.
    @State private var started = false

    /// Which visit to this page the running loop belongs to. The page leaving
    /// ends its loop: its sleep throws. `visit` tells an earlier loop on a
    /// covered copy of this page that a newer visit took over.
    @State private var visit = 0

    /// The angle each hand is GOING to. Each hand's rotation is DRIVEN by
    /// this state, so the host turns the hand on its own frames and a tick
    /// costs no render at all.
    ///
    /// It only ever grows - a movement to 0 from 354 would turn the long way
    /// back - and each tick's target is this angle plus the FORWARD distance
    /// to where the time says the hand should point, so a wrap and the
    /// catch-up after a late tick are the same short movement.
    @State private var sAngle = 0.0
    @State private var mAngle = 0.0
    @State private var hAngle = 0.0

    /// Where each mark sits and how it is shaped: a bar on the quarters, a
    /// dot on the other hours, at radius 94 from the center. Written out
    /// because they are layout, not drawing - each is a small box pushed off
    /// center by margins, with no rotation anywhere.
    static let marks: [(x: Double, y: Double, wide: Double, tall: Double)] = [
        (0, -94, 4, 14), (47, -81.4, 5, 5), (81.4, -47, 5, 5),
        (94, 0, 14, 4), (81.4, 47, 5, 5), (47, 81.4, 5, 5),
        (0, 94, 4, 14), (-47, 81.4, 5, 5), (-81.4, 47, 5, 5),
        (-94, 0, 14, 4), (-81.4, -47, 5, 5), (-47, -81.4, 5, 5),
    ]
    // listing: end

    static let id = "analogClock"
    static let title = "Analog clock"
    static let summary = "Real time on ticking hands, from a plain Swift loop."

    // listing: AnalogClockSample
    var body: some View {
        Grid {
            // The hands are driven, and nothing here reads them: this stays
            // at one build while the clock runs.
            DebugInfoLabel()

            ZStack().style(.card)
                .background(Palette.accentWash)
                .stroke(Palette.accent)
                .lineWidth(3)
                .shape(.roundedRectangle(110))
                .width(220)
                .height(220)
                .horizontalAlignment(.center)
                .verticalAlignment(.center)

            // The marks are laid out, not rotated: a quarter gets a bar,
            // the other hours a dot, each pushed off center by margins -
            // margin(2x, 2y, 0, 0) shifts a centered view by (x, y).
            ForEach(Array(Self.marks.enumerated()), id: \.offset) { pair in
                let (x, y, wide, tall) = pair.element
                return Rectangle()
                    .fill(Palette.accent)
                    .cornerRadius(min(wide, tall) / 2)
                    .opacity(wide == tall ? 0.5 : 1)
                    .width(wide)
                    .height(tall)
                    .margin(start: 2 * x, top: 2 * y, end: 0, bottom: 0)
                    .horizontalAlignment(.center)
                    .verticalAlignment(.center)
            }

            hand($hAngle, length: 56, width: 6, color: Palette.text)
            hand($mAngle, length: 84, width: 4, color: Palette.text)
            hand($sAngle, length: 96, width: 2, color: Palette.brand)

            ZStack().style(.card)
                .background(Palette.brand)
                .stroke(.transparent)
                .shape(.roundedRectangle(6))
                .width(12)
                .height(12)
                .horizontalAlignment(.center)
                .verticalAlignment(.center)
        }
        .horizontalAlignment(.fill)
        .onCreated {
            // The page leaving ends its loop: its sleep throws. `visit` tells
            // an earlier loop on a covered copy of this page that a newer
            // visit took over. The hands come back at the angles the state
            // kept, and the first reading below ASSIGNS the time rather than
            // flying through everything that passed while the page was away.
            visit += 1
            let mine = visit
            ticking = true
            started = false

            while ticking && visit == mine {
                let lap = ContinuousClock.now
                let time = try await application.clock.now()

                // Where each hand should POINT, within one turn.
                let second = Double(time.second) * 6
                let minute = Double(time.minute) * 6 + Double(time.second) * 0.1
                let hours = Double(time.hour % 12) * 30
                let minutesPast = Double(time.minute) * 0.5
                let secondsPast = Double(time.second) / 120
                let hour = hours + minutesPast + secondsPast

                if started {
                    // Advance by the forward distance only, so a wrap never
                    // spins back and a late tick catches up in one movement.
                    // The STATE is where the last movement was going, which
                    // is where the hand belongs now, so the arithmetic starts
                    // from it - never from where the host shows the hand,
                    // which is wherever it had got to when this reading came
                    // in. All three start as they are sent, and are awaited
                    // after; each is short, because the movement IS the tick.
                    let atSecond = sAngle
                    let atMinute = mAngle
                    let atHour = hAngle

                    let toSecond = atSecond + (second - atSecond).forwardTurn
                    let toMinute = atMinute + (minute - atMinute).forwardTurn
                    let toHour = atHour + (hour - atHour).forwardTurn

                    let s = try $sAngle.motionChannel?.move(to: toSecond, .eased(.milliseconds(260), curve: .backOut))
                    let m = try $mAngle.motionChannel?.move(to: toMinute, .eased(.milliseconds(300)))
                    let h = try $hAngle.motionChannel?.move(to: toHour, .eased(.milliseconds(300)))
                    try await s?.result()
                    try await m?.result()
                    try await h?.result()
                } else {
                    // The first reading SETS the hands: `.none` puts each where
                    // it is and going nowhere, so nothing travels and nothing
                    // is awaited.
                    started = true
                    try $sAngle.motionChannel?.move(to: second, .none)
                    try $mAngle.motionChannel?.move(to: minute, .none)
                    try $hAngle.motionChannel?.move(to: hour, .none)
                }

                // Sleep to the NEXT whole second, not for a fixed while: the
                // reading said how far into this one it was, the lap clock
                // says what the movements used, and the difference is what
                // keeps every tick landing just past the boundary.
                let used = lap.duration(to: .now)
                let wait = .milliseconds(1000 - time.millisecond) - used

                if wait > .milliseconds(20) {
                    try await Task.sleep(for: wait)
                }
            }
        }
        .onDestroying {
            ticking = false
        }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("The time comes from the platform - `application.clock.now()` - and the wait is "
                + "plain `Task.sleep`, which resumes on time on every platform. Every tick "
                + "sleeps to the NEXT whole second rather than for a fixed while - the "
                + "reading carries milliseconds, so each tick lands just past a "
                + "boundary instead of drifting across one.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Each hand is a box whose bottom sits at the face's center - "
                + "the bottom margin equals its length, so centering the margin "
                + "box puts the foot on the middle - and pivotY(1) makes that "
                + "foot the pivot.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A hand's rotation is DRIVEN - .rotation($sAngle) over a state "
                + "the host moves - so a tick is that state being sent somewhere "
                + "and the hand turns there on the display's own frames, with "
                + "nothing described in between. sAngle answers where "
                + "the hand is GOING, which is what the next tick's arithmetic "
                + "wants - it adds the FORWARD distance to the time, so the "
                + "angles only grow and the hands never spin back.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Leaving this page stops the loop, and coming back starts a "
                + "fresh one. The hands are drawn wherever the angles were left, "
                + "because the angles are state, and the first reading ASSIGNS "
                + "the time instead of flying to it - each hand is put there through "
                + "its channel with `.none`, the state to match, so nothing travels - and "
                + "the clock is right at once, with no winding through what "
                + "passed.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }

    // listing: AnalogClockSample
    /// One hand: bottom at the face's center, rotating about that bottom.
    /// The bottom margin equals the length, so centering the margin box puts
    /// the hand's foot exactly on the middle - plain layout, no transforms.
    /// `.rotation(angle)` DRIVES the rotation from the state handed in, which
    /// is what makes a movement on that state turn this hand - on the host's
    /// own frames, with nothing described in between.
    private func hand(
        _ angle: Binding<Double>,
        length: Double, width: Double, color: Color
    ) -> some View {
        Rectangle()
            .fill(color)
            .rotation(angle)
            .width(width)
            .height(length)
            .margin(start: 0, top: 0, end: 0, bottom: length)
            .pivotY(1)
            .horizontalAlignment(.center)
            .verticalAlignment(.center)
    }
    // listing: end
}

// listing: AnalogClockSample
/// The forward distance to an angle within one turn, 0 up to but not 360.
///
/// What lets a hand's angle only ever grow: the minute hand at 354 asked to
/// show 0 steps +6, never -354. On the difference between two angles in
/// degrees.
extension Double {
    var forwardTurn: Double {
        let step = truncatingRemainder(dividingBy: 360)
        return step >= 0 ? step : step + 360
    }
}
// listing: end
