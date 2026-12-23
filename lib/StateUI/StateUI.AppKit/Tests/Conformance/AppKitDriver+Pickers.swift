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
    static func faces(of picker: any AppKitChoosing) -> [(words: String, picture: NSImage?)] {
        switch picker {
        case let menu as AppKitPickerView:
            let button = menu.presentedControl as! NSPopUpButton
            return button.itemArray.map {
                (button.imagePosition == .imageOnly ? "" : $0.title, button.imagePosition == .noImage ? nil : $0.image)
            }
        case let segments as AppKitSegmentedPickerView:
            return (0..<segments.segmentCount).map { (segments.label(forSegment: $0) ?? "", segments.image(forSegment: $0)) }
        case let radios as AppKitRadioPickerView:
            return radios.arrangedSubviews.compactMap { $0 as? NSButton }.map { button in
                let face = button.attributedTitle
                var picture: NSImage?
                face.enumerateAttribute(.attachment, in: NSRange(location: 0, length: face.length)) { value, _, _ in
                    picture = picture ?? (value as? NSTextAttachment)?.image
                }
                return (face.string.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespaces), picture)
            }
        default:
            return []
        }
    }

    /// The pictures by the names they were asked for by, nothing for none.
    func pictures(_ images: [NSImage?]) -> MemberValue {
        .values(images.map { pictureName($0) ?? .nothing })
    }
}
#endif
