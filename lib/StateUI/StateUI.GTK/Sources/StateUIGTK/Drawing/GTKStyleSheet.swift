// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// The host's rules for the whole display, each a class named for what it says, which a widget wears to take it.
/// Design: docs/design/platforms/gtk/drawing.md#a-widgets-own-box
@MainActor
enum GTKStyleSheet {
    private static var provider: UnsafeMutablePointer<GtkCssProvider>?
    private static var rules: [String: String] = [:]

    /// The rules giving libadwaita the application's accent, apart from the classes.
    private static var accentProvider: UnsafeMutablePointer<GtkCssProvider>?

    /// Gives libadwaita's accent colors `accent`, its own again where nil: as its 1.6 variables where `variables`,
    /// else as the named colors before them.
    static func accent(_ accent: GdkRGBA?, variables: Bool) {
        let provider = accentProvider ?? {
            let made = gtk_css_provider_new()!
            gtk_style_context_add_provider_for_display(
                gdk_display_get_default(), made.opaque, guint(GTK_STYLE_PROVIDER_PRIORITY_APPLICATION))
            accentProvider = made
            return made
        }()
        let sheet = accent.map { color in
            variables
                ? ":root { --accent-bg-color: \(css(color)); --accent-color: \(css(color)); }\n"
                : "@define-color accent_bg_color \(css(color));\n@define-color accent_color \(css(color));\n"
        } ?? ""
        gtk_css_provider_load_from_string(provider, sheet)
    }

    /// How many rules the sheet holds - what a test counts.
    static var ruleCount: Int { rules.count }

    /// The class giving a widget `insets` of room between its edge and its content, each side where it stands.
    static func padding(_ insets: InsetSides) -> String {
        let sides = [insets.top, insets.right, insets.bottom, insets.left].map { max(0, $0.isFinite ? $0 : 0) }
        let name = "stateui-padding-" + sides.map(named).joined(separator: "-")
        let room = sides.map { css($0) + "px" }.joined(separator: " ")
        // A menu button's and a split button's room is their buttons', which hold the words: a split button's arrow
        // keeps the theme's room across.
        let held = "menubutton.\(name), splitbutton.\(name) { padding: 0; }\n"
            + "menubutton.\(name) > button, splitbutton.\(name) > button { padding: \(room); }\n"
            + "splitbutton.\(name) > menubutton > button { padding-top: \(css(sides[0]))px; "
            + "padding-bottom: \(css(sides[2]))px; }\n"
        write(name, "padding: \(room);", states: held)
        return name
    }

    /// The class a button's content wears: the theme writes a button's words heavier, and what stands in a widget
    /// takes its font - the content's words stand at the weight a page's do.
    /// Design: docs/design/platforms/gtk/controls.md#a-buttons-content
    static var buttonContent: String {
        write("stateui-button-content", "font-weight: normal;")
        return "stateui-button-content"
    }

    /// The class a link's content wears besides a button's: the theme colors a link's words, and what stands in a
    /// widget takes its color - the content's words stand in the window's own.
    /// Design: docs/design/platforms/gtk/controls.md#a-buttons-content
    static var linkContent: String {
        write("stateui-link-content", "color: var(--window-fg-color);")
        return "stateui-link-content"
    }

    /// One device pixel on the content side of a page bar. The scroller shows its edge as rows pass it.
    static func barEdges(scale: Int32) -> String {
        let name = "stateui-bar-edges-\(scale)"
        let thickness = css(1 / Double(max(1, scale))) + "px"
        let line = "alpha(currentColor, 0.10)"
        let bar = "toolbarview.\(name)"
        write(name, "", states: """
            \(bar).undershoot-top scrolledwindow > undershoot.top {
              background: linear-gradient(to bottom, \(line) \(thickness), transparent \(thickness)); box-shadow: none;
            }
            \(bar).undershoot-bottom scrolledwindow > undershoot.bottom {
              background: linear-gradient(to top, \(line) \(thickness), transparent \(thickness)); box-shadow: none;
            }
            \(bar) > .top-bar.raised.border { box-shadow: 0 \(thickness) \(line); }
            \(bar) > .bottom-bar.raised.border { box-shadow: 0 -\(thickness) \(line); }

            """)
        return name
    }

