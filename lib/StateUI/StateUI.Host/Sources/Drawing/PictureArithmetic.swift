// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

import StateUIFoundation

/// An application's picture - the file its name stands for, and where it stands in its room - the same on every
/// host.
/// Design: docs/design/host/layout.md#a-picture
@_spi(Host) public enum PictureArithmetic {
    /// Filled outline on a 24-point canvas. The free end clears the body even at text size.
    /// Design: docs/design/host/layout.md#an-icon
    public static let openLock = "M4.5 10H12V7C12 4 14 2 17 2C20 2 22 4 22 7V9C22 10.3 20 10.3 20 9V7"
        + "C20 5.2 18.8 4 17 4C15.2 4 14 5.2 14 7V10.05Q16 10.35 16 12.5V19.5"
        + "Q16 22 13.5 22H4.5Q2 22 2 19.5V12.5Q2 10 4.5 10Z"
        + "M5 12Q4 12 4 13V19Q4 20 5 20H13Q14 20 14 19V13Q14 12 13 12Z"

    /// The most pixels the pictures a host keeps for asking again hold together - beyond the ones shown, which stay
    /// found while they show: forty million, 160 MB at four bytes a pixel.
    public static let keptPixels = 40_000_000

    /// The files a picture's name may stand for, in the order a host looks for them: the name, then - for a PNG -
    /// an SVG of the same name, which a host drawing vector pictures reads in its place; a dark file's name
    /// (`logo_dark.png`) stands, after its own, for the files of the name it darkens (`logo.png`), so a picture with
    /// no dark file is drawn as it is in both themes.
    /// Design: docs/design/host/layout.md#a-picture
    public static func files(for name: String) -> [String] {
        own(name) + (ImageSource.plain(ofTwin: name).map(own) ?? [])
    }

    /// The name a host's files answer `name` under: a dark file's name with no file of its own is the name it
    /// darkens, so a host keeping the pictures it made keeps one a file, whichever theme asked for it - and a view
    /// handed it again as the theme changes finds nothing changed. `drawn` where the host reads a drawing made as
    /// the application is built (`drawnFiles`); `exists` tells whether the application holds a file.
    /// Design: docs/design/host/layout.md#a-picture
    public static func standing(for name: String, drawn: Bool = false, exists: (String) -> Bool) -> String {
        guard let plain = ImageSource.plain(ofTwin: name) else { return name }
        let files = drawn ? drawnFiles(for: name).prefix(own(name).count).map(\.file) : own(name)
        return files.contains(where: exists) ? name : plain
    }

    /// The name, and for a PNG the SVG of the same name.
    private static func own(_ name: String) -> [String] {
        guard name.lowercased().hasSuffix(".png") else { return [name] }
        return [name, String(name.dropLast(4)) + ".svg"]
    }

    /// The files a picture `name` stands for where a host draws no SVG, in order, each with how many pixels a point
    /// it holds: its own at one, an SVG's drawing - made three times over as the application is built, as
    /// `<name>@3x.png` - at three.
    public static func drawnFiles(for name: String) -> [(file: String, scale: Int)] {
        files(for: name).map { file in
            file.lowercased().hasSuffix(".svg") ? (String(file.dropLast(4)) + "@3x.png", 3) : (file, 1)
        }
    }

    /// A picture `size` across as a bar or a tab shows it: `height` tall - the platform's icon size - and as wide as
    /// its shape makes it, whatever size it is drawn at elsewhere. A picture of no height stays as it is.
    public static func glyph(_ size: Size, height: Double) -> Size {
        guard size.height > 0 else { return size }
        return Size(width: size.width * height / size.height, height: height)
    }

    /// The square a button's icon stands in where its size is written (`IconPlacementElementContract.iconSize`) - the picture
    /// placed in it as its content mode says (`place`) - alike on every host; nil leaves the platform's own size.
    /// Design: docs/design/host/layout.md#an-icon
    public static func iconRoom(_ written: Double?) -> Size? {
        written.map { Size(width: $0, height: $0) }
    }

