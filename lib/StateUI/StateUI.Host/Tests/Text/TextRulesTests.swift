// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Words as every host reads them: an element's words and their look, the lines a break allows, the space between
/// letters, words typed past their bound, a selection in a toolkit's units, and a picker's selection.
@MainActor
final class TextRulesTests: XCTestCase {
    /// Words and a picture show as the element says - unsaid or `.automatic`, a button's both and a bar's item's its
    /// picture alone - its words always where there is no picture, its picture always where there are no words.
    func testWordsAndAPictureShowAsTheElementSays() {
        func shown(_ said: TextAndIconShown?, text: Bool = true, icon: Bool = true, onABar: Bool = false) -> String {
            let shown = TextAndIconArithmetic.shown(said, hasText: text, hasPicture: icon, onABar: onABar)
            return (shown.text ? "text" : "") + (shown.icon ? "icon" : "")
        }
        XCTAssertEqual(shown(nil), "texticon", "a button's, unsaid")
        XCTAssertEqual(shown(nil, onABar: true), "icon", "a bar's item's, unsaid")
        XCTAssertEqual(shown(.automatic), "texticon")
        XCTAssertEqual(shown(.automatic, onABar: true), "icon")
        XCTAssertEqual(
            TextAndIconShown.allCases.map { shown($0, onABar: false) }, ["texticon", "texticon", "text", "icon"])
        XCTAssertEqual(TextAndIconShown.allCases.map { shown($0, onABar: true) }, ["icon", "texticon", "text", "icon"])
        XCTAssertEqual(shown(.iconOnly, icon: false), "text", "no picture to stand alone")
        XCTAssertEqual(shown(.textOnly, text: false), "icon", "no words to stand alone")
        XCTAssertEqual(shown(nil, text: false, onABar: false), "icon")
    }

    /// A switch or a box among views shows its words unless it says its picture alone: its control stands where a
    /// picture would, so its words go out of sight and keep naming it, and an unsaid or any other choice shows them.
    func testAToggleAmongViewsShowsItsWordsUnlessItStandsAlone() {
        func shown(_ said: TextAndIconShown?, _ form: ToggleForm, picture: Bool) -> String {
            let shown = TextAndIconArithmetic.toggleShown(said, form: form, hasText: true, hasPicture: picture)
            return (shown.text ? "text" : "") + (shown.icon ? "icon" : "")
        }
        for form in [ToggleForm.switch, .checkbox] {
            for picture in [false, true] {
                XCTAssertEqual(shown(nil, form, picture: picture), "text", "unsaid")
                XCTAssertEqual(TextAndIconShown.allCases.map { shown($0, form, picture: picture) },
                               ["text", "text", "text", ""], "\(form), its picture left out")
            }
        }
    }

    /// A toggle's button among views shows its words and its picture as a button does: with no picture it keeps its
    /// words whatever it says.
    func testAToggleButtonShowsItsWordsAndPictureAsAButtonDoes() {
        func shown(_ said: TextAndIconShown?, text: Bool = true, picture: Bool) -> String {
            let shown = TextAndIconArithmetic.toggleShown(said, form: .button, hasText: text, hasPicture: picture)
            return (shown.text ? "text" : "") + (shown.icon ? "icon" : "")
        }
        XCTAssertEqual(shown(nil, picture: true), "texticon", "unsaid")
        XCTAssertEqual(TextAndIconShown.allCases.map { shown($0, picture: true) }, ["texticon", "texticon", "text", "icon"])
        XCTAssertEqual(TextAndIconShown.allCases.map { shown($0, picture: false) }, ["text", "text", "text", "text"],
                       "no picture to stand in their place")
        XCTAssertEqual(shown(.textOnly, text: false, picture: true), "icon", "no words to stand alone")
    }