    /// The class a toolbar standing in content wears: its action bar stands on the content's ground and takes the
    /// content's color, by the rule libadwaita writes for an action bar inside a toolbar view.
    /// Design: docs/design/platforms/gtk/pages.md#a-toolbar-standing-in-content
    static var toolbar: String {
        let band = ".stateui-toolbar > revealer > box"
        write("stateui-toolbar", "", states: """
            \(band) { background-color: transparent; color: inherit; box-shadow: none; padding-top: 6px; }
            \(band):backdrop { background-color: transparent; transition: none; }
            \(band):backdrop > * { filter: none; transition: none; }

            """)
        return "stateui-toolbar"
    }

    /// The class a bar of tabs standing by itself wears: the theme's ground of what floats, a popover's, under a shadow.
    /// Design: docs/design/platforms/gtk/controls.md#a-choices-picture
    static var floatingBar: String {
        write("stateui-floating-bar", """
            background-color: var(--popover-bg-color); color: var(--popover-fg-color); \
            box-shadow: 0 0 0 1px rgb(0 0 6 / 7%), 0 2px 8px 2px rgb(0 0 6 / 13%);
            """)
        return "stateui-floating-bar"
    }

    /// The class writing a flat button's words in the theme's color for destroying something.
    static var destructiveWords: String {
        write("stateui-destructive", "color: @destructive_color;")
        return "stateui-destructive"
    }

