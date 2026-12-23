// The gallery's styles: what a control asked for by name looks like.
//
// A style with no key applies to every control of its type: every button the
// gallery shows wears its violet, and every field lets the panel behind it
// through. Every other control keeps its platform's own look.
//
// Every color comes through `Palette`, one name per job.
//
// WHAT IS NOT HERE:
//
//   - No font family. The gallery ships no fonts, and naming a family that is
//     not installed is a way to get a different font on every platform.
//   - Nothing a Style cannot NAME: a shadow is a property of the view that
//     casts it, a page's appearance is what its view says of it, and the bars of
//     NavigationStack and TabView are written on the arrangement itself.

import StateUI

extension StyleKey where Target == Text {
    /// A page's own name for itself.
    static let headline = StyleKey("Headline")
    /// A quotation, set apart from the text around it.
    static let quote = StyleKey("Quote")
    /// The same quotation, louder.
    static let quoteLoud = StyleKey("QuoteLoud")
    /// The words of a row of the gallery's menu.
    static let menuRowText = StyleKey("MenuRowText")
}

extension StyleKey where Target == ZStack {
    /// A sample's working area.
    static let card = StyleKey("Card")
    /// A page's panel.
    static let panel = StyleKey("Panel")
}

extension StyleKey where Target == Stack {
    /// A group of rows.
    static let rowGroup = StyleKey("RowGroup")
}

// listing: AppStyles.linkKeys
extension StyleKey where Target == Link {
    /// A link in a box of its own.
    static let boxed = StyleKey("Boxed")
}

extension StyleKey where Target == Button {
    /// An action as its words alone, with no box of its own.
    static let wordsAlone = StyleKey("WordsAlone")
}
// listing: end

extension StyleKey where Target == Button {
    /// A row of a list: a button showing content of its own.
    static let listRow = StyleKey("ListRow")

    /// A row of the gallery's menu: a button showing content of its own.
    static let menuRow = StyleKey("MenuRow")

    /// A button that is only its icon.
    static let iconButton = StyleKey("IconButton")

    /// A button showing the picture of saving, a lock while it is disabled.
    static let picturedSave = StyleKey("PicturedSave")
}

extension StyleKey where Target == RatingBar {
    /// A rating of four stars.
    static let fourStars = StyleKey("FourStars")
}

/// The application's styles, as the sheet the differ resolves against.
@MainActor
enum AppStyles {
    /// Built once, as the application is made, and never sent: the differ
    /// merges each style into the controls it applies to, so what crosses is a
    /// control with its values already on it.
    static var sheet: StyleSheet { sheet(barsInOwnLook: false) }

