// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One entry of a menu as every host walks it - an item, a separator, a submenu holding entries of its own, or a
/// picker's group of options and one row of it - with its caption, its picture, whether it can be chosen, whether it destroys something and its identifier; the host
/// turns the walk into its toolkit's menu.
/// Design: docs/design/host/pages.md#menus
@_spi(Host) @MainActor public struct MenuEntry {
    /// What an entry is.
    public enum Kind: Equatable, Sendable {
        /// An item the user chooses.
        case item

        /// A line between items.
        case separator

        /// A submenu, holding entries of its own.
        case submenu

        /// A picker's options standing in the menu as one group, its rows its entries; the user chooses one.
        case choices

        /// One row of a picker's group, which selects the option it shows.
        case option(MenuOption)

        /// Words heading the section they start; nobody chooses them.
        case heading
    }

    /// What the entry is.
    public let kind: Kind

    /// The element: an item's, which hears it chosen, a submenu's, or a picker's - its group's and each row's; nil for a
    /// separator.
    public let element: MountedElement?

    /// The caption; empty for a separator.
    public let title: String

    /// The picture shown with the caption, where one is said.
    public let icon: HostPicture?

    /// Whether the user can choose it.
    public let isEnabled: Bool

    /// Whether choosing it destroys something, which the platform marks.
    public let isDestructive: Bool

    /// The identifier a test and assistive technology find it by, where one is said.
    public let identifier: String?

    /// Whether an item stands checked, or not; nil for one standing neither way, which shows no mark.
    public let isOn: Bool?

    /// The shortcut an item states, shown beside its words; nil for none, and for a submenu or a line.
    /// Design: docs/design/types/keyboard.md#on-each-platform
    public let keyboardShortcut: KeyboardShortcut?

    /// A submenu's entries, in order.
    public let entries: [MenuEntry]

    /// What the entry does to the field holding the keyboard, where it is one an Edit menu keeps itself; nil for an
    /// entry of the tree's.
    public let edit: EditCommand?

    /// Everything an entry shows and the element it answers, holding no element: a host builds a menu it cannot
    /// change in place again where what its entries say differs.
    public struct Said: Equatable, Sendable {
        let kind: Kind
        let mount: UInt64?
        let title: String
        let icon: HostPicture?
        let isEnabled: Bool
        let isDestructive: Bool
        let identifier: String?
        let isOn: Bool?
        let keyboardShortcut: KeyboardShortcut?
        let entries: [Said]
        let edit: EditCommand?
    }

    /// What the entry says, its submenu's entries with it.
    public var said: Said {
        Said(
            kind: kind, mount: element?.mount, title: title, icon: icon, isEnabled: isEnabled,
            isDestructive: isDestructive, identifier: identifier, isOn: isOn, keyboardShortcut: keyboardShortcut,
            entries: entries.map(\.said), edit: edit)
    }

    /// The elements this entry and those inside it answer, gathered into `held`.
    func collect(into held: inout Set<ObjectIdentifier>) {
        if let element { held.insert(ObjectIdentifier(element)) }
        for entry in entries { entry.collect(into: &held) }
    }

    /// The platform's menu this one joins, where its `.id` is a `StandardMenu`.
    public var standard: StandardMenu? {
        guard case .standard(let standard) = element?.menuKey else { return nil }
        return standard
    }

    /// The entries `container` holds - a menu, a context menu, a submenu - in order; what is none of them is none.
    public static func entries(of container: MountedElement) -> [MenuEntry] {
        sectioned(container.children.compactMap { entry in
            switch entry.type {
            case .menuItem, .menuToggle: MenuEntry(entry, kind: .item, entries: [])
            case .menuSeparator: .separator
            case .menu: MenuEntry(entry, kind: .submenu, entries: entries(of: entry))
            // A picker of no options stands as nothing: no group, no line around it.
            case .menuPicker: rows(of: entry).isEmpty ? nil : MenuEntry(entry, kind: .choices, entries: rows(of: entry))
            case .menuHeading: MenuEntry(entry, kind: .heading, entries: [])
            default: nil
            }
        })
    }

    /// Says once a process that `toolkit`'s menus head no section: a heading's words are left out there, its section
    /// still parted by a line.
    public static func headingsLeftOut(on toolkit: String) {
        Complaints.say("\(toolkit)'s menus head no section: a menu's heading stands as the line parting its section, "
            + "its words left out")
    }

