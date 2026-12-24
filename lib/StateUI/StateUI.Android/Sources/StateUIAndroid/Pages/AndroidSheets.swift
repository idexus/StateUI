// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// The pages a window presents over its page, in order, the top one in front - each in a holder on the theme's
/// window background, rising from the bottom as it comes and going down as it leaves. The pages hear it from the
/// host layer (`ShownWindow`).
/// Design: docs/design/platforms/android/pages.md#sheets
@MainActor
final class AndroidSheets {
    /// A presented page, held by its mounted element, which owns its Android half - whole still when the
    /// program has taken it off the stack; and the holder it stands in.
    private struct Shown {
        let element: MountedElement
        let holder: JavaObject
    }

    private var shown: [Shown] = []
    private let root: JavaObject
    private let reducesMotion: () -> Bool

    init(root: JavaObject, reducesMotion: @escaping () -> Bool) {
        self.root = root
        self.reducesMotion = reducesMotion
    }


    /// Presents the window's sheets by the host layer's rule (`SheetChange`): the ones shown and still described
    /// stay, the rest leave from the top, and each new one rises over the one before; the page in front is the one
    /// that shows.
    func present(_ target: [MountedElement]) {
        let change = SheetChange(from: shown, to: target) { $0.element === $1 }
        for _ in change.leaving { dismissTop() }

        for element in change.coming {
            guard let view = element.android.standingView else { continue }
            view.forgetPlace()
            let card = Self.card(for: element, in: window)
            let holder = Java.frame {
                Java.callStaticObject(
                    JavaAPI.views, JavaAPI.sheet, .object(AndroidRuntime.context), .object(view.reference),
                    .int(card.width), .int(card.height)
                ).map(JavaObject.init)
            }
            guard let holder else { continue }
            Self.ground(holder, on: element)
            Java.callStatic(
                JavaAPI.views, JavaAPI.rise, .object(root.reference), .object(holder.reference), .bool(true),
                .long(duration))
            shown.append(Shown(element: element, holder: holder))
        }
    }

    /// Lays each sheet's overlays over its page, in the holder or on the card it stands on, the first lowest; those it
    /// laid before and lays no more go.
    /// Design: docs/design/host/pages.md#the-overlays-of-a-window
    func lay(_ sheets: [(sheet: MountedElement, overlays: [MountedElement])]) {
        for (sheet, overlays) in sheets {
            guard let page = sheet.android.standingView, let held = Java.callObject(page.reference, JavaAPI.getParent) else {
                continue
            }
            defer { Java.release(local: held) }
            let laid = overlays.compactMap(\.android.view)
            let before = laidOverlays[ObjectIdentifier(sheet)] ?? []
            guard !laid.elementsEqual(before, by: ===) else { continue }
            for leaving in before { Java.call(held, JavaAPI.removeView, .object(leaving.reference)) }
            for overlay in laid {
                overlay.forgetPlace()
                Java.call(held, JavaAPI.addView, .object(overlay.reference), .int(-1), .int(-1))
            }
            laidOverlays[ObjectIdentifier(sheet)] = laid
        }
        let standing = Set(sheets.map { ObjectIdentifier($0.sheet) })
        laidOverlays = laidOverlays.filter { standing.contains($0.key) }
    }

    /// The overlays laid over each sheet's page, by the page.
    private var laidOverlays: [ObjectIdentifier: [AndroidView]] = [:]

    /// Stands every sheet on its window's background as it changes (`overlaidGround`).
    func ground() {
        for sheet in shown { Self.ground(sheet.holder, on: sheet.element) }
    }

    /// Stands `holder` on the window's background of `element`'s sheet, laid over the theme's own sheet - Android
    /// blurs nothing behind a view, so a blur stands as its color; the theme's own where the window says none.
    /// Design: docs/design/platforms/android/pages.md#sheets
    private static func ground(_ holder: JavaObject, on element: MountedElement) {
        let argb = element.overlaidGround.painted.flatMap { HostBrush($0).firstColor }.flatMap(AndroidView.argb)
        Java.callStatic(
            JavaAPI.views, JavaAPI.groundSheet, .object(holder.reference),
            .long(argb.map { Int64(UInt32(bitPattern: $0)) } ?? Int64.min))
    }

