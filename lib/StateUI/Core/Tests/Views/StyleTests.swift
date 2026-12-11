// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// Styles: what a style is, and what a control wearing one puts in the patch.
//
// A style never travels. It is a bag of the same property values a control
// carries, and the differ merges it into the control it belongs to - so most of
// this file is about the RESOLUTION: which style a control wears, whose value
// wins, and what the message therefore says - which is what a host reads,
// asserted at the end of this file.

import Foundation
import XCTest
@_spi(Host) @testable import StateUI

/// An application with styles, which is where an application keeps them - written
/// into the application's session as it is made.
extension StyleKey where Target == Text {
    fileprivate static let one = StyleKey("One")
    fileprivate static let two = StyleKey("Two")
    fileprivate static let big = StyleKey("Big")
    fileprivate static let body = StyleKey("Body")
    fileprivate static let headline = StyleKey("Headline")
    fileprivate static let nothing = StyleKey("Nothing")
    /// A Text's key under the name a Button's style is filed by.
    fileprivate static let ctaOfAText = StyleKey("Cta")
}

extension StyleKey where Target == Button {
    fileprivate static let cta = StyleKey("Cta")
}

private struct StyledApp: Application {
    @Environment(\.application) private var application

    init() {
        application.styles = StyleSheet {
            Style<Text>().font(.size(14))
        }
    }

    var body: some Scene { WindowGroup { Home() } }
}

private struct Home: View {
    var body: some View { AnyView(node: label("home")) }
}

@MainActor
final class StyleTests: XCTestCase {
    // MARK: - What a style is

    /// The target type is not written twice. It comes from the node type the
    /// target names, its contract's - where its node's type comes from.
    func testAStyleNamesTheTypeItsSettersWereWrittenAgainst() {
        let style = Style<Text>()
            .textColor(.black)
            .font(.size(14))
            .erased

        XCTAssertEqual(style.target, "Text")
        XCTAssertEqual(style.properties["textColor"], Color(hex: 0x000000).memberValue)
        XCTAssertEqual(style.properties["fontSize"], .number(14))
        XCTAssertNil(style.properties["text"], "nothing set is nothing set")
    }

    /// The two namespaces, as everywhere else: a string identity is one somebody
    /// wrote, and here that is the key a style is asked for by.
    func testAKeyedStyleCarriesItsKeyAndAnImplicitOneCarriesNone() {
        XCTAssertEqual(Style<Text>(.headline).font(.size(32)).erased.key, "Headline")
        XCTAssertNil(Style<Text>().font(.size(14)).erased.key)
    }

    /// A style can only set properties, and that is the COMPILER's promise
    /// rather than this test's: `Style<Button>().onClicked { }` does not
    /// compile, a style conforming to the property tiers alone. Its states are
    /// values too: a name, a group and what they set.
    func testAStyleCarriesValuesAndStatesOnly() {
        let style = Style<Button>()
            .lineWidth(2)
            .controlState(.disabled) { $0.textColor(.gray) }
            .erased

        XCTAssertEqual(style.properties["BorderElement.lineWidth"], .number(2))
        XCTAssertEqual(style.states, [
            DeclaredState(key: InternedName("Disabled"), setters: ["textColor": Color(hex: 0x808080).memberValue]),
        ])
    }

    // MARK: - The sheet

    /// Two styles under one key, or two implicit ones for one target, are one -
    /// and BOTH are still written down, which is how a test can see the mistake
    /// that a dictionary would swallow.
    func testTheLastStyleFiledUnderANameIsTheOneThatAnswers() {
        let sheet = StyleSheet {
            Style<Text>().font(.size(10))
            Style<Text>().font(.size(20))
            Style<Text>(.big).font(.size(30))
            Style<Text>(.big).font(.size(40))
        }

        XCTAssertEqual(sheet.written.count, 4, "what was written is kept, mistakes included")
        XCTAssertEqual(sheet.style(for: Text("x").node)?.properties["fontSize"], .number(20))
        XCTAssertEqual(
            sheet.style(for: Text("x").style(.big).node)?.properties["fontSize"], .number(40))
    }

    /// A name filed for ANOTHER control falls through to the implicit style,
    /// exactly as a key naming nothing does: half of a Button's values applied
    /// to a Text and half dropped unread is a mismatch, and no style is the
    /// honest answer. A key typed for another control does not compile at all.
    func testANameFiledForAnotherControlFallsThroughToTheImplicit() {
        let sheet = StyleSheet {
            Style<Button>(.cta).font(.size(20))
            Style<Text>().font(.size(14))
        }

        let worn = sheet.style(for: Text("x").style(.ctaOfAText).node)

        XCTAssertEqual(worn?.properties["fontSize"], .number(14),
                       "the implicit Text style answers, not the Button's")
        XCTAssertEqual(worn?.target, .text)
    }

    /// A style based on another carries the other's values underneath its own -
    /// flattened when the sheet is built, so a control resolving one never walks
    /// a chain.
    func testAStyleBasedOnAnotherCarriesItsValuesUnderneath() throws {
        let sheet = StyleSheet {
            Style<Text>(.body).font(.size(16)).textColor(.black)
            Style<Text>(.headline).font(.size(32)).basedOn(.body)
        }

        let headline = try XCTUnwrap(sheet.style(for: Text("x").style(.headline).node))

        XCTAssertEqual(headline.properties["fontSize"], .number(32), "its own wins")
        XCTAssertEqual(headline.properties["textColor"], Color(hex: 0x000000).memberValue, "the rest comes from Body")
    }

    /// It may name one written BELOW it - the whole sheet is filed before any of
    /// it is flattened.
    func testAStyleMayBeBasedOnOneWrittenAfterIt() {
        let sheet = StyleSheet {
            Style<Text>(.headline).font(.size(32)).basedOn(.body)
            Style<Text>(.body).textColor(.black)
        }

        XCTAssertEqual(
            sheet.style(for: Text("x").style(.headline).node)?.properties["textColor"],
            Color(hex: 0x000000).memberValue)
    }

    /// A chain that comes back round to itself stops where it began. There is
    /// nowhere to report a mistake in a sheet, and a build that never returns is
    /// the worst way to find out about one.
    func testAChainOfStylesThatCirclesBackStops() {
        let sheet = StyleSheet {
            Style<Text>(.one).font(.size(10)).basedOn(.two)
            Style<Text>(.two).textColor(.black).basedOn(.one)
        }

        XCTAssertEqual(sheet.style(for: Text("x").style(.one).node)?.properties["fontSize"],
                       .number(10))
    }

    /// A key is typed by its control: two controls' keys spelled alike are two keys, each filing its own style.
    func testTwoControlsKeysSpelledAlikeAreTwoKeys() {
        let sheet = StyleSheet {
            Style<Button>(.cta).font(.size(20))
            Style<Text>(.ctaOfAText).font(.size(12))
            Style<Text>(.two).font(.size(30)).basedOn(.ctaOfAText)
        }

        XCTAssertEqual(sheet.style(for: Button("Go").style(.cta).node)?.properties["fontSize"], .number(20))
        XCTAssertEqual(sheet.style(for: Text("x").style(.ctaOfAText).node)?.properties["fontSize"], .number(12))
        XCTAssertEqual(sheet.style(for: Text("x").style(.two).node)?.properties["fontSize"], .number(30))
    }

