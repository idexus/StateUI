// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// What the UIKit driver reads of a run of a text's words: the part of its label's words the run stands over
/// (`TextRunPlace`), and the attributes UIKit draws there - the label's own font and color where the run has none.
/// Design: docs/design/platforms/uikit/conformance.md#what-the-driver-reads
extension UIKitDriver {
    func spanHolds(_ property: PropertyKey, on span: MountedElement) throws -> MemberValue? {
        guard let place = TextRunPlace(of: span), let label = (place.text.native as? UIKitElement)?.view as? UILabel,
              let words = label.attributedText, place.range.upperBound <= words.length
        else { throw DriverCannot(reading: property, of: span) }
        let range = NSRange(location: place.range.lowerBound, length: place.range.count)
        let attributes = range.length > 0 ? words.attributes(at: range.location, effectiveRange: nil) : [:]
        let font = attributes[.font] as? UIFont ?? label.font!
        switch property {
        case .text: return (words.string as NSString).substring(with: range).memberValue
        case .fontSize: return Double(font.pointSize).memberValue
        case .isFontAutoScalingEnabled:
            return try Self.scales(label) {
                let words = label.attributedText ?? NSAttributedString()
                guard range.upperBound <= words.length else { throw DriverCannot(reading: property, of: span) }
                return Double((words.attributes(at: range.location, effectiveRange: nil)[.font] as? UIFont ?? label.font!).pointSize)
            }.memberValue
        case .fontFamily: return Name(font.familyName).memberValue
        case .fontWeight: return FontWeight(uiKit: font.weight).memberValue
        case .fontAttributes: return Self.attributes(of: font).memberValue
        case .textColor: return Self.color(attributes[.foregroundColor] as? UIColor ?? label.textColor).memberValue
        case .background: return (attributes[.backgroundColor] as? UIColor).map { Self.color($0).memberValue }
        case .letterSpacing: return ((attributes[.kern] as? NSNumber)?.doubleValue ?? 0).memberValue
        case .textDecorations:
            var decorations: TextDecorations = []
            if (attributes[.underlineStyle] as? Int ?? 0) != 0 { decorations.insert(.underline) }
            if (attributes[.strikethroughStyle] as? Int ?? 0) != 0 { decorations.insert(.strikethrough) }
            return decorations.memberValue
        default: throw DriverCannot(reading: property, of: span)
        }
    }
}