    /// A toggle's face shows the picture of the state it stands in - each turn asked again - and its words where no
    /// picture stands for that state; a switch's or a box's shows no picture.
    func testAToggleFaceShowsThePictureOfItsState() {
        func shown(_ face: ToggleFace<String>, isOn: Bool) -> String {
            let shown = face.shown(isOn: isOn)
            return (shown.text ? "text" : "") + (shown.picture.map { "+\($0)" } ?? "")
        }
        let alone = ToggleFace(said: .iconOnly, form: .button, hasText: true, icon: "on", offIcon: "off")
        XCTAssertEqual(shown(alone, isOn: true), "+on")
        XCTAssertEqual(shown(alone, isOn: false), "+off")
        let both = ToggleFace(said: nil, form: .button, hasText: true, icon: "one")
        XCTAssertEqual([shown(both, isOn: true), shown(both, isOn: false)], ["text+one", "text+one"])
        let offOnly = ToggleFace(said: .iconOnly, form: .button, hasText: true, offIcon: "off")
        XCTAssertEqual([shown(offOnly, isOn: true), shown(offOnly, isOn: false)], ["text", "+off"],
                       "no picture on: its words stand, never nothing")
        for form in [ToggleForm.switch, .checkbox] {
            let face = ToggleFace(said: .iconOnly, form: form, hasText: true, icon: "on", offIcon: "off")
            XCTAssertEqual([shown(face, isOn: true), shown(face, isOn: false)], ["", ""], "its control alone")
            XCTAssertEqual(shown(ToggleFace(said: nil, form: form, hasText: true, icon: "on"), isOn: true), "text")
        }
    }

    /// A setting shows its `off:` picture while it stands off, else its icon - one picture both ways where it has no
    /// other.
    func testASettingShowsItsOffPictureWhileOff() {
        XCTAssertEqual(TextAndIconArithmetic.settingPicture(icon: "on", offIcon: "off", isOn: true), "on")
        XCTAssertEqual(TextAndIconArithmetic.settingPicture(icon: "on", offIcon: "off", isOn: false), "off")
        XCTAssertEqual(TextAndIconArithmetic.settingPicture(icon: "one", offIcon: nil, isOn: false), "one")
        XCTAssertEqual(TextAndIconArithmetic.settingPicture(icon: nil, offIcon: "off", isOn: true), nil)
        XCTAssertEqual(TextAndIconArithmetic.settingPicture(icon: nil, offIcon: "off", isOn: false), "off")
    }

    /// The words are given in their case where the words or the case changed, and the look where the font or the
    /// color did; nothing where nothing of them changed - though the whole look is there to read.
    func testAnElementsWordsAndLookAreReadWhereTheyChanged() throws {
        let held: [PropertyKey: MemberValue] = [
            .text: .string("Save"), .textCase: TextCase.uppercase.memberValue, .fontSize: .number(17),
            .textColor: Color(red: 255, green: 0, blue: 0).memberValue,
        ]
        let changed = ElementValues<TextContract>(changed: [.text, .fontSize], reading: { held[$0] })
        XCTAssertEqual(TextMembers.words(changed), "SAVE")
        let look = try XCTUnwrap(TextMembers.look(changed))
        XCTAssertEqual(look.size, 17)
        XCTAssertEqual(look.color, Color(red: 255, green: 0, blue: 0).memberValue)

        let still = ElementValues<TextContract>(changed: [.padding], reading: { held[$0] })
        XCTAssertNil(TextMembers.words(still))
        XCTAssertNil(TextMembers.look(still))
        XCTAssertEqual(TextMembers.look(of: still), look, "the whole look, changed or not")

        let fixed = ElementValues<TextContract>(changed: [.isFontAutoScalingEnabled]) {
            $0 == .isFontAutoScalingEnabled ? .bool(false) : held[$0]
        }
        XCTAssertEqual(TextMembers.look(fixed)?.scales, false, "the look where only its scaling changed")
    }

