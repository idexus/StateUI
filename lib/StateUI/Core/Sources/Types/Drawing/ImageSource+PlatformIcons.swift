// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The platform's own icons, each a picture by its meaning's name.
// Design: docs/design/types/vocabularies.md#an-icon-is-a-picture

extension ImageSource {
    /// Adds something: a plus.
    public static let add = ImageSource(icon: .add)

    /// Takes something away: a minus.
    public static let remove = ImageSource(icon: .remove)

    /// Closes or dismisses: a cross.
    public static let close = ImageSource(icon: .close)

    /// Done or chosen: a tick.
    public static let checkmark = ImageSource(icon: .checkmark)

    /// Searches: a magnifying glass.
    public static let search = ImageSource(icon: .search)

    /// Shares with others.
    public static let share = ImageSource(icon: .share)

    /// Edits: a pencil.
    public static let edit = ImageSource(icon: .edit)

    /// Deletes: a bin.
    public static let delete = ImageSource(icon: .delete)

    /// Settings: a gear, or the platform's own sign for them.
    public static let settings = ImageSource(icon: .settings)

    /// Tells more: an i in a circle.
    public static let info = ImageSource(icon: .info)

    /// Warns: an exclamation mark in a triangle.
    public static let warning = ImageSource(icon: .warning)

    /// Goes home: a house.
    public static let home = ImageSource(icon: .home)

    /// Goes back: a chevron to the leading side.
    public static let back = ImageSource(icon: .back)

    /// Goes forward: a chevron to the trailing side.
    public static let forward = ImageSource(icon: .forward)

    /// Up: a chevron upward.
    public static let up = ImageSource(icon: .up)

    /// Down: a chevron downward.
    public static let down = ImageSource(icon: .down)

    /// Opens a menu: three lines.
    public static let menu = ImageSource(icon: .menu)

    /// More actions: three dots.
    public static let more = ImageSource(icon: .more)

    /// Loads again: a circling arrow.
    public static let refresh = ImageSource(icon: .refresh)

    /// Downloads: an arrow down.
    public static let download = ImageSource(icon: .download)

    /// Uploads: an arrow up.
    public static let upload = ImageSource(icon: .upload)

    /// Copies: two sheets.
    public static let copy = ImageSource(icon: .copy)

    /// A favorite: a star.
    public static let star = ImageSource(icon: .star)

    /// Liked: a heart.
    public static let heart = ImageSource(icon: .heart)

    /// A person: a figure.
    public static let person = ImageSource(icon: .person)

    /// Mail: an envelope.
    public static let mail = ImageSource(icon: .mail)

    /// A date: a calendar.
    public static let calendar = ImageSource(icon: .calendar)

    /// A time: a clock.
    public static let clock = ImageSource(icon: .clock)

    /// Locked: a padlock.
    public static let lock = ImageSource(icon: .lock)

    /// Plays: a triangle.
    public static let play = ImageSource(icon: .play)

    /// Pauses: two bars.
    public static let pause = ImageSource(icon: .pause)

    /// A link: two links of a chain.
    public static let link = ImageSource(icon: .link)

    /// Fills the room: two arrows pointing apart, corner to corner.
    public static let maximize = ImageSource(icon: .maximize)

    /// Back to where it stood: two arrows pointing together, corner to corner.
    public static let restore = ImageSource(icon: .restore)

    /// Splits to the right: a box with a part standing at its right.
    public static let splitRight = ImageSource(icon: .splitRight)

    /// Splits downward: a box with a part standing at its foot.
    public static let splitDown = ImageSource(icon: .splitDown)

    /// Opens in a window of its own.
    public static let newWindow = ImageSource(icon: .newWindow)

    /// Moves to another place: an arrow going into a box.
    public static let move = ImageSource(icon: .move)

    /// Shows how it looks: an eye.
    public static let preview = ImageSource(icon: .preview)

    /// Saves: the platform's sign for keeping.
    public static let save = ImageSource(icon: .save)

    /// Unlocked: a padlock standing open.
    public static let unlock = ImageSource(icon: .unlock)

    /// Every icon of the platform's own, in the order of their vocabulary - what a page listing them shows; each
    /// says its name (`description`).
    public static let platformIcons: [ImageSource] = PlatformIcon.allCases.map(platform)

    /// The picture of `icon`, by the vocabulary a host reads. Every case names its member here, so an icon added
    /// to the vocabulary without its picture does not compile.
    @_spi(Host) public static func platform(_ icon: PlatformIcon) -> ImageSource {
        switch icon {
        case .add: .add
        case .remove: .remove
        case .close: .close
        case .checkmark: .checkmark
        case .search: .search
        case .share: .share
        case .edit: .edit
        case .delete: .delete
        case .settings: .settings
        case .info: .info
        case .warning: .warning
        case .home: .home
        case .back: .back
        case .forward: .forward
        case .up: .up
        case .down: .down
        case .menu: .menu
        case .more: .more
        case .refresh: .refresh
        case .download: .download
        case .upload: .upload
        case .copy: .copy
        case .star: .star
        case .heart: .heart
        case .person: .person
        case .mail: .mail
        case .calendar: .calendar
        case .clock: .clock
        case .lock: .lock
        case .play: .play
        case .pause: .pause
        case .link: .link
        case .maximize: .maximize
        case .restore: .restore
        case .splitRight: .splitRight
        case .splitDown: .splitDown
        case .newWindow: .newWindow
        case .move: .move
        case .preview: .preview
        case .save: .save
        case .unlock: .unlock
        }
    }
}