    /// The class squaring a split button's corners where it meets a neighbor in a linked box, as libadwaita squares
    /// a button's and a menu button's there.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    static var linkedSplit: String {
        let name = "stateui-linked-split"
        let split = ".linked:not(.vertical) > splitbutton.\(name)"
        let (first, arrow) = ("> button", "> menubutton > button")
        // A neighbor at its left, then one at its right: the half standing there, in each direction.
        let left = "\(split):dir(ltr):not(:first-child) \(first), \(split):dir(rtl):not(:last-child) \(arrow)"
        let right = "\(split):dir(ltr):not(:last-child) \(arrow), \(split):dir(rtl):not(:first-child) \(first)"
        write(name, "", states: """
            \(left) { border-top-left-radius: 0; border-bottom-left-radius: 0; margin-left: -1px; }
            \(right) { border-top-right-radius: 0; border-bottom-right-radius: 0; }

            """)
        return name
    }

    /// The class painting a bar with `background` - a color, or a gradient as CSS draws it over a bar `size`
    /// across - what stands on it in `foreground`; nil where neither is given.
    /// Design: docs/design/platforms/gtk/pages.md#the-bars-look
    static func bar(
        background: MemberValue?, over size: (width: Double, height: Double), foreground: GdkRGBA?
    ) -> String? {
        let painted = paint(background, over: size)
        guard painted != nil || foreground != nil else { return nil }
        var name = "stateui-bar"
        var body = ""
        if let painted {
            name += painted.name
            body += "background: \(painted.css); box-shadow: none; "
        }
        if let foreground {
            name += "-f" + hex(foreground)
            body += "color: \(css(foreground)); "
        }
        write(name, body)
        return name
    }

    /// A brush as a part of a class's name and as CSS over a box `size` across: a color, `-b` and its channels; a
    /// line's gradient, `-gl`, its angle and each stop's color `at` its place on CSS's line (`CSSGradientLine`); a
    /// point's gradient, `-gr`, a circle as far as the host layer's reach; nil for nothing.
    private static func paint(
        _ value: MemberValue?, over size: (width: Double, height: Double)
    ) -> (name: String, css: String)? {
        func placed(_ stops: [HostBrush.Stop], at places: [Double]) -> [(color: GdkRGBA, percent: Double)] {
            zip(stops, places).compactMap { stop, place in
                GTKBrush.rgba(stop.color).map { ($0, (place * 100_000).rounded() / 1000) }
            }
        }
        func written(_ stops: [(color: GdkRGBA, percent: Double)]) -> (name: String, css: String) {
            (stops.map { "-" + hex($0.color) + "at" + named($0.percent) }.joined(),
             stops.map { css($0.color) + " " + css($0.percent) + "%" }.joined(separator: ", "))
        }
        switch HostBrush(value) {
        case .none:
            return nil
        case .solid(let color):
            return GTKBrush.rgba(color).map { ("-b" + hex($0), css($0)) }
        case .linear(let from, let to, let stops):
            let line = CSSGradientLine(from: from, to: to, stops: stops, width: size.width, height: size.height)
            let angle = line.angle.map { ($0 * 1000).rounded() / 1000 }
            let run = written(placed(stops, at: line.places))
            return ("-gl" + (angle.map(named) ?? "") + run.name,
                    "linear-gradient(" + (angle.map { css($0) + "deg, " } ?? "") + run.css + ")")
        case .radial(let center, let radius, let stops):
            let reach = (HostBrush.reach(of: radius, width: size.width, height: size.height) * 1000).rounded() / 1000
            let (x, y) = ((center.x * size.width * 1000).rounded() / 1000, (center.y * size.height * 1000).rounded() / 1000)
            let run = written(placed(stops, at: stops.map(\.offset)))
            return ("-gr" + [reach, x, y].map(named).joined(separator: "-") + run.name,
                    "radial-gradient(circle \(css(max(reach, 0.001)))px at \(css(x))px \(css(y))px, " + run.css + ")")
        }
    }

    /// A number as a class's name writes it: a point as an underscore, a minus as `m`, an exponent's plus as `p` -
    /// a name a selector takes.
    private static func named(_ number: Double) -> String {
        css(number).replacing(".", with: "_").replacing("-", with: "m").replacing("+", with: "p")
    }

    /// The class drawing a button's box: its fill - a little fainter under the pointer and fainter again pressed,
    /// which the theme's own states would otherwise lose under it - its outline and its shape; nil where nothing is
    /// given.
    static func box(fill: GdkRGBA?, stroke: GdkRGBA?, lineWidth: Double?, shape: BoxShape?) -> String? {
        guard fill != nil || stroke != nil || lineWidth != nil || shape != nil else { return nil }
        var name = "stateui-box"
        var face = ""
        var corners: String?
        if let fill {
            name += "-f" + hex(fill)
            face += "background: \(css(fill)); box-shadow: none; "
        }
        if let stroke, let lineWidth {
            name += "-s" + hex(stroke) + "-w" + named(lineWidth)
            face += "border: \(css(lineWidth))px solid \(css(stroke)); "
        } else if let lineWidth {
            name += "-w" + named(lineWidth)
            face += "border: none; "
        }
        if let shape {
            let part: String
            (part, corners) = switch shape {
            case .rectangle: ("0", "0")
            case .roundedRectangle(let radius): (named(radius), css(radius) + "px")
            // GTK cuts corners wider than the box down alike, to half its shorter side: a capsule at any size.
            case .capsule: ("capsule", "9999px")
            // A share of the box's own sides, across and down: an oval.
            case .ellipse: ("oval", "50%")
            }
            name += "-r" + part
        }
        var states = ""
        // A menu button draws its box with the button it holds, GTK's documented node: the look goes there. A split
        // button wears it whole, its two buttons answering the pointer over it, the line between them drawn.
        // Design: docs/design/platforms/gtk/controls.md#a-buttons-box
        let menu = "menubutton.\(name)", split = "splitbutton.\(name)"
        let halves = ["\(split) > button", "\(split) > menubutton > button"]
        states += [menu, menu + ":hover", menu + ":active"].joined(separator: ", ")
            + " { background: none; border: none; box-shadow: none; }\n"
        states += "\(menu) > button { \(face)\(corners.map { "border-radius: \($0); " } ?? "")}\n"
        states += halves.joined(separator: ", ") + " { background: none; border: none; }\n"
        states += halves.map { $0 + ":hover" }.joined(separator: ", ") + " { background: alpha(currentColor, 0.1); }\n"
        states += halves.map { $0 + ":active" }.joined(separator: ", ") + " { background: alpha(currentColor, 0.2); }\n"
        states += "\(split) > separator { background: alpha(currentColor, 0.35); }\n"
        if let corners {
            let start = "\(corners) 0 0 \(corners)", end = "0 \(corners) \(corners) 0"
            states += "\(halves[0]):dir(ltr), \(halves[1]):dir(rtl) { border-radius: \(start); }\n"
            states += "\(halves[0]):dir(rtl), \(halves[1]):dir(ltr) { border-radius: \(end); }\n"
        }
        if var fill {
            let alpha = fill.alpha
            states += "\(split):hover, \(split):active { background: \(css(fill)); }\n"
            fill.alpha = alpha * Float(PressedFillArithmetic.underPointer)
            states += ".\(name):hover, \(menu) > button:hover { background: \(css(fill)); }\n"
            fill.alpha = alpha * Float(PressedFillArithmetic.pressed)
            states += ".\(name):active, \(menu) > button:active { background: \(css(fill)); }\n"
        }
        write(name, face + (corners.map { "border-radius: \($0); " } ?? ""), states: states)
        return name
    }

    /// The class filling a widget's box in `color`.
    static func fill(_ color: GdkRGBA) -> String {
        let name = "stateui-fill-" + hex(color)
        write(name, "background: \(css(color));")
        return name
    }

    /// The class drawing a widget's words in the color the theme names `name`.
    static func themed(_ name: String) -> String {
        let wearing = "stateui-themed-" + name.map { $0 == "_" ? "-" : String($0) }.joined()
        write(wearing, "color: @\(name);")
        return wearing
    }

    /// That color under the theme in force, for what a panel draws itself: a label wearing the class, never shown, made
    /// for each reading as the accent's is (`GTKEnvironment.accent`).
    static func color(themed name: String) -> GdkRGBA {
        let probe = gtk_label_new(nil)!
        g_object_ref_sink(probe)
        defer { g_object_unref(probe) }
        gtk_widget_add_css_class(probe, themed(name))
        var color = GdkRGBA()
        gtk_widget_get_color(probe, &color)
        return color
    }

    /// The class standing a sheet - libadwaita's dialog - on `color`, laid over the surface its sheet paints.
    static func sheetGround(_ color: GdkRGBA) -> String {
        let name = "stateui-sheet-ground-" + hex(color)
        let layer = "linear-gradient(\(css(color)), \(css(color)))"
        write(name, "", states: ".\(name) sheet { background-image: \(layer); }\n")
        return name
    }

    /// The class giving a control its tint: the color its `accent` - a node or a state of it, as a selector after
    /// the control's own - is filled in; its own words and marks where `accent` is nil.
    static func tint(_ color: GdkRGBA, on accent: String?) -> String {
        guard let accent else {
            let name = "stateui-tint-" + hex(color)
            write(name, "color: \(css(color));")
            return name
        }
        let name = "stateui-tint-" + hex(color) + "-" + String(accent.filter(\.isLetter))
        write(name, "", states: ".\(name)\(accent) { background-color: \(css(color)); }\n")
        return name
    }

    /// The class of a sidebar view whose sidebar stands beside the page: the sidebar's pane lets the window through -
    /// shaded a breath as GNOME shades where `shaded`, the platform's own; clear under a material of the tree's.
    static func sidebarBeside(shaded: Bool) -> String {
        let name = shaded ? "stateui-sidebar-shaded" : "stateui-sidebar-clear"
        let ground = shaded ? "alpha(@shade_color, 0.6)" : "transparent"
        write(name, "", states: ".\(name) > .sidebar-pane { background-color: \(ground); }\n")
        return name
    }

    /// The class drawing an editor's box as an entry's: faintly filled in its words' color, its corners rounded,
    /// ringed in the accent while it holds the focus, the text view on it clear.
    static var editor: String {
        let name = "stateui-editor"
        write(name, "background-color: alpha(currentColor, 0.1); border-radius: 6px; outline: 0 solid transparent;",
              states: ".\(name):focus-within { outline: 2px solid alpha(@accent_color, 0.5); outline-offset: -2px; }\n"
                + ".\(name) > textview, .\(name) > textview > text { background-color: transparent; }\n")
        return name
    }

    /// The class of an editor standing on a ground of its own: no box of the theme's - no fill, no corners, no ring -
    /// the text view on it clear.
    static var bareEditor: String {
        let name = "stateui-editor-bare"
        write(name, "outline: 0 solid transparent;",
              states: ".\(name) > textview, .\(name) > textview > text { background-color: transparent; }\n")
        return name
    }

    /// The class of a list or a grid: what stands under it shows behind its rows, and an item selected is shaded in
    /// the color of its words, as GNOME's sidebars shade theirs - no hue of the theme's own over the page. A row and
    /// a grid's child keep no padding of the theme's: an item stands where StateUI's spacing puts it.
    static var collection: String {
        let name = "stateui-collection"
        let selected = [".\(name) > row:selected", ".\(name) > child:selected"]
        write(name, "background: none;",
              states: ".\(name) > row, .\(name) > child { padding: 0; margin: 0; min-height: 0; min-width: 0; }\n"
                + selected.joined(separator: ", ") + " { background-color: alpha(currentColor, 0.1); }\n"
                + selected.map { $0 + ":hover" }.joined(separator: ", ")
                + " { background-color: alpha(currentColor, 0.13); }\n")
        return name
    }

    /// The class giving typed words their look - the font's size, weight, slant, digits and family and the words' color -
    /// and the placeholder its color, in a field's own text or as an editor's label, or in its `part` - a selector
    /// after the widget's own; nil where nothing is given. The class says the digits where `digits` - words a user
    /// types say them as their own attributes (`GTKTextInputView.setTabularDigits`).
    static func words(_ look: TextLook, placeholder: GdkRGBA?, in part: String = "", digits: Bool = true) -> String? {
        var name = "stateui-words"
        var body = ""
        let (size, weight) = look.gtkStanding
        // In typographic points where the words scale, which the desktop's text scale applies to; in pixels where not.
        if let size = size ?? (look.scales ? nil : GTKEnvironment.fontSize), size > 0 {
            name += "-s" + named(size) + (look.scales ? "" : "x")
            body += look.scales ? "font-size: \(css(TextLook.typographic(size)))pt; " : "font-size: \(css(size))px; "
        }
        if let weight {
            name += "-w\(weight)"
            body += "font-weight: \(weight); "
        }
        if look.attributes.contains(.italic) || look.attributesGiven {
            name += look.attributes.contains(.italic) ? "-i" : "-u"
            body += look.attributes.contains(.italic) ? "font-style: italic; " : "font-style: normal; "
        }
        if digits, look.attributes.contains(.monospacedDigits) || look.attributesGiven {
            let tabular = look.attributes.contains(.monospacedDigits)
            name += tabular ? "-dt" : "-dp"
            body += "font-feature-settings: \"tnum\" \(tabular ? 1 : 0); "
        }
        if let family = GTKEnvironment.familyName(look), !family.isEmpty {
            name += "-f" + family.utf8.map { String($0, radix: 16) }.joined()
            body += "font-family: \"\(family.replacing("\\", with: "\\\\").replacing("\"", with: "\\\""))\"; "
        }
        if let color = look.rgbaColor {
            name += "-c" + hex(color)
            body += "color: \(css(color)); "
        }
        var states = ""
        if let placeholder {
            name += "-p" + hex(placeholder)
            states = ".\(name) placeholder, .\(name) .\(GTKTextEditorView.placeholderClass) "
                + "{ color: \(css(placeholder)); opacity: 1; }\n"
        }
        guard name != "stateui-words" else { return nil }
        guard !part.isEmpty else {
            write(name, body, states: states)
            return name
        }
        name += "-" + String(part.filter(\.isLetter))
        write(name, "", states: ".\(name)\(part) { \(body)}\n" + states)
        return name
    }

    /// Writes the rule for `name` the first time it is asked for, with the rules for its states, the whole sheet in
    /// the rules' order.
    private static func write(_ name: String, _ body: String, states: String = "") {
        guard rules[name] == nil else { return }
        rules[name] = ".\(name) { \(body) }\n" + states

        let provider = self.provider ?? {
            let made = gtk_css_provider_new()!
            gtk_style_context_add_provider_for_display(
                gdk_display_get_default(), made.opaque, guint(GTK_STYLE_PROVIDER_PRIORITY_APPLICATION))
            self.provider = made
            return made
        }()
        let sheet = rules.keys.sorted().map { rules[$0]! }.joined()
        gtk_css_provider_load_from_string(provider, sheet)
    }

    /// A color as CSS writes it.
    private static func css(_ color: GdkRGBA) -> String {
        let channels = [color.red, color.green, color.blue].map { String(ColorComponent.nearest(Double($0))) }
        return "rgba(\(channels.joined(separator: ", ")), \(css(Double(min(max(color.alpha, 0), 1)))))"
    }

    /// A color's channels in hex, red to alpha.
    private static func hex(_ color: GdkRGBA) -> String {
        [color.red, color.green, color.blue, color.alpha].map { channel in
            let value = ColorComponent.nearest(Double(channel))
            let digits = String(value, radix: 16, uppercase: true)
            return value < 16 ? "0" + digits : digits
        }.joined()
    }

    /// A number as CSS writes it: whole without a point, where it is a whole number Int holds.
    static func css(_ number: Double) -> String {
        Int(exactly: number).map(String.init) ?? String(number)
    }
}