    /// A slant the tree gives - upright included - is the tree's: a toolkit whose theme draws words italic draws
    /// them upright then; given nothing, the theme's own stands.
    func testASlantTheTreeGivesIsTheTrees() {
        let none = ElementValues<ButtonContract>(changed: [.fontAttributes]) {
            $0 == .fontAttributes ? ([] as FontAttributes).memberValue : nil
        }
        XCTAssertTrue(TextMembers.look(of: none).attributesGiven, "upright given")
        XCTAssertFalse(TextMembers.look(of: ElementValues<ButtonContract>(changed: []) { _ in nil }).attributesGiven)

        var run = TextLook()
        run.attributesGiven = true
        var label = TextLook()
        label.attributes = .italic
        XCTAssertEqual(run.over(label).attributes, [], "a run given upright stands upright in an italic label")
        XCTAssertEqual(TextLook().over(label).attributes, .italic, "a run given nothing takes its label's")
    }

    /// A run given no space between its letters, or no lines, stands so in a label that gives them; a run given
    /// nothing takes its label's. Read as a host reads them, off the tree.
    func testARunGivenNoSpacingOrLinesStandsSoInALabelThatGivesThem() throws {
        let runtime = HostRuntime.still()
        var span = HostPatch(id: .named("span"), type: .textSpan)
        span.properties[.text] = .string("plain")
        span.properties[.letterSpacing] = .number(0)
        span.properties[.textDecorations] = .enumeration(0)
        var said = HostPatch(id: .named("said"), type: .textSpan)
        said.properties[.text] = .string("as the label")
        var spans = HostPatch(id: .named("spans"), type: .textSpans)
        spans.children = .arranged([span, said])
        var label = HostPatch(id: .named("label"), type: .text)
        label.properties[.letterSpacing] = .number(4)
        label.properties[.textDecorations] = .enumeration(TextDecorations.underline.rawValue)
        label.children = .arranged([spans])
        runtime.tree.apply(label, complete: true)
        let mounted = try XCTUnwrap(runtime.tree.root)
        let runs = try XCTUnwrap(mounted.textRuns).map { $0.look.over(mounted.textLook) }

        XCTAssertEqual(runs.map(\.letterSpacing), [0, 4])
        XCTAssertEqual(runs.map(\.decorations), [[], .underline])
    }

    /// A style and a weight are read from the tree, changed or not, and a run takes its label's where it says none.
    func testARoleAndAWeightAreTheTreesOrTheLabels() throws {
        let held: [PropertyKey: MemberValue] = [.textRole: TextRole.title.memberValue, .fontWeight: FontWeight.semibold.memberValue]
        let look = try XCTUnwrap(TextMembers.look(ElementValues<TextContract>(changed: [.textRole]) { held[$0] }))
        XCTAssertEqual(look.role, .title)
        XCTAssertEqual(look.weight, .semibold)
        XCTAssertNotNil(TextMembers.look(ElementValues<TextContract>(changed: [.fontWeight]) { held[$0] }),
                        "the look where only its weight changed")

        var run = TextLook()
        run.weight = .bold
        XCTAssertEqual(run.over(look).role, .title, "a run given no style takes its label's")
        XCTAssertEqual(run.over(look).weight, .bold, "a run's own weight")
        XCTAssertEqual(TextLook().over(look).weight, .semibold, "a run given no weight takes its label's")
    }

    /// A family is read off the tree as it was written - a name, the platform's own said, its letters of one
    /// width - and a toolkit taking a family by name is handed the name written or its own name for the platform's.
    func testAFamilyIsTheTreesAndItsNameTheToolkitsOwn() throws {
        func look(_ family: FontFamily?) throws -> TextLook {
            let held: [PropertyKey: MemberValue] = family.map { [.fontFamily: $0.memberValue] } ?? [:]
            return try XCTUnwrap(TextMembers.look(ElementValues<TextContract>(changed: [.fontFamily]) { held[$0] }))
        }
        func name(_ family: FontFamily?) throws -> String? {
            try look(family).familyName(monospaced: "Mono", system: "Own")
        }
        XCTAssertEqual(try look("Inter").family, "Inter")
        XCTAssertEqual(try look(.system).family, .system)
        XCTAssertEqual(try look(.monospaced).family, .monospaced)
        XCTAssertNil(try look(nil).family)

        XCTAssertEqual(try name("Inter"), "Inter", "a name as written")
        XCTAssertEqual(try name(.monospaced), "Mono", "the toolkit's own name for letters of one width")
        XCTAssertEqual(try name(.system), "Own", "and for the platform's own font said")
        XCTAssertNil(try name(nil), "no family said, no name")
    }

