// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A Picker: the host's `StateUIPicker`, Android's dropdown spinner, whose closed field shows the title
/// while nothing is selected - or, as its kind says, the host's `StateUIChoices`, a radio group in a column,
/// or in a row for segments while the row fits, or the bar of tabs a tabbed view has, `StateUITabs`, standing by itself.
/// Design: docs/design/platforms/android/controls.md#a-picker
@MainActor
final class AndroidPickerView: AndroidView {
    /// The view's click is its own - its list's opening - which a press on it leaves be.
    override var ownsClick: Bool { true }

    /// What the picker does when the user selects an option, by its index.
    var onSelectionChanged: ((Int) -> Void)?

    /// What the picker does when the user opens its list.
    var onOpened: (() -> Void)?

    /// What the picker does when its list closes.
    var onClosed: (() -> Void)?

    /// The arrow's color the picker was made with.
    private var madeTint: JavaObject??

    /// Who opened or closed the list - only the user's are heard - and whether it shows.
    private var opening = PickerOpening()
    private var listShows = false

    /// How the values are offered: only a menu has a list to open, and an arrow to tint.
    let kind: PickerKind

    init(kind: PickerKind = .menu) {
        self.kind = kind
        super.init { number in
            switch kind {
            case .menu: Java.new(JavaAPI.picker, JavaAPI.newPicker, .object(AndroidRuntime.context), .long(number))
            case .segmented, .radio:
                Java.new(
                    JavaAPI.choices, JavaAPI.newChoices, .object(AndroidRuntime.context), .long(number),
                    .bool(kind == .segmented))
            case .tabBar:
                Java.new(JavaAPI.tabs, JavaAPI.newTabs, .object(AndroidRuntime.context), .long(number), .bool(true))
            }
        }
    }

    /// The options and the selection as the tree last wrote them (`PickerOptions`).
    private var written = PickerOptions()

    /// The options, the selected index - written only where `writeSelection` or the options changed, so the
    /// user's selection is never argued with - and the title shown while nothing is selected.
    func setOptions(_ options: [ShownChoice], selectedIndex: Int, writeSelection: Bool, title: String) {
        let asked = written.write(options, selectedIndex: selectedIndex, selectedIndexChanged: writeSelection)
        write(
            asked.options, natural: kind == .tabBar ? .top : .start, title: title, selected: asked.selectedIndex, writesSelection: asked.writesSelection)
    }

    /// How the words look (`TextMembers.look`) - each the theme's where it says nothing - and where they stand across
    /// the field.
    func setLook(_ look: TextLook, alignment: TextAlignment) {
        let (size, weight) = look.standing(roleSize: look.role?.androidSize, roleWeight: look.role?.androidWeight)
        let color = look.color
        Java.frame {
            let italic = look.attributes.contains(.italic)
            let face = AndroidTypeRamp.local(family: AndroidTypeRamp.familyName(look), weight: weight, italic: italic) ?? Java.callStaticObject(
                JavaAPI.typeface, JavaAPI.createTypeface, .object(nil), .int(italic ? AndroidTypeRamp.italicStyle : 0))
            let unit = look.scales ? AndroidViewConstants.scaledPixels : AndroidViewConstants.independentPixels
            Java.call(
                reference, JavaAPI.setPickerLook, .float(Float(size ?? 0)), .int(unit),
                .int(color.flatMap(Self.argb) ?? 0), .object(face), .object(AndroidTypeRamp.features(look.attributes)),
                .int(AndroidViewConstants.gravity(across: alignment)))
        }
    }

    /// Segments stand in a row where their own widths fit the width they are measured in, else one above another
    /// (`PickerSegments`).
    override func measure(width: Int32, height: Int32) -> (width: Int32, height: Int32) {
        if kind == .segmented {
            let room: Double? = AndroidViewConstants.mode(width) == AndroidViewConstants.unspecified
                ? nil : Double(AndroidViewConstants.size(width))
            let widths = Java.frame { Java.callObject(reference, JavaAPI.segmentWidths).map(Java.intsOf) ?? [] }
            let row = PickerSegments.standInARow(widths.map(Double.init), room: room)
            Java.call(reference, JavaAPI.standInARow, .bool(row))
        }
        return super.measure(width: width, height: height)
    }

    /// Opens the list for the program, heard by nobody. A spinner's list closes only by the user's hand.
    func openList() {
        guard kind == .menu, opening.programAsks(open: true, shown: listShows) else { return }
        Java.call(reference, JavaAPI.openList)
    }

    /// The arrow's color, a bar's selected tab's; nil puts back the platform's.
    func setTint(_ color: MemberValue?) {
        if kind == .tabBar {
            return Java.call(reference, JavaAPI.setSelectedTabColor, .int(color.flatMap(Self.argb) ?? 0))
        }
        guard kind == .menu else { return }
        if madeTint == nil {
            madeTint = .some(Java.callObject(reference, JavaAPI.getBackgroundTintList).map(JavaObject.init))
        }
        guard let argb = color.flatMap(Self.argb) else {
            return Java.call(reference, JavaAPI.setBackgroundTintList, .object(madeTint??.reference))
        }
        let tint = Java.callStaticObject(JavaAPI.colorStateList, JavaAPI.colorStateListOf, .int(argb))
        Java.call(reference, JavaAPI.setBackgroundTintList, .object(tint))
        Java.release(local: tint)
    }

    override func opened() {
        listShows = true
        if opening.heard(open: true) { onOpened?() }
    }

    override func chose(_ place: Int) {
        onSelectionChanged?(place)
    }

    override func closed() {
        listShows = false
        if opening.heard(open: false) { onClosed?() }
    }

    override func detach() {
        super.detach()
        onSelectionChanged = nil
        onOpened = nil
        onClosed = nil
    }
}
