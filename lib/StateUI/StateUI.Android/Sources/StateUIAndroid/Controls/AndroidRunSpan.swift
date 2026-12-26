// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One part of what makes a run of a text's words differ from their label, as Android spans it over them.
/// Design: docs/design/platforms/android/controls.md#a-listings-spans
@MainActor
enum AndroidRunSpan: Equatable {
    case color(Int32)
    /// A size in pixels of the user's font scale, or in density-independent points where the run keeps out of it.
    case size(Int32, unscaled: Bool)
    case face(family: String?, weight: FontWeight?, italic: Bool)
    case italic
    case digits
    case background(Int32)
    case underline
    case strikethrough

    /// What `look` says beside a label whose size follows the user's font scale as `labelScales` says: `points` pixels
    /// a scaled point, the label's own size `labelPoints` where the run says none and scales otherwise. Android spaces
    /// the letters of a whole text alone.
    static func spans(of look: TextLook, labelScales: Bool, points: Double, labelPoints: Double) -> [AndroidRunSpan] {
        var spans: [AndroidRunSpan] = []
        if let argb = look.color.flatMap(AndroidView.argb) { spans.append(.color(argb)) }
        let scales = look.scales && labelScales
        let (ownSize, weight) = look.standing(roleSize: look.role?.androidSize, roleWeight: look.role?.androidWeight)
        if let size = ownSize ?? (scales == labelScales ? nil : labelPoints) {
            spans.append(.size(AndroidPixels.size(size, density: scales ? points : 1), unscaled: !scales))
        }
        let italic = look.attributes.contains(.italic)
        let family = AndroidTypeRamp.familyName(look)
        if family != nil || weight != nil { spans.append(.face(family: family, weight: weight, italic: italic)) }
        if weight == nil, italic { spans.append(.italic) }
        if look.attributes.contains(.monospacedDigits) { spans.append(.digits) }
        if let argb = look.background.flatMap(AndroidView.argb) { spans.append(.background(argb)) }
        if look.decorations.contains(.underline) { spans.append(.underline) }
        if look.decorations.contains(.strikethrough) { spans.append(.strikethrough) }
        return spans
    }

    /// Each span over the whole stretch of neighboring runs that share it, in the order the stretches end; runs of no
    /// words part none.
    static func shared(_ runs: [(length: Int32, spans: [AndroidRunSpan])]) -> [(span: AndroidRunSpan, range: Range<Int32>)] {
        var shared: [(span: AndroidRunSpan, range: Range<Int32>)] = []
        var open: [(span: AndroidRunSpan, start: Int32)] = []
        var place: Int32 = 0
        for run in runs where run.length > 0 {
            shared += open.filter { !run.spans.contains($0.span) }.map { ($0.span, $0.start..<place) }
            open.removeAll { !run.spans.contains($0.span) }
            open += run.spans.filter { span in !open.contains { $0.span == span } }.map { ($0, place) }
            place += run.length
        }
        return shared + open.map { ($0.span, $0.start..<place) }
    }

    /// The Java span; nil where Android has no typeface to give.
    func make() -> JavaObject? {
        switch self {
        case .color(let argb): Java.new(JavaAPI.foregroundSpan, JavaAPI.newForegroundSpan, .int(argb))
        case .size(let size, let unscaled): Java.new(JavaAPI.sizeSpan, JavaAPI.newSizeSpan, .int(size), .bool(unscaled))
        case .face(let family, let weight, let italic):
            AndroidTypeRamp.local(family: family, weight: weight, italic: italic).map {
                Java.new(JavaAPI.typefaceSpan, JavaAPI.newTypefaceSpan, .object($0))
            }
        case .italic: Java.new(JavaAPI.styleSpan, JavaAPI.newStyleSpan, .int(AndroidTypeRamp.italicStyle))
        case .digits: Java.new(JavaAPI.digitsSpan, JavaAPI.newDigitsSpan)
        case .background(let argb): Java.new(JavaAPI.backgroundSpan, JavaAPI.newBackgroundSpan, .int(argb))
        case .underline: Java.new(JavaAPI.underlineSpan, JavaAPI.newUnderlineSpan)
        case .strikethrough: Java.new(JavaAPI.strikethroughSpan, JavaAPI.newStrikethroughSpan)
        }
    }
}