    /// A run's own family stands over its label's - the platform's own said as much as a name - and a run saying
    /// none takes its label's.
    func testARunsOwnFamilyStandsOverItsLabels() {
        func family(_ run: FontFamily?, over label: FontFamily?) -> FontFamily? {
            var (runLook, labelLook) = (TextLook(), TextLook())
            (runLook.family, labelLook.family) = (run, label)
            return runLook.over(labelLook).family
        }
        XCTAssertEqual(family(.system, over: "Inter"), .system, "the platform's own font said, in a named label")
        XCTAssertEqual(family(.system, over: .monospaced), .system)
        XCTAssertEqual(family(.monospaced, over: nil), .monospaced)
        XCTAssertEqual(family("Menlo", over: .monospaced), "Menlo")
        XCTAssertEqual(family(nil, over: "Inter"), "Inter", "a run saying none takes its label's")
        XCTAssertEqual(family(nil, over: .monospaced), .monospaced)
        XCTAssertNil(family(nil, over: nil))
    }

    /// A label takes a new look's font, scaling and color and keeps its own spacing, lines and decorations.
    func testALabelTakesAFontAndAColorKeepingItsLines() {
        var shown = TextLook()
        shown.letterSpacing = 2
        shown.lineHeight = 1.5
        shown.decorations = .underline
        var look = TextLook()
        look.role = .caption
        look.size = 11
        look.weight = .medium
        look.attributes = .italic
        look.attributesGiven = true
        look.family = "Menlo"
        look.color = Color.red.memberValue
        look.scales = false
        shown.adopt(fontAndColorOf: look)

        var expected = look
        expected.letterSpacing = 2
        expected.lineHeight = 1.5
        expected.decorations = .underline
        XCTAssertEqual(shown, expected)
    }

    /// The size and the weight the tree gives stand over the role's; where it gives none, the role's stand, and
    /// with no role, the host's own.
    func testTheTreesSizeAndWeightStandOverTheRoles() {
        var look = TextLook()
        look.role = .title
        XCTAssertTrue(look.standing(roleSize: 28, roleWeight: .semibold) == (28, .semibold), "the role's")
        look.size = 13
        look.weight = .regular
        XCTAssertTrue(look.standing(roleSize: 28, roleWeight: .semibold) == (13, .regular), "the tree's")
        XCTAssertTrue(TextLook().standing(roleSize: nil, roleWeight: nil) == (nil, nil), "the host's own")
    }

    /// A weight is weighed by its number, 400 to 700, and a font's number reads as the weight nearest it.
    func testAWeightIsWeighedByItsNumber() {
        XCTAssertEqual(FontWeight.allCases.map(\.number), [400, 500, 600, 700])
        XCTAssertEqual([100, 400, 449, 450, 451, 510, 590, 650, 700, 900].map { FontWeight(nearest: Double($0)) },
                       [.regular, .regular, .regular, .regular, .medium, .medium, .semibold, .semibold, .bold, .bold])
    }

    /// A weight the host reads as no number is the regular one, and never stops the application.
    func testAWeightOfNoNumberIsRegular() {
        XCTAssertEqual(FontWeight(nearest: .nan), .regular)
        XCTAssertEqual(FontWeight(nearest: .infinity), .bold)
        XCTAssertEqual(FontWeight(nearest: -.infinity), .regular)
    }