    /// The sheet, the bars' buttons in the gallery's own look where
    /// `barsInOwnLook` (Appearance ▸ The bars' buttons).
    static func sheet(barsInOwnLook: Bool) -> StyleSheet {
        StyleSheet {
            // MARK: Text

            // listing: AppStyles.sample
            // A page's own name for itself. Tight tracking, because a large
            // size at the default spacing reads loose.
            Style<Text>(.headline)
                .font(.size(32).weight(.bold))
                .letterSpacing(-0.5)
                .alignment(horizontal: .center)
                .textAlignment(horizontal: .center)

            // A PAIR, and the second is written from the first: everything
            // about the shape of a quotation is stated once here, and
            // "QuoteLoud" adds the one property that makes it loud. The Styles
            // sample draws both, one under the other.
            Style<Text>(.quote)
                .textColor(Palette.subtle)
                .font(.size(17).attributes(.italic))
                .letterSpacing(0.3)
                .textAlignment(horizontal: .center)

            Style<Text>(.quoteLoud)
                .basedOn(.quote)
                .textColor(Palette.accent)
            // listing: end

            // MARK: Buttons

            // A style for a control the application registers with its host: a
            // style resolves on THIS side by the node type `RatingBar()`
            // makes, and `rating` comes from the protocol the control and its
            // style both wear - so the host receives a control with the values
            // already on it. Keyed, so only the bar that asks wears it; the
            // control is Samples/Interop/RatingBar.swift.
            Style<RatingBar>(.fourStars)
                .rating(4)
                .background(Palette.selected)

            // listing: AppStyles.sample
            // Every button the gallery shows wears its violet - a style with no
            // key is every button's - in its platform's shape: on Apple's
            // platforms, Windows and the Web a capsule while it stands on one
            // line - its corners half a one-line button's height, kept as its
            // words wrap taller - rounded everywhere else; and
            // lower on the desktops and the Web, where a pointer presses it.
            // Held down on a phone or a tablet, it grows a breath and lights
            // up, under its own motion; elsewhere it presses as the
            // platform's own button does.
            Style<Button>()
                .textColor(Palette.onAccent)
                .background(Palette.accent)
                .lineWidth(0)
                #if APPKIT
                .shape(.roundedRectangle(15))
                #elseif UIKIT
                .shape(.roundedRectangle(21))
                #elseif WINUI
                .shape(.roundedRectangle(16))
                #elseif WEB
                .shape(.roundedRectangle(18))
                #else
                .shape(.roundedRectangle(10))
                #endif
                #if APPKIT || WINUI || GTK || WEB
                .padding(horizontal: 16, vertical: 6)
                #elseif UIKIT
                .padding(horizontal: 22, vertical: 10)
                #else
                .padding(horizontal: 16, vertical: 11)
                #endif
                #if UIKIT || ANDROID
                .controlState(.pressed) { $0
                    .scale(1.05)
                    .background(Palette.accentLit)
                }
                #endif
                .controlState(.disabled) { $0
                    .textColor(Palette.disabled)
                    .background(Palette.outline)
                }

            // A button's role chooses a style over the one above: it says
            // only what the role changes. The main action keeps the violet;
            // the way out steps back, and what destroys something is red -
            // each lit in its own color while held down on a phone or a
            // tablet.
            Style<Button>(role: .cancel)
                .textColor(Palette.text)
                .background(Palette.selected)
                #if UIKIT || ANDROID
                .controlState(.pressed) { $0.background(Palette.selectedLit) }
                #endif
            Style<Button>(role: .destructive)
                .textColor(Palette.danger)
                .background(Palette.dangerWash)
                #if UIKIT || ANDROID
                .controlState(.pressed) { $0.background(Palette.dangerWashLit) }
                #endif

            // A picture, its size and its room, for every button asking for
            // this style by its key; a disabled one shows another.
            Style<Button>(.picturedSave)
                .icon(.save)
                .iconSize(20)
                .iconSpacing(6)
                .controlState(.disabled) { $0.icon(.lock) }

            // A picker's presentation chooses a style as a button's role
            // does: the selected segment in the gallery's violet.
            Style<Picker>(kind: .segmented)
                .tint(Palette.accent)
            // listing: end

            Style<Button>(.iconButton)
                .opacity(1)
                .stroke(.transparent)
                .lineWidth(0)
                .shape(.roundedRectangle(10))
                .minimumHeight(44)
                .minimumWidth(44)
                .controlState(.disabled) { $0
                    .opacity(0.4)
                }

            // MARK: Fields

            // A field lets the panel behind it through, lit a breath, where
            // the platform's own ground stands dark on it.
            Style<TextField>()
                .background(Palette.field)
            Style<TextEditor>()
                .background(Palette.field)
            Style<SearchField>()
                .background(Palette.field)

            // MARK: The menu's rows
            //
            // A menu row is a button showing content of its own, so it takes a
            // button's style: flat, with no outline and no padding of its own -
            // its content keeps the row's room. What it does NOT take is a control state saying which row
            // you are on: the application holds the section, so the row that is
            // current writes its fill ON TOP of this style - see
            // Gallery/Views/MenuRow.swift, and the rule that a control's own
            // value wins over its style, per property.

            Style<Button>(.menuRow)
                .shape(.roundedRectangle(8))
                .background(.transparent)
                .lineWidth(0)
                .padding(0)
                .controlState(.pressed) { $0
                    .background(Palette.hovered)
                }

            Style<Text>(.menuRowText)
                .alignment(vertical: .center)

            // MARK: Lists

            // A list's rows stand in one rounded group, shaded and edged as a
            // sample's panel is; a row lights up under the pointer, and more
            // while it is pressed - as a button is, out as the press leaves it.
            Style<Stack>(.rowGroup)
                .background(Palette.shade)
                .stroke(Palette.edge)
                .lineWidth(1)
                .shape(.roundedRectangle(12))
                .clipsContent(true)

            // listing: AppStyles.links
            // An action as its words alone: no box, the gallery's accent, dimmed while it cannot be chosen.
            Style<Button>(.wordsAlone)
                .background(.transparent)
                .lineWidth(0)
                .padding(0)
                .textColor(Palette.accent)
                .controlState(.disabled) { $0.opacity(0.4) }

            // A link in a box: the gallery's accent under its words.
            Style<Link>(.boxed)
                .background(Palette.accent)
                .textColor(Palette.onAccent)
                .shape(.roundedRectangle(8))
                .padding(horizontal: 14, vertical: 8)
                .controlState(.disabled) { $0.opacity(0.4) }
            // listing: end

            // A row fills its line: lit edge to edge, its group rounding the corners.
            Style<Button>(.listRow)
                .background(.transparent)
                .lineWidth(0)
                .padding(0)
                .shape(.rectangle)
                .controlState(.pressed) { $0
                    .background(Palette.selected)
                }
                .controlState(.hovered) { $0
                    .background(Palette.hovered)
                }

            // MARK: Shapes

            // The panel a sample stands in lets the window through, darkened a
            // breath and edged by a hairline, as its code does.
            Style<ZStack>(.panel)
                .background(Palette.shade)
                .stroke(Palette.edge)
                .lineWidth(1)
                .shape(.roundedRectangle(12))
                .clipsContent(true)

            // A card within it fills nothing: an outline and its corners mark
            // it, and a card that sets a background of its own - a color, or
            // a gradient like the home page's - shows it. What a card holds is
            // cut to its corners: a picture reaches them.
            Style<ZStack>(.card)
                .stroke(Palette.outline)
                .lineWidth(1)
                .shape(.roundedRectangle(12))
                .clipsContent(true)

            // MARK: The bars

            if barsInOwnLook {
                barStyles
            }
        }
    }