    /// A key naming nothing falls through to the implicit style: an unresolved
    /// style is no style, and no style is what makes an implicit one apply.
    func testAKeyNobodyFiledFallsThroughToTheImplicitStyle() {
        let sheet = StyleSheet { Style<Text>().font(.size(14)) }

        XCTAssertEqual(
            sheet.style(for: Text("x").style(.nothing).node)?.properties["fontSize"], .number(14))
    }

    // MARK: - Resolving one into a control

    /// The implicit style's values arrive on the control, and the control's own
    /// win - one property at a time, which is this library's precedence
    /// everywhere.
    func testAControlWearsItsStyleAndItsOwnValuesWin() {
        let sheet = StyleSheet {
            Style<Text>().font(.size(14)).textColor(.black)
        }

        let patch = Renders().render(
            Text("Hi").font(.size(20)).node, styles: sheet)

        XCTAssertEqual(patch.properties["fontSize"], .number(20), "the control's own")
        XCTAssertEqual(patch.properties["textColor"], Color(hex: 0x000000).memberValue, "and the style's rest")
    }

    /// A keyed style REPLACES the implicit one for the type - it is asked for,
    /// so it says everything it needs.
    func testAKeyedStyleReplacesTheImplicitOne() {
        let sheet = StyleSheet {
            Style<Text>().font(.size(14)).textColor(.black)
            Style<Text>(.headline).font(.size(32))
        }

        let patch = Renders().render(Text("Hi").style(.headline).node, styles: sheet)

        XCTAssertEqual(patch.properties["fontSize"], .number(32))
        XCTAssertNil(patch.properties["textColor"], "nothing of the implicit one comes with it")
    }

    /// And the key itself never travels: the host has no dictionary to look one
    /// up in, and nothing on that side knows what a style is.
    func testTheKeyIsConsumedRatherThanSent() {
        let sheet = StyleSheet { Style<Text>(.headline).font(.size(32)) }
        let renders = Renders()

        XCTAssertNil(renders.render(Text("Hi").style(.headline).node, styles: sheet).properties["style"])

        // And with no sheet at all, so an application that writes a key and no
        // styles sends a control rather than a name nobody can resolve.
        XCTAssertNil(Renders().render(Text("Hi").style(.headline).node).properties["style"])
    }

    /// A control with no style of its own sends what it always sent.
    func testAControlNoStyleReachesIsUntouched() {
        let sheet = StyleSheet { Style<Button>().font(.size(14)) }
        let patch = Renders().render(Text("Hi").node, styles: sheet)

        XCTAssertEqual(patch.properties["text"], .string("Hi"))
        XCTAssertNil(patch.properties["fontSize"])
    }

    /// A sheet that MOVED is one thing a composed view's inputs cannot see:
    /// a style is not one of them, so the differ compares the sheet beside
    /// them and builds the view when it moved.
    func testAStyleThatMovedReachesACarriedView() {
        struct Card: View {
            var body: some View { Text("card") }
        }

        let renders = Renders()
        let tree = Node(type: "Stack", children: [Card().node])
        renders.render(tree, styles: StyleSheet { Style<Text>().font(.size(14)) })
        let patch = renders.render(tree, styles: StyleSheet { Style<Text>().font(.size(20)) })
        XCTAssertEqual(patch.children.first?.properties["fontSize"], .number(20))
    }

    /// And a sheet that did not move leaves the carry where it was: a view
    /// built with the same inputs under the same sheet is not built again.
    func testAnUnchangedSheetLeavesACarriedViewAlone() {
        struct Card: View {
            var body: some View { Text("card") }
        }

        let renders = Renders()
        let tree = Node(type: "Stack", children: [Card().node])
        let sheet = { StyleSheet { Style<Text>().font(.size(14)) } }
        renders.render(tree, styles: sheet())
        XCTAssertTrue(renders.render(tree, styles: sheet()).isEmpty)
    }

    // MARK: - Colors that follow the theme

    /// A color with a dark half is written as BOTH - the style holds the
    /// pair - and the element wearing it is built with the half the theme
    /// says. One sheet, made once, serves both themes.
    func testAColorWithADarkHalfIsWrittenAsBothAndBuiltAsOne() {
        let themed = Color(light: .white, dark: Color(hex: 0x1F1F1F))
        let sheet = StyleSheet { Style<Text>().textColor(themed) }

        XCTAssertEqual(
            Style<Text>().textColor(themed).erased.properties["textColor"],
            .themed(light: Color(hex: 0xFFFFFF).memberValue, dark: Color(hex: 0x1F1F1F).memberValue),
            "written, it is both halves")

        XCTAssertEqual(
            Renders().render(Text("Hi").node, styles: sheet).properties["textColor"],
            Color(hex: 0xFFFFFF).memberValue,
            "built while the system is light")

        withTheme(.dark) {
            XCTAssertEqual(
                Renders().render(Text("Hi").node, styles: sheet).properties["textColor"],
                Color(hex: 0x1F1F1F).memberValue,
                "and the other half while it is dark, from the same sheet")
        }
    }

    /// It is a Color, so it goes wherever a Color goes - and the half in force
    /// is picked as the element wearing it is built, which is why one color
    /// arrives.
    func testAThemedColorCanBeWrittenOnAControlToo() {
        let themed = Color(light: .black, dark: .white)

        XCTAssertEqual(
            Text("Hi").textColor(themed).node.properties["textColor"],
            .themed(light: Color.black.memberValue, dark: Color.white.memberValue),
            "written, it is both halves - the differ picks one")

        XCTAssertEqual(
            Renders().render(Text("Hi").textColor(themed).node).properties["textColor"],
            Color.black.memberValue)

        withTheme(.dark) {
            XCTAssertEqual(
                Renders().render(Text("Hi").textColor(themed).node).properties["textColor"],
                Color.white.memberValue)
        }
    }

    /// A pair written OUTSIDE every build - here in the test itself, the way a
    /// handler writes one into a session - follows the theme all the same:
    /// the element wearing it is the theme's reader, whoever wrote it.
    func testAThemedColorWrittenOutsideEveryBuildFollowsTheTheme() {
        let app = StandardEnvironment.application.info
        let was = app.theme
        defer { app.theme = was }
        app.theme = .light

        let written = Text("Hi").textColor(Color(light: .black, dark: .white)).node
        let renders = Renders()
        let first = renders.render(stack([written], id: "root"))
        XCTAssertEqual(first.child(.numbered(1))?.properties["textColor"], Color.black.memberValue)

        Renderer.shared.clearInvalidation()
        app.theme = .dark
        let flipped = renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(
            flipped.child(.numbered(1))?.properties["textColor"], Color.white.memberValue,
            "the label is the theme's reader, and was built again for it")
    }