    /// A number that is none - NaN, infinite - is no value to any host reading an element: a label's look reads no
    /// size, no line height and no space between its letters, which a toolkit's whole units cannot hold.
    func testANumberThatIsNoneIsNoValueOfAnElement() throws {
        let runtime = HostRuntime.still()
        var text = HostPatch(id: .named("text"), type: .text)
        text.properties = [
            .letterSpacing: .number(.nan), .fontSize: .number(.infinity), .lineHeight: .number(-.infinity),
            .opacity: .number(.nan),
        ]
        runtime.tree.apply(text, complete: true)
        let element = try XCTUnwrap(runtime.tree.root)

        XCTAssertNil(element.value(.opacity))
        XCTAssertEqual(element.textLook.letterSpacing, 0)
        XCTAssertNil(element.textLook.size)
        XCTAssertNil(element.textLook.lineHeight)
    }

    /// Words follow the user's text size unless the tree says not: a run scales only where neither it nor its label
    /// says no.
    func testWordsScaleWithTheUsersTextSizeUnlessTheTreeSaysNot() {
        XCTAssertTrue(TextLook().scales, "on where nothing is said")
        var fixed = TextLook()
        fixed.scales = false
        XCTAssertFalse(TextLook().over(fixed).scales, "a run over a label that does not scale")
        XCTAssertFalse(fixed.over(TextLook()).scales, "a run that does not scale over a label that does")
    }

    /// Wrapped words held to a number of lines end the last with an ellipsis; words free of a limit, or kept to
    /// one line by their break, end with none of their own.
    func testWrappedWordsHeldToSomeLinesEndWithAnEllipsis() {
        XCTAssertTrue(LineBreak.wordWrap.endsWithEllipsis(maximum: 2))
        XCTAssertTrue(LineBreak.characterWrap.endsWithEllipsis(maximum: 1))
        XCTAssertFalse(LineBreak.wordWrap.endsWithEllipsis(maximum: nil))
        XCTAssertFalse(LineBreak.wordWrap.endsWithEllipsis(maximum: 0), "no more than nothing is no limit")
        XCTAssertFalse(LineBreak.noWrap.endsWithEllipsis(maximum: 2), "one line, cut")
        XCTAssertFalse(LineBreak.tailTruncation.endsWithEllipsis(maximum: 2), "its own ellipsis, on its one line")
    }

    /// A break that does not wrap keeps one line; wrapped words stand on the lines allowed, none where none are or
    /// more than a toolkit counts.
    func testABreakAllowsItsLines() {
        XCTAssertEqual(LineBreak.tailTruncation.lines(maximum: 3), 1)
        XCTAssertEqual(LineBreak.noWrap.lines(maximum: nil), 1)
        XCTAssertEqual(LineBreak.wordWrap.lines(maximum: 3), 3)
        XCTAssertNil(LineBreak.characterWrap.lines(maximum: 0))
        XCTAssertNil(LineBreak.wordWrap.lines(maximum: nil))
        XCTAssertNil(LineBreak.wordWrap.lines(maximum: Int(Int32.max) + 1), "more lines than a toolkit counts: no bound")
        XCTAssertEqual(LineBreak.wordWrap.lines(maximum: Int(Int32.max)), Int(Int32.max))
        XCTAssertTrue(LineBreak.middleTruncation.truncates)
        XCTAssertFalse(LineBreak.wordWrap.truncates)
    }

    /// The space between letters is a share of the font's size; nothing for a size that is none.
    func testLetterSpacingIsAShareOfTheFontsSize() {
        var look = TextLook()
        look.letterSpacing = 2
        XCTAssertEqual(look.letterSpacing(inEmsOf: 16), 0.125)
        XCTAssertEqual(look.letterSpacing(inEmsOf: 0), 0)
    }

    /// Words past their bound are cut to the characters that fit - an emoji one character - and words within it,
    /// or with no bound, are left.
    func testTypedWordsAreCutToTheirBound() {
        XCTAssertEqual(InputWordsArithmetic.cut("Adam", toBound: 3), "Ada")
        XCTAssertEqual(InputWordsArithmetic.cut("a👍🏽b", toBound: 2), "a👍🏽")
        XCTAssertNil(InputWordsArithmetic.cut("Ada", toBound: 3))
        XCTAssertNil(InputWordsArithmetic.cut("Ada", toBound: nil))
    }

