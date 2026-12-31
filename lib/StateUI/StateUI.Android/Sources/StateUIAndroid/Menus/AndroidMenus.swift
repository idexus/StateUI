// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A menu's entries - a bar's actions, a view's context menu - written into Android's own menu in one call,
/// `StateUIMenus.fill`; an item chosen comes back by its place, a bar's by its number.
/// Design: docs/design/platforms/android/menus.md
enum AndroidMenus {
    /// One entry: an item, a submenu and its entries, or a line between groups.
    indirect enum Entry: Equatable {
        case item(Item)
        case menu(String, isEnabled: Bool, [Entry])
        case separator
    }

    /// An item: its words and picture, whether it can be chosen, whether it cannot be undone, whether it stands
    /// checked or not, whether it is a row of a picker's group, checked as one with its group, the shortcut it shows, whether it stands on the bar beside the title rather than in a menu,
    /// whether it shows its words there beside its picture, and the bar's group it stands in.
    struct Item: Equatable {
        var text: String
        var picture: HostPicture?
        var isEnabled = true
        var isDestructive = false
        var isOn: Bool?
        var isRow = false
        var shortcut: KeyboardShortcut?
        var onBar = false
        var withText = false
        var group = 0
        /// Whether it is words nobody chooses (`ToolbarLabel`), a label where it stands on the bar.
        var isLabel = false
        /// The entries of the menu it opens where it stands as one - a bar's button whose click opens its menu, or
        /// one behind the overflow; nil for an item that acts.
        var entries: [Entry]?
    }

    /// What an item chosen from a menu answers: its entry's element, and the row of a picker's group it shows, where
    /// it is one.
    struct Choice {
        let element: MountedElement
        var row: MenuOption?

        /// Whose choice it is, however the menu is written since.
        @MainActor var target: Target { Target(mount: element.mount, option: row?.number) }

        /// Tells the element the user chose its item (`MountedElement.chosen`), or its row.
        @MainActor func choose() {
            if let row { element.android.choose(row) } else { element.android.choose() }
        }
    }

    /// What an item of a bar's menu is chosen for: its element, and of a picker's row the number of its value.
    struct Target: Hashable {
        let mount: UInt64
        let option: Int?
    }

    /// Writes `entries` into `menu`, an item chosen reported to `view` by its place among the items.
    @MainActor
    static func fill(_ menu: jobject, view: AndroidView, _ entries: [Entry]) {
        encoded(entries) { kinds, texts, pictures in
            Java.callStatic(
                JavaAPI.menus, JavaAPI.fillMenu, .object(AndroidRuntime.context), .object(menu),
                .long(view.number), .object(kinds), .object(texts), .object(pictures), .int(0), .object(nil))
        }
    }

    /// Hands `write` the entries as `StateUIMenus` reads them - each one's kind and flags, and each item's
    /// and submenu's words and picture, the pictures none where no entry has one - for one call.
    @MainActor
    static func encoded(_ entries: [Entry], _ write: (_ kinds: jobject?, _ texts: jobject?, _ pictures: jobject?) -> Void) {
        var kinds: [Int32] = []
        var texts: [String] = []
        var pictures: [HostPicture?] = []
        encode(entries, kinds: &kinds, texts: &texts, pictures: &pictures)

        Java.frame {
            let bitmaps = pictures.map { $0.flatMap(AndroidPictures.bitmap) }
            let words = Java.strings(texts)
            let images = bitmaps.contains { $0 != nil } ? Java.array(of: JavaAPI.bitmap, bitmaps.map { $0?.reference }) : nil
            withExtendedLifetime(bitmaps) { write(Java.ints(kinds), words, images) }
        }
    }

    /// Each entry as `StateUIMenus` reads it: an int of its kind and flags, and a text and picture for each
    /// item and submenu.
    private static func encode(
        _ entries: [Entry], kinds: inout [Int32], texts: inout [String], pictures: inout [HostPicture?]
    ) {
        for entry in entries {
            switch entry {
            case .item(let item):
                let marks = (item.isEnabled ? 0 : disabled) | (item.isDestructive ? destructive : 0)
                    | (item.onBar ? onBar : 0) | (item.withText ? withText : 0) | (item.isLabel ? label : 0)
                guard let inner = item.entries else {
                    kinds.append(
                        marks | (item.isOn != nil ? checkable : 0) | (item.isOn == true ? checked : 0)
                            | (item.isRow ? exclusive : 0) | (item.shortcut.map(shown) ?? 0))
                    texts.append(item.text)
                    pictures.append(item.picture)
                    continue
                }
                // An item opening a menu is a submenu counted among the items, standing where the item does.
                kinds.append(menu | counted | marks)
                texts.append(item.text)
                pictures.append(item.picture)
                encode(inner, kinds: &kinds, texts: &texts, pictures: &pictures)
                kinds.append(end)
            case .menu(let text, let isEnabled, let inner):
                kinds.append(menu | (isEnabled ? 0 : disabled))
                texts.append(text)
                pictures.append(nil)
                encode(inner, kinds: &kinds, texts: &texts, pictures: &pictures)
                kinds.append(end)
            case .separator:
                kinds.append(separator)
            }
        }
    }

    /// A shortcut as an item's entry carries it: the character its key writes in the upper half, and the
    /// modifiers held with it; none for a key writing no character, which Android's menu shows none of.
    private static func shown(_ shortcut: KeyboardShortcut) -> Int32 {
        guard let scalar = shortcut.key.character?.unicodeScalars.first?.value, scalar <= 0x7FFF else { return 0 }
        return Int32(scalar) << 16 | (shortcut.modifiers.contains(.primary) ? control : 0)
            | (shortcut.modifiers.contains(.shift) ? shift : 0) | (shortcut.modifiers.contains(.alt) ? alt : 0)
    }

    private static let menu = AndroidMenuEntryKind.menu.rawValue, end = AndroidMenuEntryKind.end.rawValue
    private static let separator = AndroidMenuEntryKind.separator.rawValue
    private static let disabled = AndroidMenuMark.disabled.rawValue, destructive = AndroidMenuMark.destructive.rawValue
    private static let onBar = AndroidMenuMark.onBar.rawValue, withText = AndroidMenuMark.withText.rawValue
    private static let checkable = AndroidMenuMark.checkable.rawValue, checked = AndroidMenuMark.checked.rawValue
    private static let counted = AndroidMenuMark.counted.rawValue, label = AndroidMenuMark.label.rawValue
    private static let exclusive = AndroidMenuMark.exclusive.rawValue
    private static let control = AndroidMenuModifier.control.rawValue, shift = AndroidMenuModifier.shift.rawValue
    private static let alt = AndroidMenuModifier.alt.rawValue
}