    /// A theme change builds the element wearing the pair and nothing around
    /// it: the closure that wrote the label read nothing, and does not run
    /// again.
    func testAThemeChangeBuildsTheElementWearingThePairAlone() {
        let app = StandardEnvironment.application.info
        let was = app.theme
        defer { app.theme = was }
        app.theme = .light

        let runs = Runs()
        let renders = Renders()
        renders.render(stack([Wearing(runs: runs).node], id: "root"))
        XCTAssertEqual(runs.count, 1)

        Renderer.shared.clearInvalidation()
        app.theme = .dark
        let flipped = renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(runs.count, 1, "the closure that wrote the label read nothing")
        XCTAssertEqual(
            flipped.child(.numbered(1))?.child(.numbered(2))?.properties["textColor"], Color.white.memberValue,
            "and the label was built again from what it wrote")
    }

    /// A color PAIR in a state the host carries crosses as the half in force,
    /// and reading the state answers the pair that was written.
    func testAColorPairTheHostCarriesCrossesAsTheHalfInForce() {
        withTheme(.dark) {
            let tint = State(Color(light: .black, dark: .white))
            _ = tint.projectedValue.storage.channelImage()

            XCTAssertEqual(tint.storage.channelLanes?.destination, Color.white)
            XCTAssertEqual(tint.wrappedValue, Color(light: .black, dark: .white))
        }
    }

    /// And it follows the theme: the element handing the state on is the
    /// theme's reader, so a theme change builds it again and the host is sent
    /// to the other half - the way a pair written on a node crosses.
    func testAColorPairTheHostCarriesFollowsTheTheme() {
        let app = StandardEnvironment.application.info
        let was = app.theme
        defer { app.theme = was }
        app.theme = .light

        let tint = State(Color(light: .black, dark: .white))
        let renders = Renders()
        renders.render(stack([Tinted(tint: tint.projectedValue).node], id: "root"))

        XCTAssertEqual(tint.storage.channelLanes?.destination, Color.black)

        Renderer.shared.clearInvalidation()
        app.theme = .dark
        renders.revisit(changed: Renderer.shared.pendingChanges)

        XCTAssertEqual(
            tint.storage.channelLanes?.destination, Color.white,
            "the element handing the state on read the theme, and laid the other half")
    }

    /// A box whose color the host carries from a state it is handed.
    private struct Tinted: View {
        let tint: Binding<Color>

        var body: some View { Rectangle().background(tint) }
    }

    /// Counts how often the closure writing a label runs.
    private final class Runs {
        var count = 0

        func text(_ words: String) -> String {
            count += 1
            return words
        }
    }

    /// A pair on a label inside a stack whose closure reads nothing.
    private struct Wearing: View {
        let runs: Runs

        var body: some View {
            VStack {
                Text(runs.text("Hi")).textColor(Color(light: .black, dark: .white))
            }
        }
    }

    /// And a style's color becomes the CONTROL's, resolved on the way - so
    /// no host binds or resolves a theme.
    func testAStylesThemedColorArrivesOnTheControlResolved() {
        let sheet = StyleSheet {
            Style<Text>().textColor(Color(light: .black, dark: .white))
        }

        XCTAssertEqual(
            Renders().render(Text("Hi").node, styles: sheet).properties["textColor"],
            Color.black.memberValue)
    }

    /// The read is what makes the next theme change find this view: a color
    /// with two halves asks `ApplicationInfo` which one to use, and that read is
    /// recorded against whichever view is being built - against the THEME
    /// property, so the change that finds it is a write to `theme`
    /// and nothing else the app object says.
    func testWritingAThemedColorRecordsAReadOfTheTheme() {
        let app = StandardEnvironment.application.info
        let was = app.theme
        defer { app.theme = was }
        app.theme = .light

        // Built by the differ, inside the view's own read scope - a node the
        // test builds eagerly as an argument is read by nobody. In a block of
        // its own, so this reader is gone before the second half asks whether
        // a plain color left any.
        do {
            let renders = Renders()
            let first = renders.render(stack([Themed().node], id: "root"))
            XCTAssertEqual(first.child(.numbered(1))?.properties["textColor"], Color.black.memberValue)

            Renderer.shared.clearInvalidation()
            app.theme = .dark
            let flipped = renders.revisit(changed: Renderer.shared.pendingChanges)

            XCTAssertEqual(flipped.child(.numbered(1))?.properties["textColor"], Color.white.memberValue,
                           "a themed color depends on the theme, and the theme found it")
        }

        // A color with one half asks nothing: with only that label live, the
        // theme's write has no reader and the renderer refuses it.
        let plain = Renders()
        plain.render(stack([Plain().node], id: "root"))
        Renderer.shared.clearInvalidation()
        app.theme = .light

        XCTAssertFalse(Renderer.shared.needsRender, "a color with one half asks nothing")
        _ = plain
    }

    /// A label whose color has two halves, built where the differ can see
    /// the read.
    private struct Themed: View {
        var body: some View {
            Text("Hi").textColor(Color(light: .black, dark: .white))
        }
    }

    /// The same label with one half, which asks the theme nothing.
    private struct Plain: View {
        var body: some View {
            Text("Hi").textColor(.black)
        }
    }

    // MARK: - Pictures that follow the theme

    /// The same story a themed color tells: a file's name stands on the node with its dark file's, and the element
    /// showing it is built with the one in force - so one name crosses.
    func testAPictureIsAskedForByItsThemesName() {
        func both() -> Node { Image("nav_home.png").node }

        XCTAssertEqual(
            both().properties["Image.source"],
            .themed(light: .string("nav_home.png"), dark: .string("nav_home_dark.png")))
        XCTAssertEqual(Renders().render(both()).properties["Image.source"], .string("nav_home.png"))

        withTheme(.dark) {
            XCTAssertEqual(Renders().render(both()).properties["Image.source"], .string("nav_home_dark.png"))
        }
    }

    /// READ BACK AND WRITTEN AGAIN IN THE DARK THEME, A PICTURE ASKS FOR THE SAME FILE: a dark file's name has no dark
    /// file of its own, and no name has none.
    func testAPictureReadBackInTheDarkThemeAsksForTheSameFile() {
        withTheme(.dark) {
            let shown = Renders().render(Image("nav_home.png").node).properties["Image.source"]
            let again = ImageSource(memberValue: shown ?? .nothing)
            XCTAssertEqual(again?.memberValue, .string("nav_home_dark.png"), "written again, the same name alone")
            XCTAssertEqual(
                again.map { Renders().render(Image($0).node).properties["Image.source"] }, .string("nav_home_dark.png"))
        }
        XCTAssertEqual(ImageSource(memberValue: Image("nav_home.png").node.properties["Image.source"] ?? .nothing), "nav_home.png",
                       "a pair read whole is its file")
        XCTAssertEqual(("" as ImageSource).memberValue, .string(""), "no name, no pair")
        XCTAssertEqual(Image("photo_\(3).png").node.properties["Image.source"], Image("photo_3.png").node.properties["Image.source"],
                       "a name written with a value in it")
    }

