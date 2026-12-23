// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// What a picker shows of its options, read off the control it is made as.
extension UIKitDriver {
    /// The words and the picture each option of `picker` shows: a menu's as its button shows it, chosen in turn, and any other
    /// form's as they stand.
    static func faces(of picker: any UIKitChoosing) -> [(words: String, picture: UIImage?)] {
        switch picker {
        case let button as UIKitPickerView:
            let rows = button.menu?.children.compactMap { $0 as? UIAction } ?? []
            // The button shows the option selected; its list, every one's picture.
            return rows.map { (button.configuration?.title ?? "", button.configuration?.image == nil ? nil : $0.image) }
        case let segments as UIKitSegmentedPickerView:
            return (0..<segments.numberOfSegments).map { (segments.titleForSegment(at: $0) ?? "", segments.imageForSegment(at: $0)) }
        case let radios as UIKitRadioPickerView:
            return radios.arrangedSubviews.compactMap { $0 as? UIButton }.map { button in
                let face = button.configuration?.attributedTitle.map(NSAttributedString.init) ?? NSAttributedString()
                var picture: UIImage?
                face.enumerateAttribute(.attachment, in: NSRange(location: 0, length: face.length)) { value, _, _ in
                    picture = picture ?? (value as? NSTextAttachment)?.image
                }
                let words = face.string.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespaces)
                return (words, picture)
            }
        case let bar as UIKitTabBarPickerView:
            return (bar.items ?? []).map { ($0.title ?? "", $0.image) }
        default:
            return []
        }
    }

    /// The pictures by the names they were asked for by, nothing for none.
    static func pictures(_ images: [UIImage?]) -> MemberValue {
        .values(images.map { image in image?.accessibilityIdentifier.map(MemberValue.string) ?? .nothing })
    }
}
