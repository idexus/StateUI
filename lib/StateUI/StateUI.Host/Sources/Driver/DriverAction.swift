// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import StateUI

/// What a user does to a control, a page or a window, which a driver does through its toolkit's own path.
@_spi(Host) public enum DriverAction: Equatable, Sendable, CustomStringConvertible {
    /// A button's click, a menu's or a toolbar's item chosen.
    case activate
    /// A switch's, a check box's or a radio button's turn; a sidebar view's sidebar shown or hidden.
    case toggle
    /// A slider's thumb moved to a value.
    case slide(to: Double)
    /// A stepper's button, up or down.
    case step(up: Bool)
    /// Words typed into a box of numbers and taken, as Enter takes them.
    case enterWords(String)
    /// A field's words, as typing leaves them.
    case type(String)
    /// A part of a field's text selected - the caret put, where it holds no character - as the keyboard, the
    /// pointer or a finger does it.
    case selectText(TextSelection)
    /// Enter pressed in a field.
    case submit
    /// A choice picked from a list, or a tab, by its place.
    case choose(Int)
    /// A picker's list, a date's calendar or a time's clock opened; a map marker's details.
    case open
    /// A picker's list, a date's calendar or a time's clock closed; a window closed; a popover dismissed; a sheet
    /// closed by the close button on the bar over its page.
    case close
    /// A day picked from a date's calendar.
    case pickDate(CalendarDate)
    /// A time of day picked from a time's clock.
    case pickTime(ClockTime)
    /// A color picked in a color picker's panel.
    case pickColor(Color)
    /// A pointer pressed down on the element, at a point of its own.
    case pressDown(at: Point)
    /// The pointer pressed down moved to a point of the element's.
    case drag(to: Point)
    /// The pointer pressed down let go, at a point of the element's.
    case lift(at: Point)
    /// The press under way taken away by the platform: what it began on the element ends as cancelled.
    case cancelPress
    /// The pointer moved over the element to a point of its own, coming in first where it was not over it.
    case hover(at: Point)
    /// The pointer left the element.
    case leave
    /// A quick run of taps on the element.
    case tap(count: Int)
    /// A long press on the element: held as long as it waits for one, and let go.
    case longPress
    /// A press dragged across the element by an offset, and let go.
    case pan(by: Point)
    /// The hand swept over a layout - a press dragged, a trackpad's fingers - moving what is under it by an offset,
    /// and let go at a speed, per second.
    case sweep(by: Point, velocity: Point)
    /// A wheel turned notch by notch over a layout, as many notches across and down as given, the way they move what
    /// is under the hand.
    case notch(by: Point)
    /// Two fingers spreading or closing over the element, by a scale since the last, about a point of it given as a
    /// share of its size.
    case pinch(scale: Double, at: Point)
    /// Two fingers turning over the element, by so many degrees clockwise, about a point of it given as a share of its
    /// size.
    case rotate(degrees: Double, at: Point)
    /// The element dragged onto the one of the id given, and dropped there - across the one of the other id first,
    /// in over it and out again, where one is given.
    case dragAndDrop(onto: String, across: String? = nil)
    /// Files of these names in the driver's own folder dropped on the element from the system, as the user drags them
    /// there.
    case dropFiles([String])
    /// A scroll view scrolled to an offset.
    case scroll(to: Point)
    /// A scroller or a list pulled to refresh it, as far as its platform's pull asks.
    case pullToRefresh
    /// The keyboard moved to the element.
    case focus
    /// The way back taken: a navigation's page, or the top modal page, gone.
    case goBack
    /// A window put away.
    case minimize
    /// A window put away brought back.
    case restore
    /// Another application brought in front of this one.
    case switchAway
    /// This application brought in front again.
    case switchBack
    /// A window of the application brought in front of its others, as the user picks it.
    case bringToFront
    /// The application asked to open a link - one the user chose elsewhere, of a scheme it registers - as the system
    /// asks it, given to the element's window where the platform names one.
    case openLink(String)
    /// The question the window shows answered by its button doing that - accepting, cancelling, an action of a
    /// choice - its field first holding the words.
    case answer(QuestionButton, typing: String? = nil)
    /// The file dialog the window shows answered by the files of these names in the driver's own folder - a save's
    /// place by one; none cancels it.
    case answerFiles([String])
    /// The files of these names in the driver's own folder made read-only, as their owner makes them.
    case lockFiles([String])
    /// The share sheet the window shows answered: shared to a target the user chose, or cancelled.
    case answerShare(shared: Bool)
    /// A web view's content ended, as the platform ends it when its process goes.
    case endContent
    /// A keyboard shortcut pressed while the element's window is in front.
    case pressKeys(KeyboardShortcut)
    /// One of the element's actions performed, by its words, as a screen reader performs it.
    case performAccessibilityAction(String)
    /// The element pressed as a screen reader presses what it meets: its own action, a button's press.
    case accessibilityPress
    /// The element stepped up or down as a screen reader steps it.
    case adjust(AccessibilityAdjustment)
    /// The element's menu opened as the user asks for it: a view's context menu, by the pointer's other button or a
    /// long press - left open.
    case openMenu
    /// An Edit menu's entry - its undo first - done to the field holding the keyboard, by the road the platform's own
    /// Edit menu, or the field's own, takes.
    case edit(EditCommand)

    /// The act's name, as a driver says what it cannot do.
    public var description: String {
        switch self {
        case .activate: "activate"
        case .toggle: "toggle"
        case .slide: "slide"
        case .step: "step"
        case .enterWords: "enterWords"
        case .type: "type"
        case .selectText: "selectText"
        case .submit: "submit"
        case .choose: "choose"
        case .open: "open"
        case .close: "close"
        case .pickDate: "pickDate"
        case .pickTime: "pickTime"
        case .pickColor: "pickColor"
        case .pressDown: "pressDown"
        case .drag: "drag"
        case .lift: "lift"
        case .cancelPress: "cancelPress"
        case .hover: "hover"
        case .leave: "leave"
        case .tap: "tap"
        case .openLink: "openLink"
        case .longPress: "longPress"
        case .pan: "pan"
        case .sweep: "sweep"
        case .notch: "notch"
        case .pinch: "pinch"
        case .rotate: "rotate"
        case .dragAndDrop: "dragAndDrop"
        case .dropFiles: "dropFiles"
        case .scroll: "scroll"
        case .pullToRefresh: "pullToRefresh"
        case .focus: "focus"
        case .goBack: "goBack"
        case .minimize: "minimize"
        case .restore: "restore"
        case .switchAway: "switchAway"
        case .bringToFront: "bringToFront"
        case .switchBack: "switchBack"
        case .answer: "answer"
        case .answerFiles: "answerFiles"
        case .lockFiles: "lockFiles"
        case .answerShare: "answerShare"
        case .endContent: "endContent"
        case .pressKeys: "pressKeys"
        case .performAccessibilityAction: "performAccessibilityAction"
        case .accessibilityPress: "accessibilityPress"
        case .adjust: "adjust"
        case .openMenu: "openMenu"
        case .edit: "edit"
        }
    }
}