    /// The bars' buttons in the gallery's own look.
    @StyleBuilder
    private static var barStyles: [AnyStyle] {
        // listing: AppStyles.bars
        // Where the host draws the bars' buttons itself - the Web - each
        // group stands in a light rounded box in a fine outline, its buttons
        // inset from it, a button standing alone in one of its own; its
        // buttons' words semibold, each a shade darker under the pointer and
        // pressed.
        Style<ToolbarGroup>(.toolbarGroup)
            .background(Palette.barItem)
            .shape(.roundedRectangle(12))
            .stroke(Palette.barItemEdge)
            .lineWidth(1)
            .padding(3)
            .spacing(2)
            .controlState(.hovered) { $0.stroke(Palette.barItemEdgeLit) }

        Style<Button>(.toolbarButton)
            .font(.weight(.semibold))
            .shape(.roundedRectangle(9))
            .controlState(.hovered) { $0.background(Color(light: .black, dark: .white).opacity(0.06)) }
            .controlState(.pressed) { $0.background(Color(light: .black, dark: .white).opacity(0.12)) }

        // At a page's foot the actions' words stand regular, the rest as above.
        Style<Button>(.toolbarButton(.bottom))
            .font(.weight(.regular))

        Style<Text>(.toolbarText)
            .textColor(Palette.subtle)
        Style<Text>(.toolbarText(.bottom))
            .font(.weight(.regular))
        Style<Label>(.toolbarLabel)
            .textColor(Palette.accent)
        Style<Label>(.toolbarLabel(.bottom))
            .font(.weight(.semibold))

        Style<Toggle>(.toolbarToggle)
            .font(.weight(.semibold))
            .shape(.roundedRectangle(9))
            .controlState(.hovered) { $0.background(Color(light: .black, dark: .white).opacity(0.06)) }
        // listing: end
    }
}
