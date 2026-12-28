// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What every view a layout positions has: where it sits in its layout, the
/// space kept around it, and the gestures, drags and frame reports it answers.
public enum ViewContract: Tier {
    /// The tier's name.
    public static let name = "View"

    /// Every view is drawn.
    public static let tiers: [any Tier.Type] = [VisualElementContract.self, HoverElementContract.self]

    /// Whether the view accepts what is dropped on it.
    public static let allowsDrop = ElementProperty<Self, Bool>("allowsDrop", layer: .native, cleared: false)

    /// The part of the enclosing ZStack's room the view stands in.
    public static let area = ElementProperty<Self, Area>("area", layer: .structure, travels: false)

    /// A drag came over the view, not yet let go.
    public static let dragEntered = ElementEvent<Self, Void>("dragEntered", layer: .native)

    /// A drag left the view without being let go.
    public static let dragExited = ElementEvent<Self, Void>("dragExited", layer: .native)

    /// A drag of the view is starting.
    public static let dragStarting = ElementEvent<Self, Void>("dragStarting", layer: .native)

    /// Whether a drag of the view's text or local value can begin - true unless said.
    public static let isDraggable = ElementProperty<Self, Bool>("isDraggable", layer: .native, cleared: false)

    /// The number of the local area this view offers a private drag value to.
    public static let localDragScope = ElementProperty<Self, Int>("localDragScope", layer: .structure, travels: false)

    /// The text a drag of the view carries, where it carries no local value.
    public static let dragText = ElementProperty<Self, String>("dragText", layer: .native, cleared: false)

    /// Something was dropped on the view, with the text it carried.
    public static let textDropped = ElementEvent<Self, String>("textDropped", layer: .native)

    /// The kinds of file the view takes when the user drops files on it from the system - any file where it lists
    /// none; it takes no files where it says nothing.
    public static let droppedFileTypes = ElementProperty<Self, [FileType]>(
        "droppedFileTypes", layer: .native, cleared: false)

    /// Files the user dropped on the view, those of the kinds it takes.
    public static let filesDropped = ElementEvent<Self, [ChosenFile]>("filesDropped", layer: .native)

    /// A drag that started on the view ended, wherever it ended.
    public static let dragEnded = ElementEvent<Self, Void>("dragEnded", layer: .native)

    /// The user threw the view away and it has left the room that holds it: the way it went, and how fast the
    /// hand let it go, in points a second.
    public static let dismissed = ElementEvent<Self, (ScreenDirection, Point)>("dismissed", layer: .stateUI)

    /// The hand took the view by its own drag - `true` - or let it go: lifted, taken away, thrown, or the drag
    /// gone from the view - `false`. What `ControlState.dragging` follows.
    public static let heldChanged = ElementEvent<Self, Bool>("heldChanged", layer: .stateUI)

    /// Where the view's layout puts it, read by its key, `\.layoutFrame`: its destination, whether or not it
    /// has come there. Eight numbers - x, y, width, height, the window's x and y, and the safe area's x and y - of
    /// which the key takes its space's.
    public static let layoutFrame = ElementProperty<Self, [Double]>("layoutFrame", layer: .native)

    /// The rectangle around what is drawn of the view, read by its key, `\.presentationFrame`: on its way to
    /// its place, and under its own transform. The same eight numbers.
    public static let presentationFrame = ElementProperty<Self, [Double]>("presentationFrame", layer: .native)

    /// Which column of a Grid the view sits in.
    public static let gridColumn = ElementProperty<Self, Thresholds<Int>>("gridColumn", layer: .stateUI, travels: false)

    /// How many columns of a Grid the view spans.
    public static let gridColumnSpan = ElementProperty<Self, Thresholds<Int>>(
        "gridColumnSpan", layer: .stateUI, travels: false)

    /// Which row of a Grid the view sits in.
    public static let gridRow = ElementProperty<Self, Thresholds<Int>>("gridRow", layer: .stateUI, travels: false)

    /// How many rows of a Grid the view spans.
    public static let gridRowSpan = ElementProperty<Self, Thresholds<Int>>("gridRowSpan", layer: .stateUI, travels: false)

    /// A long press: the user held the view down - pressed and kept still - as long as the view waits for one.
    public static let longPressed = ElementEvent<Self, Void>("longPressed", layer: .native)

    /// How long a press stands still before it is a long press, in milliseconds; unwritten, the platform's own.
    public static let longPressDuration = ElementProperty<Self, Double>(
        "longPressDuration", layer: .structure, travels: false, cleared: false)

    /// How the view uses the width its layout offers.
    public static let horizontalAlignment = ElementProperty<Self, HorizontalAlignment>(
        "horizontalAlignment", layer: .native)

    /// The space kept outside the view, between it and its neighbors.
    public static let margin = ElementProperty<Self, Insets>("margin", layer: .native, moves: .spacing)