    /// Where an icon's whole canvas is drawn so the middle part its glyphs keep to - `live` of each side - fills
    /// `square`: larger by `1 / live`, about the square's middle. A share outside 0-1 draws the canvas in the square.
    /// Design: docs/design/host/layout.md#an-icon
    public static func canvas(filling square: Rect, live: Double) -> Rect {
        guard live > 0, live < 1 else { return square }
        let (width, height) = (square.width / live, square.height / live)
        return Rect(
            x: square.x - (width - square.width) / 2, y: square.y - (height - square.height) / 2,
            width: width, height: height)
    }

    /// Where a button's picture is drawn in the square its written size gives it: a platform icon's whole canvas
    /// about the square, so the middle its glyphs keep to - `live` of each side, the host's icons' own - fills it
    /// (`canvas`); any other picture in the square itself.
    /// Design: docs/design/host/layout.md#an-icon
    public static func iconCanvas(for picture: HostPicture?, in square: Rect, live: Double) -> Rect {
        guard case .icon? = picture else { return square }
        return canvas(filling: square, live: live)
    }

    /// Where an image draws its picture's canvas in the square the picture is fitted in: where a side of the image is
    /// written, an icon's about the square, its live area filling it (`iconCanvas`), as a button's written square
    /// holds it; an image standing at its picture's own size, and any other picture, in the square itself.
    /// Design: docs/design/host/layout.md#an-icon
    public static func imageCanvas(for picture: HostPicture?, in square: Rect, sideWritten: Bool, live: Double) -> Rect {
        sideWritten ? iconCanvas(for: picture, in: square, live: live) : square
    }

    /// How many steps of a vector picture's drawing make it twice as large either way: four, each some fifth larger.
    public static let drawingSteps = 4.0

    /// The pixels a vector picture `size` across is drawn at to stand in `room` as `aspect` says, at `scale` pixels
    /// a point: the size it shows at - the room's where it is stretched, so it is sharp both ways - taken up either
    /// way to the next of the `drawingSteps` steps that double its own size, and rounded up. A size in motion is
    /// drawn as it crosses a step, never in every frame (`PictureRasters`).
    /// Design: docs/design/host/layout.md#a-picture
    public static func vectorPixels(_ size: Size, in room: Size, aspect: ContentMode, scale: Double)
        -> Size {
        let shown = place(size, in: room, aspect: aspect)
        guard size.width > 0, size.height > 0 else {
            return Size(width: (shown.width * scale).rounded(.up), height: (shown.height * scale).rounded(.up))
        }
        func stepped(_ shown: Double, _ own: Double) -> Double {
            let factor = shown * scale / own
            guard factor > 0, factor.isFinite else { return (shown * scale).rounded(.up) }
            let step = (log2(factor) * drawingSteps - 1e-9).rounded(.up)
            return (own * exp2(step / drawingSteps) - 1e-9).rounded(.up)
        }
        return Size(width: stepped(shown.width, size.width), height: stepped(shown.height, size.height))
    }

    /// Where a picture `size` across stands in a room at the origin, as `aspect` says: fitted in or covering it,
    /// its proportions kept, or at its own size, in its middle; stretched over the whole of it. A picture of no
    /// size stands nowhere.
    public static func place(_ size: Size, in room: Size, aspect: ContentMode) -> Rect {
        guard aspect != .stretch else { return Rect(x: 0, y: 0, width: room.width, height: room.height) }
        guard size.width > 0, size.height > 0 else {
            return Rect(x: room.width / 2, y: room.height / 2, width: 0, height: 0)
        }
        let across = room.width / size.width
        let down = room.height / size.height
        let scale: Double = switch aspect {
        case .fit: min(across, down)
        case .fill: max(across, down)
        case .stretch, .center: 1
        }
        let width = size.width * scale
        let height = size.height * scale
        return Rect(x: (room.width - width) / 2, y: (room.height - height) / 2, width: width, height: height)
    }
}
