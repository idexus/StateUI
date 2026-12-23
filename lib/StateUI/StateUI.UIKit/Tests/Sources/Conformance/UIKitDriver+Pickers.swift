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
    static func faces(of picker: any UIKitChoosing) -> [(words: String, picture: UIImage?, side: IconSide)] {
        switch picker {
        case let button as UIKitPickerView:
            let rows = button.menu?.children.compactMap { $0 as? UIAction } ?? []
            // The button shows the option selected; its list, every one's picture.
            let side = side(button.configuration?.imagePlacement)
            return rows.map { (button.configuration?.title ?? "", button.configuration?.image == nil ? nil : $0.image, side) }
        case let segments as UIKitSegmentedPickerView:
            return (0..<segments.numberOfSegments).map {
                (segments.titleForSegment(at: $0) ?? "", segments.imageForSegment(at: $0), .automatic)
            }
        case let radios as UIKitRadioPickerView:
            return radios.arrangedSubviews.compactMap { $0 as? UIButton }.map {
                read($0.configuration?.attributedTitle.map(NSAttributedString.init) ?? NSAttributedString())
            }
        case let bar as UIKitTabBarPickerView:
            return (bar.items ?? []).map { ($0.title ?? "", $0.image, .automatic) }
        default:
            return []
        }
    }

    /// The side a button's picture stands on, as its configuration places it.
    private static func side(_ placement: NSDirectionalRectEdge?) -> IconSide {
        switch placement {
        case .leading: .start
        case .trailing: .end
        case .top: .top
        case .bottom: .bottom
        default: .automatic
        }
    }

    /// The words, the picture and the side it stands on that `face` says, a radio button's words with the picture among them.
    private static func read(_ face: NSAttributedString) -> (words: String, picture: UIImage?, side: IconSide) {
        var found: (picture: UIImage?, at: Int)?
        face.enumerateAttribute(.attachment, in: NSRange(location: 0, length: face.length)) { value, range, _ in
            if found == nil, let drawn = value as? NSTextAttachment { found = (drawn.image, range.location) }
        }
        let words = face.string.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let found, !words.isEmpty else { return (words, found?.picture, .automatic) }
        let beside = !face.string.contains("\n")
        return (words, found.picture, beside ? (found.at == 0 ? .start : .end) : (found.at == 0 ? .top : .bottom))
    }

    /// The pictures by the names they were asked for by, nothing for none.
    static func pictures(_ images: [UIImage?]) -> MemberValue {
        .values(images.map { image in image?.accessibilityIdentifier.map(MemberValue.string) ?? .nothing })
    }
}