    /// A field holds what the user typed in its case, then cut to its bound; words already so, or still being composed,
    /// are held as typed.
    func testAFieldHoldsTypedWordsInItsCaseWithinItsBound() {
        XCTAssertEqual(InputWordsArithmetic.held("Mixed", in: .uppercase, toBound: nil, composing: false), "MIXED")
        XCTAssertEqual(InputWordsArithmetic.held("Mixed", in: .lowercase, toBound: 3, composing: false), "mix")
        XCTAssertEqual(InputWordsArithmetic.held("Mixed", in: nil, toBound: 3, composing: false), "Mix")
        XCTAssertNil(InputWordsArithmetic.held("MIXED", in: .uppercase, toBound: 5, composing: false))
        XCTAssertNil(InputWordsArithmetic.held("Mixed", in: TextCase.none, toBound: nil, composing: false))
        XCTAssertNil(
            InputWordsArithmetic.held("zhongguo", in: .uppercase, toBound: 4, composing: true),
            "words an input method still composes are held as typed, until they are committed")
    }

    /// Words going into a field before they stand there - where a toolkit asks before it inserts - go in the field's
    /// case, cut to the characters that fit beside the words held: an emoji whole or not at all, none where the bound
    /// is reached.
    func testWordsGoingInAreCasedAndCutToWhatFitsBesideTheHeld() {
        XCTAssertEqual(InputWordsArithmetic.fitting("👍🏽b", beside: "a", toBound: 2), "👍🏽")
        XCTAssertEqual(InputWordsArithmetic.fitting("m", beside: "Ada", toBound: 3), "")
        XCTAssertNil(InputWordsArithmetic.fitting("d", beside: "A", toBound: 3))
        XCTAssertNil(InputWordsArithmetic.fitting("Adam", beside: "", toBound: nil))
        XCTAssertEqual(InputWordsArithmetic.fitting("ab", beside: "X", in: .uppercase, toBound: 2), "A")
        XCTAssertEqual(InputWordsArithmetic.fitting("Ada", beside: "", in: .lowercase, toBound: nil), "ada")
        XCTAssertNil(InputWordsArithmetic.fitting("ADA", beside: "", in: .uppercase, toBound: 5))
    }

    /// Words going in are measured as they will stand at the place they go in - a mark joining the letter before
    /// it, a flag's second half joining its first - not as characters of their own beside the held: what joins fits
    /// at the bound, and what stands alone does not.
    func testWordsGoingInAreMeasuredAsTheyJoinWhereTheyGoIn() {
        XCTAssertNil(InputWordsArithmetic.fitting("\u{301}", beside: "e", toBound: 1), "a mark joins the e before it")
        XCTAssertNil(InputWordsArithmetic.fitting("🇱", beside: "🇵", toBound: 1), "a flag's second half joins its first")
        XCTAssertEqual(InputWordsArithmetic.fitting("x", beside: "e", toBound: 1), "", "a letter of its own")
        XCTAssertNil(InputWordsArithmetic.fitting("\u{301}", beside: "ex", atScalar: 1, toBound: 2),
            "joining the e inside")
        XCTAssertEqual(InputWordsArithmetic.fitting("\u{301}y", beside: "ex", atScalar: 1, toBound: 2), "\u{301}",
            "the mark joins, the y stands alone")
        XCTAssertEqual(InputWordsArithmetic.fitting("yz", beside: "ab", atScalar: 0, toBound: 3), "y", "at the start")
        XCTAssertNil(InputWordsArithmetic.fitting("x", beside: "ab", atScalar: 9, toBound: 3),
            "a place past the words is their end")
    }