    /// A file name is all most of them are, so a bare literal is an image
    /// source wherever one is asked for.
    func testAnImageSourceIsWrittenAsALiteralWhereThereIsOnlyOne() {
        let plain: ImageSource = "tab_list.png"

        XCTAssertEqual(plain.file, "tab_list.png")
        XCTAssertFalse(plain.isEmpty)
    }

    /// A name held in a variable is written with the value in it, and is the picture its name written is; a
    /// picture hashes as it compares, so a model holding one is a model still.
    func testANameHeldIsThePictureItsNameWrittenIs() {
        let name = "tab_list.png"
        let held: ImageSource = "\(name)"

        XCTAssertEqual(held, "tab_list.png")
        XCTAssertEqual(Set([held, "tab_list.png", .share, .bytes([1])]).count, 3)
        XCTAssertEqual(held.memberValue, .themed(light: .string("tab_list.png"), dark: .string("tab_list_dark.png")))
        XCTAssertEqual(Image("\(name)").node.properties["Image.source"], Image("tab_list.png").node.properties["Image.source"])
        XCTAssertEqual(ImageSource.bytes([1, 2]).memberValue, .bytes([1, 2]))
    }

    /// EVERY ICON OF THE PLATFORM'S VOCABULARY IS A PICTURE BY ITS NAME: the member crosses as its case's number and
    /// says its case's name, and the list holds each once, in the vocabulary's order.
    func testEveryPlatformIconIsAPictureByItsName() {
        XCTAssertEqual(ImageSource.platformIcons.count, PlatformIcon.allCases.count)
        for (icon, picture) in zip(PlatformIcon.allCases, ImageSource.platformIcons) {
            XCTAssertEqual(picture.memberValue, .enumeration(icon.rawValue), "\(icon)")
            XCTAssertEqual(picture.description, "\(icon)")
            XCTAssertEqual(ImageSource(memberValue: picture.memberValue), picture, "\(icon) read back")
            XCTAssertFalse(picture.isEmpty)
        }
        XCTAssertEqual(Set(ImageSource.platformIcons).count, PlatformIcon.allCases.count, "each once")
        XCTAssertEqual(ImageSource.share.description, "share")
        XCTAssertEqual(("logo.png" as ImageSource).description, "logo.png")
        XCTAssertEqual(Button("Share").icon(.share).node.properties["icon"], .enumeration(PlatformIcon.share.rawValue))
    }

    /// The pictures that hang off a PAGE take one too, and a pair stays a
    /// pair on the node - written into a page's session from a handler, it is
    /// still the differ that picks which one is shown.
    func testAPagesPictureIsWrittenAsBothAndShownAsOne() {
        let item = Button("Save")
            .icon("tab_list.png")

        XCTAssertEqual(
            item.node.properties["icon"],
            .themed(light: .string("tab_list.png"), dark: .string("tab_list_dark.png")))

        withTheme(.dark) {
            XCTAssertEqual(
                Renders().render(item.node).properties["icon"], .string("tab_list_dark.png"))
        }

        XCTAssertEqual(Renders().render(item.node).properties["icon"], .string("tab_list.png"), "the plain file in the light")
    }

    // MARK: - Asking for one

    func testAControlAsksForAKeyedStyleByName() {
        XCTAssertEqual(Text("Welcome").style(.headline).node.properties["style"],
                       .name("Headline"))
    }

    /// The platform's own look wears no style of the sheet - not the implicit one, not one filed under its key -
    /// for every control a style reaches.
    func testThePlatformsLookWearsNoStyleOfTheSheet() {
        let sheet = StyleSheet {
            Style<Button>().font(.size(14))
            Style<Button>(.platform).font(.size(32))
            Style<Text>().font(.size(15))
            Style<ZStack>().opacity(0.5)
        }

        let button = Renders().render(Button("Delete").style(.platform).node, styles: sheet)
        let text = Renders().render(Text("Hi").style(.platform).node, styles: sheet)
        let stack = Renders().render(ZStack {}.style(.platform).node, styles: sheet)

        XCTAssertNil(button.properties["fontSize"])
        XCTAssertNil(button.properties["style"], "the key consumed")
        XCTAssertNil(text.properties["fontSize"])
        XCTAssertNil(stack.properties["opacity"])
    }

    /// A key the library's own controls ask by wears the library's plain look until a style is filed under it -
    /// never the one every control of its type wears.
    func testALibraryKeyWithNothingFiledWearsTheLibrarysPlainLook() {
        let implicit = StyleSheet { Style<Button>().font(.size(14)) }
        for key in [StyleKey<Button>.panelMenu, .panelPicker, .panelTool, .panelTabPicker] {
            let style = implicit.style(for: Button("…").style(key).node)
            XCTAssertEqual(style?.properties["background"], Color.transparent.memberValue, key.name)
            XCTAssertNil(style?.properties["fontSize"], "\(key.name): nothing of the implicit style")
            XCTAssertEqual(style?.states.map(\.key.name).sorted(), ["Hovered", "Pressed"], "\(key.name): lit under the pointer")
        }
        let filed = StyleSheet {
            Style<Button>().font(.size(14))
            Style<Button>(.panelMenu).font(.size(20))
        }
        XCTAssertEqual(filed.style(for: Button("…").style(.panelMenu).node)?.properties["fontSize"], .number(20))
        XCTAssertEqual(StyleSheet.libraryKeys, ["PanelMenu", "PanelPicker", "PanelTool", "PanelTabPicker", "WorkspacePanel",
                                                "WorkspaceTab", "WorkspaceSelectedTab", "WorkspaceTabTitle",
                                                "WorkspaceSelectedTabTitle", "WorkspaceTabIcon", "WorkspacePanelHeader",
                                                "WorkspacePanelHeaderEdge"],
                       "every key the library asks by, once")
    }

    /// A style filed under a library key stands over the library's own look, member by member: what it writes
    /// wins, what it leaves is the library's - the panel's buttons stay plain, in the platform's words color.
    func testAStyleUnderALibraryKeyStandsOverTheLibrarysLook() {
        let sheet = StyleSheet { Style<Button>(.panelTool).font(.size(20)).background(.red) }
        let style = sheet.style(for: Button("Save").style(.panelTool).node)
        XCTAssertEqual(style?.properties["fontSize"], .number(20), "its own")
        XCTAssertEqual(style?.properties["background"], Color.red.memberValue, "its own over the library's")
        XCTAssertEqual(style?.properties["BorderElement.lineWidth"], .number(0), "the library's, unwritten")
        XCTAssertEqual(style?.properties["textColor"], Color.text.memberValue, "the platform's words color")
        XCTAssertEqual(style?.states.map(\.key.name).sorted(), ["Hovered", "Pressed"], "lit as the library lights it")
    }