    /// How the view comes onto the place its layout gives it; where it says none, as the layout says for every
    /// child (`LayoutElementContract.layoutBodies`).
    public static let layoutBody = ElementProperty<Self, LayoutBody>("layoutBody", layer: .stateUI, travels: false)

    /// How the view stands on the page now: its layout's rectangle, the drawn one, and how it is drawn.
    public static let presentationSample = ElementAct<Self, Void, PresentationSample>(
        "presentationSample", layer: .stateUI)

    /// How the view comes and goes as the tree gains and drops it: the effect its entry comes from and the one
    /// its exit goes to.
    public static let transition = ElementProperty<Self, Transition>("transition", layer: .stateUI, travels: false)

    /// What the view's presentation is shared by on its page: the number its `transitionID(_:)` crosses as. A view
    /// leaving and a view entering of one such number, in one scope, are drawn as one.
    public static let transitionID = ElementProperty<Self, Int>("transitionID", layer: .stateUI, travels: false)

    /// Where the view's transition id meets another: the number its `transitionScope(_:)` crosses as; none, its
    /// whole page.
    public static let transitionScope = ElementProperty<Self, Int>("transitionScope", layer: .stateUI, travels: false)

    /// How many pointers a pan must have.
    public static let panTouchCount = ElementProperty<Self, Int>(
        "panTouchCount", layer: .structure, travels: false, cleared: false)

    /// The view is being dragged: the phase, how far across and down since the
    /// pan began, how fast, a second, and where the press is now, in the view's
    /// own points.
    public static let panUpdated = ElementEvent<Self, (GesturePhase, Point, Point, Point)>(
        "panUpdated", layer: .native)

    /// What the user's hand moves on the view, and how: numbers of states the host holds under the hand, moves and
    /// lets go by.
    public static let interaction = ElementProgram<Self, Interaction>("interaction", layer: .stateUI)

    /// Two fingers moved apart or together: the phase, the scale since the
    /// pinch began, the pinch's center as a fraction of the view, and how fast
    /// the scale changes, a second.
    public static let pinchUpdated = ElementEvent<Self, (GesturePhase, Double, Point, Double)>(
        "pinchUpdated", layer: .native)

    /// Two fingers turned: the phase, how far since they began, in degrees
    /// clockwise, and how fast, in degrees a second.
    public static let rotationUpdated = ElementEvent<Self, (GesturePhase, Double, Double)>(
        "rotationUpdated", layer: .native)

    /// A pointer moved over the view, where the platform says where.
    public static let pointerMoved = ElementEvent<Self, Point?>("pointerMoved", layer: .native)

    /// A pointer button went down over the view, where the platform says where.
    public static let pointerPressed = ElementEvent<Self, Point?>("pointerPressed", layer: .native)

    /// A pointer button came up over the view, where the platform says where.
    public static let pointerReleased = ElementEvent<Self, Point?>("pointerReleased", layer: .native)

    /// Which ways a swipe on the view is listened for.
    public static let swipeDirections = ElementProperty<Self, ScreenDirections>(
        "swipeDirections", layer: .structure, cleared: false)

    /// How far a swipe must travel to count, in device units.
    public static let swipeThreshold = ElementProperty<Self, Double>(
        "swipeThreshold", layer: .structure, travels: false, cleared: false)

    /// The view was swiped, the one dominant direction it went.
    public static let swiped = ElementEvent<Self, ScreenDirection>("swiped", layer: .native)

    /// How many taps in a row a tap on the view takes.
    public static let tapCount = ElementProperty<Self, Int>(
        "tapCount", layer: .structure, travels: false, cleared: false)

    /// A quick run of taps on the view is one tap, its first: the rest of the run is no tap - an item a layout
    /// opens, opened once by a double-click.
    public static let takesOneTapPerRun = ElementProperty<Self, Bool>(
        "takesOneTapPerRun", layer: .structure, travels: false, cleared: false)

    /// The view was tapped.
    public static let tapped = ElementEvent<Self, Void>("tapped", layer: .native)

    /// How the view uses the height its layout offers.
    public static let verticalAlignment = ElementProperty<Self, VerticalAlignment>(
        "verticalAlignment", layer: .native)

    /// The room this child asks of its split view along the split's axis; one share when absent.
    public static let splitLength = ElementProperty<Self, GridLength>("splitLength", layer: .stateUI)

    /// The tier's own members.
    public static let members: [any ContractMember] = [allowsDrop, area, dragEntered, dragExited, dragStarting, dragText, textDropped, droppedFileTypes, dragEnded, dismissed, filesDropped, heldChanged, gridColumn, gridColumnSpan, gridRow, gridRowSpan, longPressed, longPressDuration, horizontalAlignment, interaction, isDraggable, localDragScope, margin, panTouchCount, panUpdated, layoutBody, layoutFrame, pinchUpdated, pointerMoved, pointerPressed, pointerReleased, presentationFrame, presentationSample, rotationUpdated, swipeDirections, swipeThreshold, swiped, splitLength, takesOneTapPerRun, tapCount, tapped, transition, transitionID, transitionScope, verticalAlignment]
}