    /// `entries` as their sections stand: a heading after entries starts a section of its own, parted from them by a
    /// line - one, where a line is written there already; a heading over nothing - its list's end, a line, another
    /// heading after it - stands as nothing. The walk's last word: a menu bar's after the menus of a path compose.
    /// Design: docs/design/host/pages.md#a-menus-heading
    public static func sectioned(_ entries: [MenuEntry]) -> [MenuEntry] {
        var made: [MenuEntry] = []
        for (index, entry) in entries.enumerated() {
            if entry.kind == .separator, made.isEmpty || made.last?.kind == .separator { continue }
            if entry.kind == .heading {
                guard let next = entries.dropFirst(index + 1).first, next.kind != .separator, next.kind != .heading
                else { continue }
                if let last = made.last, last.kind != .separator { made.append(.separator) }
            }
            made.append(entry)
        }
        if made.last?.kind == .separator { made.removeLast() }
        return made
    }

    /// The rows of `picker`'s group: an option each, the selected one checked.
    private static func rows(of picker: MountedElement) -> [MenuEntry] {
        let numbers = picker.optionNumbers
        let selected = picker.value(.selectedIndex)?.int ?? -1
        let isEnabled = picker.isEffectivelyEnabled
        let icons = picker.value(.icons).flatMap([ImageSource?].init(memberValue:)) ?? []
        return (picker.value(.options)?.strings ?? []).enumerated().map { index, caption in
            MenuEntry(row: MenuOption(index: index, number: numbers.indices.contains(index) ? numbers[index] : 0), of: picker, caption: caption,
                      icon: PickerOptions.picture(at: index, of: icons),
                      isOn: index == selected, isEnabled: isEnabled)
        }
    }

    /// The picture `element` shows: a setting's `off:` picture while it stands off, else its icon.
    /// Design: docs/design/host/pages.md#a-checked-entry
    static func picture(of element: MountedElement?) -> MemberValue? {
        guard let element else { return nil }
        guard element.type == .toolbarToggle || element.type == .menuToggle else { return element.value(.icon) }
        return TextAndIconArithmetic.settingPicture(
            icon: element.value(.icon), offIcon: element.value(.offIcon), isOn: element.value(.isOn)?.bool == true)
    }

    /// A line between two sections.
    public static var separator: MenuEntry { MenuEntry(nil, kind: .separator, entries: []) }

    /// `element` as a menu's entry - a menu its submenu, a picker its group, anything else an item: a bar's action
    /// behind its overflow.
    public static func entry(of element: MountedElement) -> MenuEntry {
        switch element.type {
        case .menu: MenuEntry(element, kind: .submenu, entries: entries(of: element))
        case .menuPicker: MenuEntry(element, kind: .choices, entries: rows(of: element))
        default: MenuEntry(element, kind: .item, entries: [])
        }
    }

    /// The menu `head` holding `entries`, composed from it and the menus joining it.
    init(menu head: MountedElement, entries: [MenuEntry]) {
        self.init(head, kind: .submenu, entries: entries)
    }

    /// The Edit menu's own entry doing `command`, in `words`, showing its shortcut - Redo's as `redo`.
    init(_ command: EditCommand, words: EditWords, redo: KeyboardShortcut) {
        kind = .item
        element = nil
        title = command.title(in: words)
        icon = nil
        isEnabled = true
        isDestructive = false
        identifier = nil
        isOn = nil
        keyboardShortcut = command.shortcut(redo: redo)
        entries = []
        edit = command
    }

    /// The row of `picker`'s group showing the option `row` stands at, in `caption` with its `icon`.
    private init(
        row: MenuOption, of picker: MountedElement, caption: String, icon: HostPicture?, isOn: Bool, isEnabled: Bool
    ) {
        kind = .option(row)
        element = picker
        title = caption
        self.icon = icon
        self.isEnabled = isEnabled
        isDestructive = false
        identifier = nil
        self.isOn = isOn
        keyboardShortcut = nil
        entries = []
        edit = nil
    }

    private init(_ element: MountedElement?, kind: Kind, entries: [MenuEntry]) {
        self.kind = kind
        self.element = element
        title = element?.value(.text)?.string ?? ""
        icon = HostPicture(Self.picture(of: element))
        isEnabled = element.map { $0.type != .toolbarLabel && $0.isEffectivelyEnabled } ?? true
        isDestructive = element?.value(ActionElementContract.role.token).flatMap(ActionRole.init(memberValue:)) == .destructive
        identifier = element?.value(.accessibilityIdentifier)?.string
        isOn = kind == .item ? element?.value(.isOn)?.bool : nil
        keyboardShortcut = kind == .item ? element?.keyboardShortcut : nil
        self.entries = entries
        edit = nil
    }
}