    /// A tab's title the application colors stands in that color alone: the library dims a title by its color, so a
    /// color written over it leaves nothing of the library's dimming.
    func testATabTitleColoredByTheApplicationIsNotDimmedAgain() {
        let title = Text("TODO.md").style(.panelTabTitle).node
        let library = StyleSheet.empty.style(for: title)
        XCTAssertEqual(library?.properties["textColor"], Color.text.opacity(0.65).memberValue, "dimmed by its color")
        let colored = StyleSheet { Style<Text>(.panelTabTitle).textColor(.red).font(.size(13)) }.style(for: title)
        XCTAssertEqual(colored?.properties["textColor"], Color.red.memberValue)
        XCTAssertNil(colored?.properties["opacity"], "no dimming over the application's color")
    }

    /// The button standing for a panel's tabs writes its words in the shown tab's font - the library's, or the
    /// one the application files for the shown tab's title - unless its own style writes one.
    func testATabPickerWearsTheShownTabsFont() {
        let picker = Button("README.md").style(.panelTabPicker).node
        let library = StyleSheet.empty.style(for: picker)
        XCTAssertEqual(library?.properties["fontWeight"], FontWeight.semibold.memberValue, "the library's shown tab")

        let tabs = StyleSheet { Style<Text>(.panelSelectedTabTitle).font(.family("Inter").size(13).weight(.bold)) }
        let shown = tabs.style(for: picker)
        XCTAssertEqual(shown?.properties["fontSize"], .number(13))
        XCTAssertEqual(shown?.properties["fontWeight"], FontWeight.bold.memberValue)
        XCTAssertEqual(shown?.properties["fontFamily"], Name("Inter").memberValue)
        XCTAssertEqual(shown?.properties["background"], Color.transparent.memberValue, "still plain")

        let own = StyleSheet {
            Style<Text>(.panelSelectedTabTitle).font(.size(13).weight(.bold))
            Style<Button>(.panelTabPicker).font(.size(17))
        }.style(for: picker)
        XCTAssertEqual(own?.properties["fontSize"], .number(17), "its own size")
        XCTAssertEqual(own?.properties["fontWeight"], FontWeight.bold.memberValue, "the tab's weight beneath it")
    }

    /// The ground under a panel's header is the panel's own ground - the library's, or the one the application files
    /// for `.panel` - with nothing of its outline, unless a style filed under `.panelHeader` writes its own.
    func testAPanelHeadersGroundIsThePanelsUntilItsOwnIsFiled() {
        let ground = Surface().style(.panelHeader).node
        let panel = Surface().style(.panel).node
        let library = StyleSheet.empty.style(for: ground)
        XCTAssertNotNil(library?.properties["background"])
        XCTAssertEqual(library?.properties["background"], StyleSheet.empty.style(for: panel)?.properties["background"],
                       "the library's panel ground")
        XCTAssertNil(library?.properties[BorderElementContract.stroke.token], "nothing of the panel's outline")

        let white = StyleSheet { Style<Surface>(.panel).background(.white).stroke(.lightGray) }
        XCTAssertEqual(white.style(for: ground)?.properties["background"], Color.white.memberValue, "the application's panel")
        XCTAssertNil(white.style(for: ground)?.properties[BorderElementContract.stroke.token])

        let own = StyleSheet {
            Style<Surface>(.panel).background(.white)
            Style<Surface>(.panelHeader).background(.blur(.thin))
        }
        XCTAssertEqual(own.style(for: ground)?.properties["background"], Material.blur(.thin).memberValue, "its own ground")
    }

    /// The edge under a panel's header is drawn in the panel's outline color - the library's, or the one the
    /// application files as `.panel`'s stroke.
    func testAPanelHeadersEdgeIsThePanelsOutline() {
        let edge = Surface().style(.panelHeaderEdge).node
        let library = StyleSheet.empty.style(for: edge)?.properties["background"]
        XCTAssertNotNil(library)
        let outline = Color(light: Color(hex: 0xD1D1D6), dark: Color(hex: 0x3A3A3C))
        XCTAssertEqual(library, Material.color(outline).memberValue, "the library's panel outline")
        let gray = StyleSheet { Style<Surface>(.panel).stroke(.lightGray) }
        XCTAssertEqual(gray.style(for: edge)?.properties["background"], Material.color(.lightGray).memberValue, "the application's")
    }

    /// A tab picker's picture stands as large as the tabs' pictures (`panelTabIcon`) show - the shorter of their
    /// sides - unless its own look writes a size.
    func testATabPickersIconStandsAtTheTabsIconSize() {
        let picker = Button("README.md").icon(.share).style(.panelTabPicker).node
        XCTAssertEqual(StyleSheet.empty.style(for: picker)?.properties["iconSize"], .number(16), "the library's tab")

        let tabs = StyleSheet { Style<Image>(.panelTabIcon).width(14).height(14) }
        XCTAssertEqual(tabs.style(for: picker)?.properties["iconSize"], .number(14), "the application's tab")

        let flat = StyleSheet { Style<Image>(.panelTabIcon).height(12) }
        XCTAssertEqual(flat.style(for: picker)?.properties["iconSize"], .number(12), "a fitted picture's shorter side")

        let own = StyleSheet {
            Style<Image>(.panelTabIcon).width(14).height(14)
            Style<Button>(.panelTabPicker).iconSize(20)
        }
        XCTAssertEqual(own.style(for: picker)?.properties["iconSize"], .number(20), "its own size")
    }

    /// No key wears the implicit style, as a control chooses between them while it is built, and takes back a key
    /// written before it.
    func testNoKeyWearsTheImplicitStyle() {
        let sheet = StyleSheet {
            Style<Text>().font(.size(14))
            Style<Text>(.headline).font(.size(32))
        }
        for (plain, size) in [(true, 14.0), (false, 32.0)] {
            let patch = Renders().render(Text("Hi").style(.headline).style(plain ? nil : .headline).node, styles: sheet)

            XCTAssertEqual(patch.properties["fontSize"], .number(size), plain ? "the implicit style" : "the key")
        }
    }

    /// A style for a role stands over the one every button wears: it says only what the role changes, and a button
    /// of no role, or of another, wears the implicit style alone.
    func testAStyleForARoleStandsOverTheOneEveryButtonWears() {
        let sheet = StyleSheet {
            Style<Button>(role: .destructive).textColor(.red).controlState(.disabled) { $0.opacity(0.4) }
            Style<Button>().font(.size(14)).textColor(.black).controlState(.pressed) { $0.opacity(0.8) }
        }

        let delete = Renders().render(Button("Delete").role(.destructive).node, styles: sheet)
        let cancel = Renders().render(Button("Cancel").role(.cancel).node, styles: sheet)
        let plain = Renders().render(Button("Save").node, styles: sheet)

        XCTAssertEqual(delete.properties["textColor"], Color.red.memberValue, "the role's own")
        XCTAssertEqual(delete.properties["fontSize"], .number(14), "and the implicit style's rest, written after it")
        XCTAssertEqual(
            styled(Button("Delete").role(.destructive).node, with: sheet).controlStates.map(\.key.name),
            ["Pressed", "Disabled"], "the states of both")
        XCTAssertEqual(cancel.properties["textColor"], Color.black.memberValue, "another role wears the implicit style")
        XCTAssertEqual(plain.properties["textColor"], Color.black.memberValue)
    }