    /// What goes in is the longest first part of the words that fits beside the held, as the joined words count,
    /// at every place and bound: the same answer a count of every first part gives.
    func testWhatGoesInIsTheLongestFirstPartThatFitsAsJoined() {
        let fragments = ["", "a", "e", "\u{301}", "\u{301}x", "🇵", "🇱", "🇵🇱", "👩🏽‍💻", "\u{200D}💻", "ab", "\r", "\n"]
        for held in fragments {
            let scalars = Array(held.unicodeScalars)
            for inserted in fragments {
                for place in 0...scalars.count {
                    let before = String(String.UnicodeScalarView(scalars.prefix(place)))
                    let after = String(String.UnicodeScalarView(scalars.dropFirst(place)))
                    for bound in 0...3 {
                        let parts = (0...inserted.count).map { String(inserted.prefix($0)) }
                        let longest = parts.last { (before + $0 + after).count <= bound } ?? ""
                        let going = InputWordsArithmetic.fitting(inserted, beside: held, atScalar: place,
                            toBound: bound) ?? inserted
                        XCTAssertEqual(
                            going, longest,
                            "\(inserted.debugDescription) into \(held.debugDescription) at \(place) within \(bound)")
                    }
                }
            }
        }
    }

    /// A selection in characters reaches a toolkit in the UTF-16 units those characters take, its ends kept within
    /// the words.
    func testASelectionIsCountedInUTF16Units() {
        let words = "👍🏽ab"
        XCTAssertTrue(InputWordsArithmetic.utf16Selection(start: 1, length: 1, in: words) == (4, 1))
        XCTAssertTrue(InputWordsArithmetic.utf16Selection(start: 0, length: 9, in: words) == (0, 6))
        XCTAssertTrue(InputWordsArithmetic.utf16Selection(start: -2, length: 0, in: words) == (0, 0))
    }

    /// A selection in characters reaches a toolkit counting Unicode scalars in the scalars those characters take:
    /// an emoji of several scalars is one character, and the one after it is not inside it.
    func testASelectionIsCountedInScalars() {
        let words = "👩🏽‍💻x"
        XCTAssertTrue(InputWordsArithmetic.scalarSelection(start: 1, length: 1, in: words) == (4, 1))
        XCTAssertTrue(InputWordsArithmetic.scalarSelection(start: 0, length: 1, in: words) == (0, 4))
        XCTAssertTrue(InputWordsArithmetic.scalarSelection(start: 0, length: 9, in: words) == (0, 5))
        XCTAssertTrue(InputWordsArithmetic.scalarSelection(start: -2, length: 0, in: words) == (0, 0))
    }

    /// A selection a toolkit tells in its own units reads back in characters: every selection in characters comes
    /// back as it went, and an end falling inside a character takes that character - the start from its beginning,
    /// the end past it; a caret stays a caret.
    func testASelectionInAToolkitsUnitsReadsBackInCharacters() {
        let words = "👩🏽‍💻ab👩🏽‍💻e\u{301}g"
        let count = words.count
        for start in 0...count {
            for length in 0...(count - start) {
                let utf16 = InputWordsArithmetic.utf16Selection(start: start, length: length, in: words)
                let scalars = InputWordsArithmetic.scalarSelection(start: start, length: length, in: words)
                XCTAssertTrue(InputWordsArithmetic.characterSelection(utf16Start: utf16.start, length: utf16.length,
                    in: words)
                    == (start, length), "\(start) \(length) in UTF-16")
                XCTAssertTrue(InputWordsArithmetic.characterSelection(scalarStart: scalars.start,
                    length: scalars.length, in: words)
                    == (start, length), "\(start) \(length) in scalars")
            }
        }
        XCTAssertTrue(InputWordsArithmetic.characterSelection(scalarStart: 2, length: 0, in: words) == (0, 0),
            "inside the emoji")
        XCTAssertTrue(InputWordsArithmetic.characterSelection(scalarStart: 2, length: 3, in: words) == (0, 2),
            "into the a")
        XCTAssertTrue(InputWordsArithmetic.characterSelection(utf16Start: 99, length: 5, in: words) == (count, 0),
            "past the end")
    }

