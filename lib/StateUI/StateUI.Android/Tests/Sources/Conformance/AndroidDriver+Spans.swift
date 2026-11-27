// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance

/// What the Android driver reads of a run of a text's words: the part of its text view's words the run stands
/// over (`TextRunPlace`) and the spans Android holds there.
/// Design: docs/design/platforms/android/conformance.md#what-the-driver-reads
extension AndroidDriver {
    func spanHolds(_ property: PropertyKey, on span: MountedElement) throws -> MemberValue? {
        guard let place = TextRunPlace(of: span), let view = (place.text.native as? AndroidElement)?.view as? AndroidTextView
        else { throw DriverCannot(reading: property, of: span) }
        let (start, end) = (Int32(place.range.lowerBound), Int32(place.range.upperBound))
        let reference = view.reference
        switch property {
        case .text:
            return Java.frame {
                Java.callStaticObject(Self.testSpans, Self.spanWords, .object(reference), .int(start), .int(end))
                    .map { .string(Java.text($0)) }
            }
        case .fontSize:
            return Double(Java.callStaticFloat(Self.testSpans, Self.spanPoints, .object(reference), .int(start)))
                .rounded().memberValue
        case .isFontAutoScalingEnabled:
            return try Self.scales(Java.callStaticInt(Self.testSpans, Self.spanScales, .object(reference), .int(start)))
        case .fontAttributes:
            let style = Java.callStaticInt(Self.testSpans, Self.spanStyle, .object(reference), .int(start))
            var attributes = FontAttributes(rawValue: style & 2)
            if Java.callStaticBool(Self.testSpans, Self.spanDigits, .object(reference), .int(start)) {
                attributes.insert(.monospacedDigits)
            }
            return attributes.memberValue
        case .fontWeight:
            let weight = Java.callStaticInt(Self.testSpans, Self.spanWeight, .object(reference), .int(start))
            return FontWeight(nearest: Double(weight)).memberValue
        case .textColor:
            let argb = Java.callStaticInt(Self.testSpans, Self.spanColor, .object(reference), .int(start))
            return Self.color(UInt32(bitPattern: argb)).memberValue
        case .textDecorations:
            let lines = Java.callStaticInt(Self.testSpans, Self.spanLines, .object(reference), .int(start))
            var decorations: TextDecorations = []
            if lines & 1 != 0 { decorations.insert(.underline) }
            if lines & 2 != 0 { decorations.insert(.strikethrough) }
            return decorations.memberValue
        case .background:
            let argb = UInt32(bitPattern: Java.callStaticInt(Self.testSpans, Self.spanBackground, .object(reference), .int(start)))
            return argb == 0 ? nil : Self.color(argb).memberValue
        case .fontFamily: throw DriverCannot("read a family", because: "Android's typeface keeps no family's name")
        default: throw DriverCannot(reading: property, of: span)
        }
    }

    static let testSpans = Java.findClass("stateui/android/test/TestSpans")
    static let spanWords = Java.staticMethod(testSpans, "words", "(Landroid/widget/TextView;II)Ljava/lang/String;")
    static let spanPoints = Java.staticMethod(testSpans, "points", "(Landroid/widget/TextView;I)F")
    static let spanColor = Java.staticMethod(testSpans, "color", "(Landroid/widget/TextView;I)I")
    static let spanStyle = Java.staticMethod(testSpans, "style", "(Landroid/widget/TextView;I)I")
    static let spanDigits = Java.staticMethod(testSpans, "digits", "(Landroid/widget/TextView;I)Z")
    static let spanWeight = Java.staticMethod(testSpans, "weight", "(Landroid/widget/TextView;I)I")
    static let spanScales = Java.staticMethod(testSpans, "scales", "(Landroid/widget/TextView;I)I")
    static let spanLines = Java.staticMethod(testSpans, "lines", "(Landroid/widget/TextView;I)I")
    static let spanBackground = Java.staticMethod(testSpans, "background", "(Landroid/widget/TextView;I)I")
}