    /// A style for the ordinary role is worn by a button saying `.normal` and by one saying no role: the two are one.
    func testAButtonSayingNoRoleWearsTheOrdinaryRolesStyle() {
        let sheet = StyleSheet {
            Style<Button>(role: .normal).textColor(.gray)
            Style<Button>().textColor(.black)
        }

        let said = Renders().render(Button("Open").role(.normal).node, styles: sheet)
        let unsaid = Renders().render(Button("Open").node, styles: sheet)
        let main = Renders().render(Button("Save").role(.primary).node, styles: sheet)

        XCTAssertEqual(said.properties["textColor"], Color.gray.memberValue)
        XCTAssertEqual(unsaid.properties["textColor"], Color.gray.memberValue, "no role is the ordinary one")
        XCTAssertEqual(main.properties["textColor"], Color.black.memberValue, "another role wears the implicit style")
    }

    /// A style for a picker's kind stands over the one every picker wears, worn by every picker of that kind - a
    /// picker saying none is a menu - and by no other.
    func testAStyleForAKindStandsOverTheOneEveryPickerWears() {
        let sheet = StyleSheet {
            Style<Picker>(kind: .segmented).tint(.red)
            Style<Picker>(kind: .menu).textColor(.blue)
            Style<Picker>().font(.size(14)).tint(.black)
        }
        let picker = { Picker(["A", "B"], selection: State(wrappedValue: "A").projectedValue) { $0 } }

        let segments = Renders().render(picker().kind(.segmented).node, styles: sheet)
        let radio = Renders().render(picker().kind(.radio).node, styles: sheet)
        let unsaid = Renders().render(picker().node, styles: sheet)

        XCTAssertEqual(segments.properties["tint"], Color.red.memberValue, "the presentation's own")
        XCTAssertEqual(segments.properties["fontSize"], .number(14), "and the implicit style's rest, written after it")
        XCTAssertEqual(
            radio.properties["tint"], Color.black.memberValue, "another presentation wears the implicit style")
        XCTAssertEqual(unsaid.properties["textColor"], Color.blue.memberValue, "a picker saying none is a menu")
    }

    /// A style asked for by its key replaces the role's too, and the platform's look wears neither.
    func testAKeyedStyleOrThePlatformsLookTakesNoRoleStyle() {
        let sheet = StyleSheet {
            Style<Button>().font(.size(14))
            Style<Button>(role: .destructive).textColor(.red)
            Style<Button>(.cta).font(.size(20))
        }

        let keyed = Renders().render(Button("Delete").role(.destructive).style(.cta).node, styles: sheet)
        let platform = Renders().render(Button("Delete").role(.destructive).style(.platform).node, styles: sheet)

        XCTAssertEqual(keyed.properties["fontSize"], .number(20))
        XCTAssertNil(keyed.properties["textColor"], "nothing of the role's")
        XCTAssertNil(platform.properties["textColor"])
        XCTAssertNil(platform.properties["fontSize"])
    }

    /// A role style changed in a sheet written again reaches the button: the sheet's sameness reads the role.
    func testTwoSheetsDifferingInARoleAreNotTheSame() {
        let one = StyleSheet { Style<Button>(role: .destructive).textColor(.red) }
        let other = StyleSheet { Style<Button>(role: .cancel).textColor(.red) }

        XCTAssertFalse(StyleSheet.same(one, other))
    }

    // MARK: - Where they live

    /// The application's sheet reaches the controls under its window, and
    /// nothing about the sheet itself is in the patch.
    func testTheApplicationsStylesReachTheControlsAndNothingElse() {
        Renderer.shared.setApplication(StyledApp())

        let dump = PatchDump.text(Renderer.shared.renderHost(baseline: 0).root)

        XCTAssertTrue(dump.contains("fontSize: number 14"), dump)
        XCTAssertFalse(dump.contains("ResourceDictionary"), dump)
        XCTAssertFalse(dump.contains("Style"), dump)
    }

    /// An application that declares none says nothing about styles, and its
    /// controls carry only what they were written with.
    func testAnApplicationWithNoStylesLeavesItsControlsAlone() {
        struct Plain: Application {
            var body: some Scene { WindowGroup { Home() } }
        }

        Renderer.shared.setApplication(Plain())

        XCTAssertFalse(
            PatchDump.text(Renderer.shared.renderHost(baseline: 0).root)
                .contains("fontSize"))
    }

    // MARK: - The set, kept honest

    /// Every control can be styled, or the rule is not a rule.
    ///
    /// The same kind of check as testEveryControlHasACase next door, and the
    /// same justification for reading source code: it is a test, and it can only
    /// ever under-report - and the count at its end refuses a scan that reads
    /// nothing.
    func testEveryControlIsAStyleTarget() throws {
        let declared = try SourceTree.text(in: "StyleTarget.swift")
        var read = 0

        let styled = Set(LibraryContracts.elements.filter { element in
            element.worn.contains { ObjectIdentifier($0) == ObjectIdentifier(StyledElementContract.self) }
        }.map { $0.nodeType.name })

        for source in try SourceTree.controlSources() {
            for type in try SourceTree.nodeTypes(in: source).sorted()
            where !SourceTree.notViews.contains(type) {
                read += 1
                XCTAssertEqual(declared.contains("extension \(type): StyleTarget {"), styled.contains(type), """
                    \(source) describes \(type). Its StyleTarget conformance must agree with whether its contract wears StyledElement.

                    Every control can be styled: add the conformance, naming \
                    the control's node type.
                    """)
            }
        }

        XCTAssertGreaterThan(read, 30, "the scan read almost nothing")
    }

    /// A style target names the node type its control is described with, the one a style resolves by.
    func testEveryTargetNamesItsControlsNodeType() {
        let named: [(NodeType, NodeType)] = [
            (Text.nodeType, Text().node.type), (Button.nodeType, Button().node.type),
            (TextField.nodeType, TextField().node.type), (Slider.nodeType, Slider().node.type),
            (Grid.nodeType, Grid().node.type), (Stack.nodeType, Stack(.vertical).node.type),
            (ZStack.nodeType, ZStack().node.type),
            (ToolbarGroup.nodeType, ToolbarGroup { ToolbarButton("Add") }.node.type), (Rectangle.nodeType, Rectangle().node.type),
            (ItemsView<String>.nodeType, Renders().render(ItemsView(["one"]) { Text($0) }.node).type),
            (MotionLayout<[Int], Int, Double>.nodeType, Renders().render(
                MotionLayout([0], parameters: State(wrappedValue: 0.0).projectedValue) { _ in Spacer() }
                    placements: { _, _ in [] }.node).type),
        ]
        for (named, made) in named { XCTAssertEqual(named, made) }
    }

