// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAppKit
@_spi(Host) import StateUIConformance

/// What a picker shows of its options, read off the control it is made as.
extension AppKitDriver {
    /// The words and the picture each option of `picker` shows: a menu's as its button shows it, chosen in turn, and any other
    /// form's as they stand.
    static func faces(of picker: any AppKitChoosing) -> [(words: String, picture: NSImage?, side: IconSide)] {
        switch picker {
        case let menu as AppKitPickerView:
            let button = menu.presentedControl as! NSPopUpButton
            let side = side(button.imagePosition)
            // The field shows the option selected; its list, every one's picture.
            return button.itemArray.map { (button.imagePosition == .imageOnly ? "" : $0.title, $0.image, side) }
        case let segments as AppKitSegmentedPickerView:
            return (0..<segments.segmentCount).map {
                (segments.label(forSegment: $0) ?? "", segments.image(forSegment: $0), .automatic)
            }
        case let radios as AppKitRadioPickerView:
            return radios.arrangedSubviews.compactMap { $0 as? NSButton }.map { read($0.attributedTitle) }
        default:
            return []
        }
    }

    /// The side a pop-up button's picture stands on.
    private static func side(_ position: NSControl.ImagePosition) -> IconSide {
        switch position {
        case .imageLeading, .imageLeft: .start
        case .imageTrailing, .imageRight: .end
        case .imageAbove: .top
        case .imageBelow: .bottom
        default: .automatic
        }
    }

    /// The words, the picture and the side it stands on that `face` says, a radio button's words with the picture among them.
    private static func read(_ face: NSAttributedString) -> (words: String, picture: NSImage?, side: IconSide) {
        var found: (picture: NSImage?, at: Int)?
        face.enumerateAttribute(.attachment, in: NSRange(location: 0, length: face.length)) { value, range, _ in
            if found == nil, let drawn = value as? NSTextAttachment { found = (drawn.image, range.location) }
        }
        let words = face.string.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let found, !words.isEmpty else { return (words, found?.picture, .automatic) }
        let beside = !face.string.contains("\n")
        return (words, found.picture, beside ? (found.at == 0 ? .start : .end) : (found.at == 0 ? .top : .bottom))
    }

    /// The pictures by the names they were asked for by, nothing for none.
    func pictures(_ images: [NSImage?]) -> MemberValue {
        .values(images.map { pictureName($0) ?? .nothing })
    }
}
#endif
