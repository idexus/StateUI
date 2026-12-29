// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI

extension ControlDictionary {
    /// The guides of how an element looks: its style, its ground and outline, its picture, and a shape's drawing.
    /// Design: docs/design/contracts/dictionary.md#guides
    static let tierLookGuides: [Guide] = [
        (StyledElementContract.self, #"""
            ## A look with a name

            A look used more than once is a style in the application's sheet. `Style<Button>()` dresses every button by itself;
            one with a key dresses those that ask for it by `.style(_:)`:

            ```swift
            extension StyleKey where Target == Button {
                static let quiet = StyleKey("Quiet")
            }

            @MainActor
            enum Styles {
                static var sheet: StyleSheet {
                    StyleSheet {
                        Style<Button>()
                            .shape(.roundedRectangle(8))
                        Style<Button>(.quiet)
                            .background(.transparent)
                            .textColor(.text.opacity(0.6))
                            .controlState(.pressed) { $0.opacity(0.5) }
                    }
                }
            }

            struct Offer: View {
                @State private var answer = ""

                var body: some View {
                    HStack {
                        Button("Accept") { answer = "accepted" }
                        Button("Not now") { answer = "refused" }
                            .style(.quiet)
                    }
                    .spacing(8)
                }
            }
            ```

            The sheet does nothing until the application installs it, `application.styles = Styles.sheet` ([style
            sheets](../../interface/styles-and-drawing.md#style-sheets)). That line is what is missing when a style is not seen.

            ## What wins

            | Written | Wins over |
            | --- | --- |
            | on the control's [state](../../interface/styles-and-drawing.md#control-states), while it is in it | everything below |
            | on the control | every style |
            | in the style it asks for by key | the styles of its role and its type, which it then does not wear at all |
            | in `Style<Button>(role: .destructive)`, for a button of that role | the style of its type |
            | in `Style<Button>()` | the platform's look |

            So a keyed style that should keep the type's look says what it shares, or `.basedOn(_:)` another key.
            `.style(.platform)` is the platform's own look with nothing of the sheet, and `.style(nil)` the type's style again.

            A key is typed by its control: `.style(.quiet)` on a `Toggle` does not compile. A view of yours made of others has
            no style; give it a parameter.
            """#),

        (BackgroundElementContract.self, #"""
            ## What it stands on

            A background is a color, a gradient, a blur of what lies behind, or the platform's glass, cut to the element's
            [shape](BorderElement.md):

            ```swift
            VStack {
                Text("Saved")
                    .padding(12)
                    .background(Color(light: .gold, dark: .indigo))
                VStack { Text("Over a photo") }
                    .padding(12)
                    .background(.blur(.thin))
                    .shape(.roundedRectangle(12))
                VStack { Text("Morning") }
                    .padding(12)
                    .background(.linearGradient([GradientStop(.gold, 0), GradientStop(.tomato, 1)]))
                    .shape(.capsule)
            }
            .spacing(8)
            ```

            Give a color a dark half, or take one that follows the theme, `.accent`. From a state, `.background($color)`, it
            animates to each new color; a state of a `Material` changes at once. `.background(.transparent)` takes away the
            ground a style or the platform gave.

            The page's own ground, behind the bars and beside a narrow content, is `.pageBackground` ([Page](../Page.md)); a
            window's is `window.background`. A region that is only its material is a [Surface](../Surface.md).

            ## Where platforms differ

            - Put a gradient, a blur or glass on a layout, as above. On a text or a control most platforms show one plain color
              of it.
            - On Windows a layout uses in-app acrylic for a blur. Glass uses its fallback blur thickness.
              When Windows cannot draw acrylic, the panel uses the material's fallback color.
            - Android and GNOME show the theme's color at the blur's opacity. The Web draws a blur for glass.
            - On Windows an [Image](../Image.md) and a shape have no ground around them, and on every platform but the Web the
              items of a page's bar keep the platform's.
            """#),

        (BorderElementContract.self, #"""
            ## The box

            A layout, a scroller, a button and a field draw a box of their own: a shape, an outline on it, and the
            [background](BackgroundElement.md) that fills it. A card is the layout itself, with nothing around it:

            ```swift
            VStack {
                Text("Cheese").font(.headline)
                Text("Aged twelve months")
            }
            .spacing(4)
            .padding(14)
            .background(Color(light: .white, dark: .black))
            .shape(.roundedRectangle(12))
            .stroke(.lightGray)
            .lineWidth(1)
            ```

            | Shape | Is |
            | --- | --- |
            | `.rectangle`, unless said | square corners |
            | `.roundedRectangle(12)` | corners of 12 points, and never more than half the shorter side |
            | `.capsule` | round ends at any size: a tag, a pill |
            | `.ellipse` | an oval; a circle where the sides are equal |

            The outline is drawn inside the box and moves nothing in it: keep the words off it with `.padding`. Nothing is
            outlined without a `.stroke`, and `.lineWidth(0)` takes away the frame a platform draws round a button or a field.
            From a state, `.stroke($color)` and `.lineWidth($width)` animate.

            A shape cuts the background, not what the layout holds. A picture still shows its corners until the layout says
            `.clipsContent(true)` ([LayoutElement](LayoutElement.md)). A dashed outline is a [Rectangle](../Rectangle.md)'s.

            ## Where platforms differ

            - A Mac's search field keeps its own frame. A switch and a check box draw themselves everywhere: a box is for a
              toggle of `.kind(.button)`.
            - The items of a page's bar take a box on the Web alone.
            """#),

        (PaddingElementContract.self, #"""
            ## Room inside

            Padding is the room between an element's edge and what it holds; the [margin](View.md) is the room outside, between
            it and its neighbors. With a background the difference shows: padding is painted, a margin is not.

            ```swift
            VStack {
                Text("Room inside")
                    .padding(16)
                    .background(.lightGray)
                Text("Room outside")
                    .margin(16)
                    .background(.lightGray)
            }
            ```

            | Written | Leaves |
            | --- | --- |
            | `.padding(16)` | 16 points on each side |
            | `.padding(horizontal: 16, vertical: 8)` | the same at the start and the end, and above and below |
            | `.padding(start: 16, top: 8, end: 0, bottom: 8)` | each side its own; the start is where words begin |

            Written twice, the later wins and nothing is added up. From a state it is an `Insets`, `.padding($room)`, which
            animates; one side of it is the state's field, `$room.top`.

            A picture, a shape and a slider take none, which does not compile: put them in a stack that does.

            ## Where platforms differ

            - A switch and a check box take none; a toggle of `.kind(.button)` does.
            - The items of a page's bar take padding on the Web alone.
            """#),

        (TintElementContract.self, #"""
            ## One color of its own

            A tint is the color a control draws its own marks in: the track of a switch that is on, the filled part of a slider,
            a spinner. Unsaid it is the accent in force, so say one only where it means something:

            ```swift
            @State var level = 0.8
            @State var armed = true

            VStack {
                Toggle("Alarm", isOn: $armed).kind(.checkbox).tint(.firebrick)
                Slider($level).tint(level > 0.7 ? .firebrick : .accent)
                ProgressBar(level).tint(.green)
                Image(.star).tint(.gold)
            }
            .spacing(12)
            ```

            On an [Image](../Image.md) it colors the platform's icon; a picture of yours keeps its colors. One color for the
            whole application is `application.accentColor` ([theme values](../../interface/styles-and-drawing.md#theme-values)).
            A button's color is its `.background`.

            ## Where platforms differ

            - A Mac draws a spinner, a progress bar and a switch in the accent its user chose; a check box and a slider take a
              tint.
            - Android tints a check box, and not yet a switch or a toggle's button.
            - A picker takes none on GNOME and on the Web.
            """#),

        (ContentModeElementContract.self, #"""
            ## A drawing and its room

            When a picture and the room it is given have different shapes, something gives way:

            | Mode | What it does |
            | --- | --- |
            | `.fit`, unless said | shows all of it, with room left on two sides |
            | `.fill` | covers the room and is cut where it is too long |
            | `.stretch` | covers the room and changes its proportions |
            | `.center` | sits in the middle at its own size |

            ```swift
            @State var mode = ContentMode.fit

            VStack {
                Image("landscape.jpg")
                    .contentMode($mode)
                    .width(120)
                    .height(120)
                    .background(.lightGray)
                HStack {
                    Button("Fit") { mode = .fit }
                    Button("Fill") { mode = .fill }
                }
                .spacing(8)
            }
            .spacing(12)
            ```

            It shows once the room is bounded both ways, by a `.width` and a `.height` or by the layout. It works the same on a
            shape drawn to its own numbers, a [Path](../Path.md) or a [Polygon](../Polygon.md), and on a [Button](../Button.md)
            for the picture it shows.

            ## Where platforms differ

            - A Mac's button has no `.fill`: it fits its picture.
            """#),

        (IconElementContract.self, #"""
            ## Which picture

            The picture beside words is a file of yours, `"inbox.png"`, or one of the platform's own icons, `.save`
            ([Image](../Image.md) lists them). Where it is written follows from what it belongs to:

            | Of | Write |
            | --- | --- |
            | a button, a toggle, a link, a [menu](../Menu.md), a picker's value | `Label("Save", icon: .save)` in its `label:` ([Label](../Label.md)) |
            | a toggle, another one while it is off | `Label("Lock", icon: locked ? .lock : .unlock)` |
            | a page: its tab, its mark in a sidebar | `.pageIcon("notes.png")` |
            | every link of the application | `Style<Link>().icon(.link)` |

            ```swift
            struct Note: View {
                @State private var said = "A note"

                var body: some View {
                    VStack {
                        Text(said)
                        Button {
                            said = "Saved"
                        } label: {
                            Label("Save", icon: .save)
                        }
                        Menu {
                            Button("Rename") { said = "Renamed" }
                            Button("Archive") { said = "Archived" }
                        } label: {
                            Label("More", icon: .more)
                        }
                    }
                    .spacing(8)
                    .pageIcon(.edit)
                }
            }
            ```

            The words are said even where the picture is alone, by [`.shows(.iconOnly)`](TextAndIconElement.md): a screen
            reader reads them, and a menu shows them.

            ## Where platforms differ

            - Android's and GNOME's menus show words alone.
            - A switch and a check box show no picture on any platform: a toggle's is on its button, in a menu and on a bar.
            """#),

        (IconPlacementElementContract.self, #"""
            ## Where the picture stands

            The [Label](../Label.md) of a button, a toggle, a link or a menu in content says on which side of the words its picture is, how far
            from them and how large. A style, [installed](../../interface/styles-and-drawing.md#style-sheets) once, says it for
            all of them:

            ```swift
            @MainActor
            enum Tools {
                static var sheet: StyleSheet {
                    StyleSheet {
                        Style<Button>()
                            .iconSize(18)
                            .iconSpacing(6)
                    }
                }
            }

            struct Bar: View {
                @State private var said = ""

                var body: some View {
                    HStack {
                        Button {
                            said = "Copied"
                        } label: {
                            Label("Copy", icon: .copy)
                        }
                        Button {
                            said = "Shared"
                        } label: {
                            Label("Share", icon: .share).iconSide(.top).iconSize(28)
                        }
                    }
                    .spacing(8)
                }
            }
            ```

            Sides are `.start` and `.end`, which follow the writing direction, `.top` and `.bottom`; `.automatic`, unless said,
            is before the words. `.iconSize(18)` puts the picture in a square of 18 points. Say it for a row of tools: unsaid,
            each platform sizes the picture by itself.

            A menu's entry and a bar's item place the picture their own way, whatever is said here.

            ## Where platforms differ

            - A switch and a check box have no picture to place: this is for a toggle of `.kind(.button)`.
            """#),

        (TextAndIconElementContract.self, #"""
            ## Words, picture, or both

            | `.shows(_:)` | Shows |
            | --- | --- |
            | `.automatic`, unless said | both on a page; the picture alone on a bar |
            | `.textAndIcon` | both |
            | `.iconOnly` | the picture |
            | `.textOnly` | the words |

            ```swift
            struct Editor: View {
                @State private var saves = 0
                @State private var wide = true

                private var save: Button {
                    Button {
                        saves += 1
                    } label: {
                        Label("Save", icon: .save)
                    }
                }

                var body: some View {
                    VStack {
                        save.shows(wide ? .textAndIcon : .iconOnly).tooltip("Save the note")
                        Toggle("Show words", isOn: $wide)
                        Text("Saved \(saves) times")
                    }
                    .spacing(8)
                    .toolbar { save.shows(.textAndIcon) }
                }
            }
            ```

            Words out of sight still name the control to a screen reader, so write them as you would to be read. A button of
            words alone, with nothing in its picture's place, is what you see when the label's `icon:` is nil: there is nothing
            else to show. On a switch or a check box `.iconOnly` leaves the control alone, its words said and unseen.

            ## Where platforms differ

            - On a bar an iPhone and an iPad show the picture or the words, never both, and so does a segment of a picker. A
              Mac's user decides for the whole toolbar, and an upright Android phone keeps the picture.
            - A browser's picker holds words alone.
            """#),

        (ShapeContract.self, #"""
            ## The line along it

            A shape's outline takes what it is painted with, its width, its dashes and its ends. Without a `.stroke` there is no
            outline, whatever its width:

            ```swift
            VStack {
                Line(from: Point(x: 0, y: 0), to: Point(x: 200, y: 0))
                    .stroke(.gray)
                    .lineWidth(2)
                    .dash([4, 2])
                Rectangle()
                    .stroke(.accent)
                    .lineWidth(6)
                    .lineCap(.round)
                    .dash([3, 2])
                    .width(200)
                    .height(80)
            }
            .spacing(16)
            ```

            Dashes and gaps count in widths of the line: `.dash([4, 2])` on a line 2 points wide is a dash of 8 and a gap of 4.
            `.dashPhase($phase)` moves the pattern along, animated by its state: a selection's marching line.

            | `.lineCap` | An open end is |
            | --- | --- |
            | `.flat`, unless said | cut off at the point |
            | `.round` | rounded beyond it |
            | `.square` | squared off beyond it |

            ## Turned, or drawn turned

            `.geometryTransform(.skew(20, 0))` changes the drawing before it is painted, and its line with it. `.rotation` and
            `.transform` turn what is already painted ([several steps in one](VisualElement.md#several-steps-in-one)). Neither
            moves the neighbors.

            A shape draws in the room it is given. A stack gives a child the height it asks for, and a rectangle, a capsule and
            an ellipse ask for none: say their `.height` there.
            """#),

        (FilledShapeContract.self, #"""
            ## What is inside

            `.fill` paints the inside with a color, a gradient, a blur of what lies behind, or glass. A shape with neither a
            `.fill` nor a `.stroke` shows nothing:

            ```swift
            @State var color = Color.steelBlue

            VStack {
                Ellipse()
                    .fill(.radialGradient([GradientStop(.gold, 0), GradientStop(.tomato, 1)]))
                    .width(80)
                    .height(80)
                Rectangle()
                    .fill($color)
                    .cornerRadius(8)
                    .height(40)
                Button("Warmer") { color = .tomato }
            }
            .spacing(12)
            ```

            From a state of a `Color`, as here, the fill animates to each new one. `.background` is not the same: it paints the
            rectangle the shape stands in, around the figure.

            ## Where platforms differ

            - Windows fills the figure with in-app acrylic for a blur, using the material's fallback color when
              acrylic is unavailable. Windows and the Web use the fallback blur thickness for glass.
            - Android and GNOME show the theme's color at the blur's opacity.
            """#),

        (CorneredShapeContract.self, #"""
            ## Where two lines meet

            | `.lineJoin` | The corner |
            | --- | --- |
            | `.miter`, unless said | comes to a point |
            | `.round` | is rounded |
            | `.bevel` | is cut off flat |

            ```swift
            let peak = [Point(x: 6, y: 60), Point(x: 40, y: 8), Point(x: 74, y: 60)]

            HStack {
                Polyline(peak).stroke(.steelBlue).lineWidth(10)
                Polyline(peak).stroke(.steelBlue).lineWidth(10).lineJoin(.round)
                Polyline(peak).stroke(.steelBlue).lineWidth(10).lineJoin(.bevel)
            }
            .spacing(16)
            ```

            It shows on a thick line. A sharp corner drawn to a point reaches far out of the shape: `.miterLimit(2)` cuts it off
            past two widths of the line. A round corner of a filled box is a [Rectangle](../Rectangle.md)'s `.cornerRadius`.
            """#),

        (PointsShapeContract.self, #"""
            ## An outline that crosses itself

            The points go into the initializer. Where the lines between them cross, `.fillRule` says what is inside:

            ```swift
            let star = [
                Point(x: 40, y: 0), Point(x: 64, y: 76), Point(x: 0, y: 28), Point(x: 80, y: 28), Point(x: 16, y: 76),
            ]

            HStack {
                Polygon(star).fill(.gold)
                Polygon(star).fill(.gold).fillRule(.nonzero)
            }
            .spacing(16)
            ```

            `.evenOdd`, unless said, leaves the middle of the star empty; `.nonzero` fills it. The outline is the same either
            way, and an outline that crosses nothing looks the same under both.

            A [Polygon](../Polygon.md) joins its last point to the first. A [Polyline](../Polyline.md) stays open, and a fill in
            it is painted as if it were joined.
            """#),
    ]
}