    /// A view that changes the key it asks by takes the new style whole: what only the first style set is cleared, so a
    /// card shown, then left, loses the capsule and the ground its shown style gave it.
    func testAViewChangingItsKeyLosesWhatOnlyTheFirstStyleSet() throws {
        let sheet = StyleSheet {
            Style<Stack>(.shownCard).background(.purple).shape(.capsule)
            Style<Stack>(.card).background(.transparent)
        }
        func tab(_ selected: Bool) -> Node { VStack { HStack { Text("Tab") }.style(selected ? .shownCard : .card) }.node }
        let renders = Renders()
        let shown = try XCTUnwrap(renders.render(tab(true), styles: sheet).children.first)
        XCTAssertEqual(shown.properties[BorderElementContract.shape.token], BoxShape.capsule.memberValue)
        let left = try XCTUnwrap(renders.render(tab(false), styles: sheet).children.first)
        XCTAssertEqual(left.properties[.background], Color.transparent.memberValue, "the ground of the style left for")
        XCTAssertTrue(left.clearedProperties.contains(BorderElementContract.shape.token), "and no capsule")
    }

    /// And when a state it reads moves the key, the view described again in place.
    func testAViewMovedToAnotherKeyByAStateLosesWhatOnlyTheFirstStyleSet() throws {
        let sheet = StyleSheet {
            Style<Stack>(.shownCard).background(.purple).shape(.capsule)
            Style<Stack>(.card).background(.transparent)
        }
        let selected = State(wrappedValue: true)
        let renders = Renders()
        _ = renders.render(VStack { KeyedTab(selected: selected) }.node, styles: sheet)
        selected.wrappedValue = false
        let update = renders.revisit(changed: Set(Renderer.shared.pendingWrites.keys))
        let tab = try XCTUnwrap(update.subtree.first { $0.type == StackContract.nodeType && $0.properties[.background] != nil
            || $0.clearedProperties.contains(BorderElementContract.shape.token) })
        XCTAssertEqual(tab.properties[.background], Color.transparent.memberValue, "the ground of the style left for")
        XCTAssertTrue(tab.clearedProperties.contains(BorderElementContract.shape.token), "and no capsule")
    }

    /// A list is styled as any control is: an ItemsView of any identities wears the style of its kind.
    func testAListWearsTheStyleOfItsKind() {
        let sheet = StyleSheet { Style<ItemsView<String>>().opacity(0.5) }
        let patch = Renders().render(ItemsView([1, 2]) { Text("\($0)") }.node, styles: sheet)

        XCTAssertEqual(patch.type, ItemsView<Int>.nodeType)
        XCTAssertEqual(patch.properties["opacity"], .number(0.5), "the list wore its kind's style")
    }

    /// And the other half of the same rule: a control's OWN property surface
    /// is a `<Name>Properties` protocol, and the style wears it. A protocol
    /// declared without its `Styling` conformance would compile and quietly
    /// leave `Style<Name>` without the control's own setters - and so would a
    /// surface handed to the control it is named for alone, while another
    /// control a style names wears it too.
    func testEveryPropertySurfaceReachesTheStyle() throws {
        let declared = try SourceTree.text(in: "Styling+Properties.swift")
        let styled = Set(try SourceTree.text(in: "StyleTarget.swift").occurrences(between: "\nextension ", and: ": StyleTarget"))
        let controls = try SourceTree.controlSources().map { try SourceTree.text(in: $0) }
        var read = 0

        /// The controls a style names that are declared wearing `surface`.
        func wearers(of surface: String) -> [String] {
            controls.flatMap { $0.components(separatedBy: "public struct ").dropFirst() }.compactMap { declaration in
                let head = declaration.prefix { $0 != "{" }
                let name = String(head.prefix { $0 != ":" && $0 != "<" })
                return styled.contains(name) && head.contains(surface) ? name : nil
            }
        }

        // The shared tier's files declare the TIER surfaces, which reach the
        // style through the `where Target:` conformances - this walk is about
        // the per-control ones, declared beside their control.
        for source in try SourceTree.controlSources() where !SourceTree.sharedTier.contains(source) {
            let text = try SourceTree.text(in: source)

            for surface in text.occurrences(between: "public protocol ", and: ":")
            where surface.hasSuffix("Properties") {
                let target = String(surface.dropLast("Properties".count))
                // A generic control is no one type to name: its style wears the surface every one of it wears.
                let generic = (try? SourceTree.text(in: "\(target).swift"))?.contains("public struct \(target)<") == true
                // And so does the style of every control wearing a surface another control is named for.
                let shared = wearers(of: surface).contains { $0 != target }
                let wearer = generic || shared ? "Target: \(surface)" : "Target == \(target)"

                read += 1

                XCTAssertTrue(
                    declared.contains(
                        "extension Styling: \(surface) where \(wearer) {}"),
                    """
                    \(source) declares \(surface), which Styling+Properties.swift \
                    does not hand to Styling where \(wearer) - the style of \
                    \(shared ? wearers(of: surface).joined(separator: ", ") : target) is missing \
                    the control's own setters.
                    """)
            }
        }

        XCTAssertGreaterThanOrEqual(read, 15, "the scan read almost nothing")
    }