    /// Each end of a selection is kept within the words before any arithmetic: a start or a length as large as a
    /// number gets - a program's, never a user's - selects nothing at the end, in either unit.
    func testASelectionsEndsAreKeptWithinTheWordsBeforeAnyArithmetic() {
        let cases: [(start: Int, length: Int, selects: (Int, Int))] = [
            (Int.max, 1, (3, 0)), (1, Int.max, (1, 2)), (Int.max, Int.max, (3, 0)), (Int.min, Int.max, (0, 3)),
            (Int.min, Int.min, (0, 0)),
        ]
        for (start, length, selects) in cases {
            let utf16 = InputWordsArithmetic.utf16Selection(start: start, length: length, in: "abc")
            let scalars = InputWordsArithmetic.scalarSelection(start: start, length: length, in: "abc")
            XCTAssertTrue(utf16 == selects, "\(start), \(length): \(utf16)")
            XCTAssertTrue(scalars == selects, "\(start), \(length): \(scalars)")
        }
    }

    /// A picker is given its options where they changed, and its selection only where the tree changed it or the
    /// options - a place no option stands at is none.
    func testAPickersSelectionIsWrittenOnlyWhereTheTreeChangedIt() {
        var picker = PickerOptions()
        let sizes = ["S", "M"].map { ShownChoice($0, picture: nil) }
        let first = picker.write(sizes, selectedIndex: 1, selectedIndexChanged: false)
        XCTAssertEqual(first.options, sizes)
        XCTAssertTrue(first.writesSelection, "new options bring their selection")
        XCTAssertEqual(first.selectedIndex, 1)

        let again = picker.write(sizes, selectedIndex: 0, selectedIndexChanged: false)
        XCTAssertNil(again.options)
        XCTAssertFalse(again.writesSelection, "the user's selection is not argued with")

        let program = picker.write(sizes, selectedIndex: 5, selectedIndexChanged: true)
        XCTAssertTrue(program.writesSelection)
        XCTAssertNil(program.selectedIndex, "a place no option stands at is none")

        // Two values of one name that changed places: nothing a host shows tells them apart but their numbers.
        let alike = { (numbers: [Int]) in numbers.map { ShownChoice("Document", picture: nil, number: $0) } }
        _ = picker.write(alike([0, 1]), selectedIndex: 0, selectedIndexChanged: true)
        XCTAssertNotNil(picker.write(alike([1, 0]), selectedIndex: 0, selectedIndexChanged: false).options)
        XCTAssertNil(picker.write(alike([1, 0]), selectedIndex: 0, selectedIndexChanged: false).options)
    }

    /// Words stand at the edge their alignment names as the layout reads: a line's start on the left left to right
    /// and on the right right to left, its end the other way, the middle either way.
    func testAnAlignmentStandsAtTheEdgeTheDirectionReads() {
        XCTAssertEqual(TextAlignment.start.side(in: .leftToRight), .left)
        XCTAssertEqual(TextAlignment.start.side(in: .rightToLeft), .right)
        XCTAssertEqual(TextAlignment.end.side(in: .leftToRight), .right)
        XCTAssertEqual(TextAlignment.end.side(in: .rightToLeft), .left)
        XCTAssertEqual(TextAlignment.center.side(in: .rightToLeft), .center)
    }

    /// A look says a font where it says any part of one - a style, a size, a weight, a slant or digits, a family,
    /// words that hold still - and none where it says only the words' color: the platform's own font stands then.
    func testALookSaysAFontOnlyWhereItSaysAPartOfOne() {
        var colored = TextLook()
        colored.color = Color.red.memberValue
        XCTAssertFalse(TextLook().saysFont)
        XCTAssertFalse(colored.saysFont)
        let parts: [(inout TextLook) -> Void] = [
            { $0.role = .headline }, { $0.size = 20 }, { $0.weight = .bold }, { $0.attributesGiven = true },
            { $0.family = "Courier New" }, { $0.scales = false },
        ]
        for part in parts {
            var look = TextLook()
            part(&look)
            XCTAssertTrue(look.saysFont, "\(look)")
        }
    }
}