    /// The color each sheet's holder stands on, by its page, as ARGB; nil where it stands on the theme's own.
    func groundForTesting(of element: MountedElement) -> UInt32? {
        guard let sheet = shown.first(where: { $0.element === element }) else { return nil }
        let argb = Java.callStaticLong(JavaAPI.views, JavaAPI.sheetColor, .object(sheet.holder.reference))
        return argb == Int64.min ? nil : UInt32(truncatingIfNeeded: argb)
    }

    /// Hands what stands over the window to each sheet filling it; a card stands clear of it in the middle.
    func standUnder(_ insets: Clearance) {
        for sheet in shown {
            let fills = Self.card(for: sheet.element, in: window).width == 0
            (sheet.element.android.standingView as? AndroidLayoutView)?.roomInsets = fills ? insets : .none
            for overlay in laidOverlays[ObjectIdentifier(sheet.element)] ?? [] {
                (overlay as? AndroidLayoutView)?.roomInsets = fills ? insets : .none
            }
        }
    }

    /// Stands each sheet's card in a wide window as large as its page asks now; a sheet the window crossed 600 points
    /// for stands on a card or on the whole window as it now asks, on its ground again.
    func standAtTheirSizes() {
        for sheet in shown {
            let card = Self.card(for: sheet.element, in: window)
            let moved = Java.callStaticBool(
                JavaAPI.views, JavaAPI.sizeSheet, .object(sheet.holder.reference), .int(card.width), .int(card.height))
            if moved { Self.ground(sheet.holder, on: sheet.element) }
        }
    }

    /// The sheet in front where it fills the window, under the status bar too; nil where it stands on a card.
    var fillingTheWindow: MountedElement? {
        shown.last.flatMap { Self.card(for: $0.element, in: window).width == 0 ? $0.element : nil }
    }

    /// The window's size in points.
    private var window: Size {
        let context = AndroidRuntime.context
        return Size(
            width: Double(Java.callStaticInt(JavaAPI.views, JavaAPI.windowDp, .object(context), .bool(true))),
            height: Double(Java.callStaticInt(JavaAPI.views, JavaAPI.windowDp, .object(context), .bool(false))))
    }

    /// The card a sheet stands on in a `window` wide from 600 points on, in pixels (`SheetSizeArithmetic`): at least
    /// 280 x 180 points, 560 x 640 for a page asking none, at most a dialog's 560 wide and the window less 24 a side;
    /// none in a narrower one, where the sheet fills the window.
    /// Design: docs/design/platforms/android/pages.md#sheets
    static func card(for element: MountedElement, in window: Size) -> (width: Int32, height: Int32) {
        guard window.width >= 600 else { return (0, 0) }
        let room = SheetRoom(
            least: Size(width: 280, height: 180), standard: Size(width: 560, height: 640),
            most: Size(width: min(560, window.width - 48), height: window.height - 48))
        let foot = (element.android.view as? AndroidPageView)?.toolbar?.height(width: room.most.width) ?? 0
        let size = SheetSizeArithmetic.size(of: element, in: room, foot: foot) {
            element.android.layoutItem?.size(offered: $0) ?? room.least
        }
        let density = AndroidRuntime.density
        return (AndroidPixels.size(size.width, density: density), AndroidPixels.size(size.height, density: density))
    }

    /// Takes the page in front down, and the one under it shows again.
    private func dismissTop() {
        guard let leaving = shown.popLast() else { return }

        Java.callStatic(
            JavaAPI.views, JavaAPI.rise, .object(root.reference), .object(leaving.holder.reference), .bool(false),
            .long(duration))
    }

    /// How long a page takes to rise or go, in milliseconds: none where the user asks for less motion.
    private var duration: Int64 {
        reducesMotion() ? 0 : 250
    }
}