    /// A SETTER WRITTEN ON A STYLED CONTROL ITSELF IS NAMED, with its reason: a value a style may give stands on the
    /// control's property surface, so `Style<Target>` takes it; one written in the control's own file on the control
    /// itself is out of every style - its form, what it is for, its structure or behavior, a road closed by decision.
    /// A new one is red until it is decided where it stands. A state's twin, a builder and a handler are no values a
    /// style holds, and the element's own (`id`, `placement`, `isEnabled`) stand on every view.
    func testASetterOnAStyledControlItselfIsNamedOutOfItsStyle() throws {
        let named: [String: String] = [
            "Picker.kind": "a form, another native control", "Toggle.kind": "a form, another native control",
            "Button.role": "what the button stands for in its window",
            "Toggle.icon": "a toggle's picture from a style is a road closed by decision (ContractRoadsTests)",
            "ItemsView.layout": "structure", "ItemsView.isRefreshEnabled": "behavior",
            "MotionLayout.axis": "structure", "MotionLayout.interaction": "behavior",
            "MotionLayout.interpolation": "structure", "MotionLayout.layoutBodies": "structure",
            "MotionLayout.mirrorsRightToLeft": "structure",
            "ToolbarGroup.hidesWithSidebar": "placement", "ToolbarLabel.hidesWithSidebar": "placement",
            "SplitWorkspace.panelShape": "held by the workspace's view for the panels it makes, not by its node",
        ]
        let styled = try SourceTree.text(in: "StyleTarget.swift").occurrences(between: "\nextension ", and: ": StyleTarget")
        let elements: Set = ["modified", "id", "placement", "isEnabled"]
        var found: Set<String> = []
        var read = 0

        for control in styled {
            guard let lines = (try? SourceTree.text(in: "\(control).swift"))?.components(separatedBy: "\n") else { continue }
            read += 1
            var owner = ""
            for (index, line) in lines.enumerated() {
                if let first = line.first, first != " ", first != "/", first != "}" {
                    let words = line.split(separator: " ")
                    let kind = words.firstIndex { ["struct", "extension", "protocol", "enum", "class"].contains($0) }
                    owner = kind.flatMap { words.indices.contains($0 + 1) ? String(words[$0 + 1].prefix { $0.isLetter || $0.isNumber }) : nil } ?? ""
                    if let kind, ["protocol", "enum", "class"].contains(words[kind]) { owner = "" }
                }
                guard owner == control, line.hasPrefix("    public func ") || line.hasPrefix("    public mutating func ")
                else { continue }
                let name = String(line.split(separator: " ").first { $0.first?.isLetter == true && !["public", "mutating", "func"].contains($0) }?
                    .prefix { $0.isLetter || $0.isNumber } ?? "")
                let signature = lines[index...].joined(separator: "\n").components(separatedBy: "{").first ?? ""
                let body = lines[index..<min(index + 10, lines.count)].joined(separator: "\n")
                guard !name.hasPrefix("on"), !elements.contains(name), !body.contains("addHandler"),
                      !signature.contains("Binding<"), !signature.contains("@escaping"), !signature.contains("Builder")
                else { continue }
                found.insert("\(control).\(name)")
            }
        }

        XCTAssertGreaterThan(read, 30, "the scan read almost nothing")
        XCTAssertEqual(found.subtracting(named.keys).sorted(), [], "written on the control itself, out of every style: decide where it stands")
        XCTAssertEqual(Set(named.keys).subtracting(found).sorted(), [], "named, and written on the control itself no longer")
    }

    /// The property tiers must stay PROPERTY tiers: a handler subscribed from
    /// one would be reachable from a style, which is the exact hole the tier
    /// split closes. Source-read, so it can only under-report; the compiler
    /// carries the rest - `addHandler` is declared on `ModifiableElement`, out of
    /// a `PropertyContainer` extension's reach.
    func testThePropertyTiersCarryNoHandlers() throws {
        var read = 0

        for source in try SourceTree.allSources() where source.path.hasPrefix("Views/") {
            for block in source.text.components(separatedBy: "\nextension ").dropFirst() {
                let name = block.prefix { $0 != " " && $0 != ":" && $0 != "{" }

                guard name.hasSuffix("Properties") || name == "PropertyContainer"
                        || name == "PaddingElement" || name == "TextColorElement" || name == "LetterSpacingElement"
                        || name == "TextualElement" || name == "FontElement"
                        || name == "TextAlignmentElement" || name == "BarElement"
                else { continue }

                read += 1

                XCTAssertFalse(
                    block.components(separatedBy: "\n}\n").first?.contains("addHandler") ?? false,
                    "extension \(name) in \(source.path) puts a handler on the property side")
            }
        }

        XCTAssertGreaterThan(read, 35, "the scan read almost nothing")
    }

    // MARK: - What a host receives

    /// A styled tree as the host receives it. The whole contract: no style, no
    /// sheet, no key - four controls carrying what their styles gave them, one
    /// of them with the states its style declared.
    func testAStyledTreeArrivesAsItsControlsValues() throws {
        let differ = Differ()

        let sheet = StyleSheet {
            Style<Text>()
                .textColor(Color(light: Color(hex: 0x212121), dark: .white))
                .font(.size(14))

            Style<Text>(.body).font(.size(16))

            Style<Text>(.headline)
                .font(.size(32).weight(.bold))
                .horizontalTextAlignment(.center)
                .basedOn(.body)

            Style<Button>()
                .textColor(.white)
                .background(Color(hex: 0x512BD4))
                .shape(.roundedRectangle(8))
                .padding(horizontal: 14, vertical: 10)
                .minimumHeight(44)
                .controlState(.disabled) { $0
                    .textColor(Color(light: Color(hex: 0x141414),
                                     dark: Color(hex: 0xC8C8C8)))
                    .background(Color(hex: 0xC8C8C8))
                }

            Style<ZStack>()
                .stroke(Color(hex: 0xC8C8C8))
                .lineWidth(1)
                .shape(.roundedRectangle(12))
        }

        var launched = Node(type: "Window", children: [
            Node(type: "Page", children: [
                VStack {
                    Text("Welcome").style(.headline)
                    Text("Body text")
                    Button("Save").isEnabled(false)
                    ZStack { Text("in an outline") }
                }
                .node,
            ]),
        ])
        launched.id = StructuralKey.window(kind: nil, serial: 1)

        var scene = Node(type: "Scene", children: [launched])
        scene.id = StructuralKey.scene("1")

        let tree = Node(type: "Application", children: [scene])

        let stack = try XCTUnwrap(differ.reconcile(nil, with: tree, styles: sheet).patch
            .at(.scene("1"), .window(1), .numbered(2), .numbered(3)))
        let ink = Color(hex: 0x212121).memberValue

        // The headline's style, based on the body's - and standing in place of
        // the default label's, whose color it does not take.
        XCTAssertEqual(stack.at(.numbered(4))?.properties, [
            "text": .string("Welcome"), "fontSize": .number(32),
            "fontWeight": FontWeight.bold.memberValue,
            "horizontalTextAlignment": TextAlignment.center.memberValue,
        ])
        XCTAssertEqual(stack.at(.numbered(5))?.properties, [
            "text": .string("Body text"), "fontSize": .number(14), "textColor": ink,
        ])

        // The button in the state its style declared for a disabled one, that
        // state's values the half of the theme in force; no state crosses.
        let button = try XCTUnwrap(stack.at(.numbered(6)))
        XCTAssertEqual(button.properties["background"], Color(hex: 0xC8C8C8).memberValue)
        XCTAssertEqual(button.properties["textColor"], Color(hex: 0x141414).memberValue)
        XCTAssertEqual(button.properties["isEnabled"], .bool(false))
        XCTAssertTrue(button.children.isEmpty)

        // A card's style, and the default label's inside it.
        XCTAssertEqual(stack.at(.numbered(7))?.properties["BorderElement.lineWidth"], .number(1))
        XCTAssertEqual(stack.at(.numbered(7), .numbered(8))?.properties["fontSize"], .number(14))

        XCTAssertFalse(
            stack.subtree.contains { $0.properties.keys.contains("style") },
            "no style name reaches the host")
    }
}

/// A row asking by the shown tab's key or the plain one as `selected` says.
private struct KeyedTab: View {
    let selected: State<Bool>

    var body: some View {
        HStack { Text("Tab") }.style(selected.wrappedValue ? .shownCard : .card)
    }
}

extension StyleKey where Target == Stack {
    /// A card's box, and the one shown: keys of the test's own.
    fileprivate static var card: Self { Self("Card") }
    fileprivate static var shownCard: Self { Self("ShownCard") }
}
