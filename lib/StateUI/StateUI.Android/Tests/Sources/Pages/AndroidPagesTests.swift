// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid
@testable import StateUIAndroid
import StateUIConformance
import XCTest

final class AndroidPagesTests: XCTestCase {
    static var allTests: [(String, (AndroidPagesTests) -> () throws -> Void)] {
        [
            ("testAClosedEditorLeavesHardwareInputOnANeutralView", testAClosedEditorLeavesHardwareInputOnANeutralView),
            ("testAFullScreenSheetsBarDeterminesTheStatusWords", testAFullScreenSheetsBarDeterminesTheStatusWords),
            ("testSystemBackPopsAHiddenBarPageBeforeItsSheet", testSystemBackPopsAHiddenBarPageBeforeItsSheet),
            ("testTheStatusWordsFollowTheDetailColumnsTabBar", testTheStatusWordsFollowTheDetailColumnsTabBar),
            ("testAnOpenToolbarPickerChoosesTheDocumentItShowed", testAnOpenToolbarPickerChoosesTheDocumentItShowed),
            ("testAFootBarsActionsStandClearOfTheSystemsSides", testAFootBarsActionsStandClearOfTheSystemsSides),
            ("testAScrollerKeepsClearAcrossItsStationaryAxis", testAScrollerKeepsClearAcrossItsStationaryAxis),
            ("testAPageWhoseContentIsHiddenStandsItsBars", testAPageWhoseContentIsHiddenStandsItsBars),
            ("testAProgramTakingASearchOffTheBarKeepsItsWords", testAProgramTakingASearchOffTheBarKeepsItsWords),
            ("testASearchThatGoesTakesItsMagnifierWithIt", testASearchThatGoesTakesItsMagnifierWithIt),
            ("testTheSearchActionTakesTheFieldsEnablement", testTheSearchActionTakesTheFieldsEnablement),
            ("testTheStatusBarsWordsAreTheThemesAboveAStacksTopInset", testTheStatusBarsWordsAreTheThemesAboveAStacksTopInset),
            ("testADrawerStandsAtTheEdgeTheLanguageStartsFrom", testADrawerStandsAtTheEdgeTheLanguageStartsFrom),
            ("testABarsActionShowingItsWordsAloneStandsWithoutItsPicture", testABarsActionShowingItsWordsAloneStandsWithoutItsPicture),
            ("testSingleWindowPageAttachesItsNativeToolbarsAsTheirItemsChange", testSingleWindowPageAttachesItsNativeToolbarsAsTheirItemsChange),
            ("testAStackShowsItsTopPageUnderItsBarAndGoesBack", testAStackShowsItsTopPageUnderItsBarAndGoesBack),
            ("testAPageStandsOnTheThemesGroundWhereTheWindowPaintsNone", testAPageStandsOnTheThemesGroundWhereTheWindowPaintsNone),
            ("testAPageStandsOnItsWindowsColor", testAPageStandsOnItsWindowsColor),
            ("testTabsOnAStackNameTheBarByTheirOwnTitle", testTabsOnAStackNameTheBarByTheirOwnTitle),
            ("testWordsOnAPaintedBarFollowHowDarkItIs", testWordsOnAPaintedBarFollowHowDarkItIs),
            ("testTheStatusBarsWordsFollowThePaintedBarUnderThem", testTheStatusBarsWordsFollowThePaintedBarUnderThem),
            ("testABarsColorTravelsOnTheDisplaysFrames", testABarsColorTravelsOnTheDisplaysFrames),
            ("testAPushAndAPopAreHeardByThePagesInOrder", testAPushAndAPopAreHeardByThePagesInOrder),
            ("testTheBarOpensTheSidebarAndBackClosesIt", testTheBarOpensTheSidebarAndBackClosesIt),
            ("testADetailWhoseLastTabWentKeepsTheSidebarsToggle", testADetailWhoseLastTabWentKeepsTheSidebarsToggle),
            ("testEmptySidebarTabsLeaveNoOldActions", testEmptySidebarTabsLeaveNoOldActions),
            ("testTheSidebarsOwnBarHidesItAndTheDetailsShowsIt", testTheSidebarsOwnBarHidesItAndTheDetailsShowsIt),
            ("testTheSidebarBesideTheDetailMovesWithIt", testTheSidebarBesideTheDetailMovesWithIt),
            ("testTheDetailsWordsStandWhereTheSidebarRests", testTheDetailsWordsStandWhereTheSidebarRests),
            ("testWithMotionReducedTheDetailsWordsRestAsTallAsTheyAre", testWithMotionReducedTheDetailsWordsRestAsTallAsTheyAre),
            ("testEveryBoxOfAScrolledPageFollowsTheSlide", testEveryBoxOfAScrolledPageFollowsTheSlide),
            ("testAPushedPageKeepsTheSidebarsToggleBeforeTheWayBack", testAPushedPageKeepsTheSidebarsToggleBeforeTheWayBack),
            ("testAPushedPageShowsOnlyTheWayBackWhereTheSidebarViewOffersNoToggle", testAPushedPageShowsOnlyTheWayBackWhereTheSidebarViewOffersNoToggle),
            ("testTheSidebarsBarStandsAsHighAsTheDetails", testTheSidebarsBarStandsAsHighAsTheDetails),
            ("testTheSidebarBesideTheDetailStandsApartByALine", testTheSidebarBesideTheDetailStandsApartByALine),
            ("testALayoutWhileTheDrawerSlidesLeavesItSliding", testALayoutWhileTheDrawerSlidesLeavesItSliding),
            ("testASidebarWithNoPictureOpensFromTheMenuGlyph", testASidebarWithNoPictureOpensFromTheMenuGlyph),
            ("testAClosedDrawerStandsInvisible", testAClosedDrawerStandsInvisible),
            ("testADrawerUnderAClearWindowStandsOnASurfaceOfItsOwn", testADrawerUnderAClearWindowStandsOnASurfaceOfItsOwn),
            ("testATabSelectedShowsItsPageAndSaysSo", testATabSelectedShowsItsPageAndSaysSo),
            ("testTheRowMarksTheTabShown", testTheRowMarksTheTabShown),
            ("testAPagesToolbarItemsAreTheBarsActions", testAPagesToolbarItemsAreTheBarsActions),
            ("testGroupsBehindTheOverflowAreSectionsOfItsMenu", testGroupsBehindTheOverflowAreSectionsOfItsMenu),
            ("testThePagesSearchIsTheBarsSearchActionHoldingItsField", testThePagesSearchIsTheBarsSearchActionHoldingItsField),
            ("testASearchStandsOnTheBarItIsWrittenOn", testASearchStandsOnTheBarItIsWrittenOn),
            ("testCollapsingTheBarsSearchEmptiesItsState", testCollapsingTheBarsSearchEmptiesItsState),
            ("testALeadingGroupStandsFirstAmongTheActions", testALeadingGroupStandsFirstAmongTheActions),
            ("testTheBarsActionsStandInItsWordsColor", testTheBarsActionsStandInItsWordsColor),
            ("testABarGivenNoForegroundStandsInTheThemesAgain", testABarGivenNoForegroundStandsInTheThemesAgain),
            ("testActionsCaptionedAlikeStandWhereEachIsPlaced", testActionsCaptionedAlikeStandWhereEachIsPlaced),
            ("testTheBarRestoresSearchOnReturnToThePage", testTheBarRestoresSearchOnReturnToThePage),
            ("testAStackAndItsPagesSayHowTheBarAndThePageLook", testAStackAndItsPagesSayHowTheBarAndThePageLook),
            ("testTabsOfStacksOnAStackStandUnderOneBar", testTabsOfStacksOnAStackStandUnderOneBar),
            ("testATabsAndAnActionsPicturesStandAtTheIconSize", testATabsAndAnActionsPicturesStandAtTheIconSize),
            ("testASheetPresentsOverThePageAndBackTakesItDown", testASheetPresentsOverThePageAndBackTakesItDown),
            ("testASheetStandsOnACardAsLargeAsItsPageInAWideWindow", testASheetStandsOnACardAsLargeAsItsPageInAWideWindow),
            ("testASheetsCardHoldsTheBarAtItsPagesFoot", testASheetsCardHoldsTheBarAtItsPagesFoot),
            ("testASheetCrossesFromCardToWindowAsTheWindowDoes", testASheetCrossesFromCardToWindowAsTheWindowDoes),
            ("testAPageStandsClearOfTheSystemsBarsUnlessItSaysSo", testAPageStandsClearOfTheSystemsBarsUnlessItSaysSo),
            ("testARootDrawnEdgeToEdgeHearsTheStatusBar", testARootDrawnEdgeToEdgeHearsTheStatusBar),
            ("testAStacksBarReachesUnderTheStatusBar", testAStacksBarReachesUnderTheStatusBar),
            ("testAStacksInsetsStandAroundItsBarAndItsPages", testAStacksInsetsStandAroundItsBarAndItsPages),
            ("testAPagesScrollerUnderTheNavigationBarKeepsItsLastRowClear", testAPagesScrollerUnderTheNavigationBarKeepsItsLastRowClear),
            ("testAPagesScrollerKeepsTheBarsClearAsItsAxesChange", testAPagesScrollerKeepsTheBarsClearAsItsAxesChange),
            ("testASheetStaysAsTheArrangementUnderItChanges", testASheetStaysAsTheArrangementUnderItChanges),
            ("testASheetStaysAsTheWindowIsArrangedAnew", testASheetStaysAsTheWindowIsArrangedAnew),
            ("testThePageUnderPagesTheProgramTakesDownShowsAgain", testThePageUnderPagesTheProgramTakesDownShowsAgain),
            ("testAnArrangementTheWindowShowsInsteadAppears", testAnArrangementTheWindowShowsInsteadAppears),
            ("testTheWindowsOverlayStandsOverItsPagesAndLetsATouchBesideItThrough", testTheWindowsOverlayStandsOverItsPagesAndLetsATouchBesideItThrough),
            ("testTabsInTheDetailHaveTheColumnsBar", testTabsInTheDetailHaveTheColumnsBar),
            ("testAnUnboundTabChangesTheBarOfTheStackAroundIt", testAnUnboundTabChangesTheBarOfTheStackAroundIt),
            ("testTheStatusBarFollowsOnlyTheTabBarUnderIt", testTheStatusBarFollowsOnlyTheTabBarUnderIt),
            ("testTheDriverCanPressTheActionItReadsOnALoneTab", testTheDriverCanPressTheActionItReadsOnALoneTab),
        ]
    }

    func testSingleWindowPageAttachesItsNativeToolbarsAsTheirItemsChange() {
        onMainActor {
            let showsTop = State(wrappedValue: true), showsFoot = State(wrappedValue: true)
            let host = AndroidRuntime.running {
                Text("Desk")
                    .toolbar { if showsTop.wrappedValue { Button("Keep layout") {} } }
                    .toolbar(.bottom) { if showsFoot.wrappedValue { Text("Saved") } }
            }
            defer { host.finish() }
            let toolbar = Java.findClass("android/widget/Toolbar")
            @MainActor func count(in view: jobject) -> Int {
                if Java.jni.IsInstanceOf(Java.env, view, toolbar) != 0 { return 1 }
                guard Java.jni.IsInstanceOf(Java.env, view, JavaAPI.viewGroup) != 0 else { return 0 }
                return (0..<Java.callInt(view, TestJava.getChildCount)).reduce(0) { result, index in
                    result + (Java.callObject(view, TestJava.getChildAt, .int(index)).map { count(in: $0) } ?? 0)
                }
            }
            @MainActor func attached() -> Int { Java.frame { count(in: host.root.reference) } }
            host.layOut()
            XCTAssertEqual(attached(), 2, "the native action bar and status toolbar")
            showsTop.wrappedValue = false
            host.settle { attached() == 1 }
            XCTAssertEqual(attached(), 1)
            showsFoot.wrappedValue = false
            host.settle { attached() == 0 }
            XCTAssertEqual(attached(), 0, "a page with no toolbar items shows no bar")
            showsTop.wrappedValue = true
            host.settle { attached() == 1 }
            XCTAssertEqual(attached(), 1, "the same page's action bar comes back")
        }
    }

    /// The bar of tabs in a sidebar's detail stands under the system's status bar, whose words are read on it.
    func testTheStatusWordsFollowTheDetailColumnsTabBar() throws {
        try onMainActor {
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                SidebarView {
                    Text("Folders")
                } detail: {
                    TabView([0, 1]) { index in
                        Text("Page \(index)").pageTitle("Tab \(index)")
                    }
                    .barBackground(Color(red: 0, green: 0, blue: 128))
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            driver.standUnderSystemBars(top: 24, bottom: 0)
            driver.step()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            XCTAssertTrue(split.detailColumn.showsBar)
            XCTAssertEqual(split.detailColumn.bar.words, .light)
            XCTAssertEqual(host.statusWords, .light,
                           "the system drew dark words on the dark detail bar")
        }
    }

    /// A bar's menu left open as its picker's options move chooses the value its row was shown for: Android keeps the native
    /// items, and two documents of one name read alike.
    func testAnOpenToolbarPickerChoosesTheDocumentItShowed() throws {
        try onMainActor {
            let documents = State(wrappedValue: ["Document#1", "Document#2"])
            let chosen = State<String?>(wrappedValue: nil)
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Draft").toolbar {
                        Picker(documents.wrappedValue, selection: chosen.projectedValue) {
                            _ in "Document"
                        }
                        .placeholder("Choose")
                    }
                } destination: { _ in Text("Next") }
            }
            let stack = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let menu = try XCTUnwrap(Java.callObject(stack.bar.reference, TestMenus.getMenu))
            let menus = Java.findClass("android/view/Menu")
            let find = Java.method(menus, "findItem", "(I)Landroid/view/MenuItem;")
            let submenu = Java.method(
                Java.findClass("android/view/MenuItem"),
                "getSubMenu", "()Landroid/view/SubMenu;")
            let head = try XCTUnwrap(Java.callObject(menu, find, .int(1)))
            let opened = JavaObject(try XCTUnwrap(Java.callObject(head, submenu)))
            let choose = Java.method(menus, "performIdentifierAction", "(II)Z")

            documents.wrappedValue.reverse()
            host.runtime.pump.turn()

            XCTAssertTrue(Java.callBool(opened.reference, choose, .int(3), .int(0)))
            host.runtime.pump.turn()
            XCTAssertEqual(chosen.wrappedValue, "Document#2",
                           "the open toolbar menu chose the other document")
        }
    }

    /// The root under a bar with its title and no way back; a pushed page with the way back; back pops it.
    func testAStackShowsItsTopPageUnderItsBarAndGoesBack() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let host = AndroidRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root")
                } destination: { number in
                    TitledPage(title: "Detail \(number)")
                }
            }
            host.layOut()
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(navigation.bar.content.title, "Root")
            XCTAssertEqual(navigation.bar.content.navigation, .none)
            XCTAssertFalse(host.goBack(), "no way back from the root")

            path.wrappedValue.append(7)
            host.runtime.pump.turn()
            XCTAssertEqual(navigation.bar.content.title, "Detail 7")
            XCTAssertEqual(navigation.bar.content.navigation, .back)
            XCTAssertEqual(navigation.heldViews().count, 2, "the bar and the top page")

            XCTAssertTrue(host.goBack())
            XCTAssertEqual(path.wrappedValue, [])
            XCTAssertEqual(navigation.bar.content.title, "Root")
        }
    }

    func testAClosedEditorLeavesHardwareInputOnANeutralView() throws {
        try onMainActor {
            let driver = AndroidDriver()
            defer { driver.close() }
            let path = State(wrappedValue: [Int]())
            let actions = State(wrappedValue: 0)
            _ = driver.start(clock: nil, reducesMotion: true) {
                NavigationStack(path.projectedValue) {
                    TextField("Scan")
                } destination: { _ in
                    Button("Confirm") { actions.wrappedValue += 1 }
                }
            }
            let host = try XCTUnwrap(driver.runtime)
            let editor = try XCTUnwrap(host.views(AndroidTextInputView.self).first)
            let root = host.root.reference
            let focused = Java.method(JavaAPI.view, "isFocused", "()Z")
            let focusable = Java.method(JavaAPI.view, "isFocusable", "()Z")
            let initial = Java.callBool(root, focusable)
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            driver.step()
            path.wrappedValue = [1]
            for _ in 0..<30 {
                driver.step()
                if Java.callBool(root, focused) { break }
            }
            XCTAssertTrue(Java.callBool(root, focused), "input must leave the detached editor: \(TestWindow.focused)")
            TestWindow.press(key: 66) {}
            driver.step()
            XCTAssertEqual(actions.wrappedValue, 0)
            XCTAssertTrue(host.goBack())
            for _ in 0..<30 {
                driver.step()
                if Java.callBool(editor.reference, JavaAPI.isAttachedToWindow) { break }
            }
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.requestFocus))
            driver.step()
            XCTAssertTrue(Java.callBool(editor.reference, TestJava.hasFocus))
            XCTAssertEqual(Java.callBool(root, focusable), initial)
        }
    }

    /// A page stands on an opaque ground - every page of a stack, the one pushed too - so a page sliding over another
    /// hides it: the theme's where the window paints no color.
    func testAPageStandsOnTheThemesGroundWhereTheWindowPaintsNone() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let host = AndroidRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root")
                } destination: { number in
                    TitledPage(title: "Detail \(number)")
                }
            }
            host.layOut()
            path.wrappedValue.append(1)
            host.runtime.pump.turn()

            let pages = try XCTUnwrap(host.runtime.tree.root).pages
            XCTAssertEqual(pages.count, 2)
            for page in pages {
                let ground = try XCTUnwrap(PageGround.color(of: page), "\(page.id) stands on nothing")
                XCTAssertEqual(ground >> 24, 0xFF, "\(page.id) stands on an opaque ground")
            }
        }
    }

    /// A page that paints no background of its own stands on its window's color.
    func testAPageStandsOnItsWindowsColor() throws {
        try onMainActor {
            Renderer.shared.setApplication(OneWindowApplication {
                WindowPainted(color: Color(red: 51, green: 102, blue: 153)) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(title: "Root")
                    } destination: { number in
                        TitledPage(title: "Detail \(number)")
                    }
                }
            })
            let host = AndroidRuntime.start(context: TestContext.window, root: TestJava.root(), density: 2)
            defer {
                Java.callStatic(
                    JavaAPI.environment, JavaAPI.setWindowBackground, .object(TestContext.window.reference), .int(0),
                    .bool(false))
            }
            host.layOut()

            let page = try XCTUnwrap(host.runtime.tree.root?.first(type: .window)?.pages.last)
            XCTAssertEqual(PageGround.color(of: page), 0xFF33_6699)
        }
    }

    /// Tabs pushed onto a stack are its last place and name the bar by their own title - never by what they show:
    /// their pages name their tabs alone.
    func testTabsOnAStackNameTheBarByTheirOwnTitle() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let host = AndroidRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Items and Cards")
                } destination: { _ in
                    TabView([1, 2]) { number in TitledPage(title: "Example \(number)") }.pageTitle("ItemsView")
                }
            }
            host.layOut()
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(navigation.bar.content.title, "Items and Cards")

            path.wrappedValue = [1]
            host.runtime.pump.turn()
            XCTAssertEqual(navigation.bar.content.title, "ItemsView")
        }
    }

    /// Words on a bar the tree paints stand light on a dark bar and dark on a light one, where the tree writes no
    /// color for them (`BandTextColor`).
    func testWordsOnAPaintedBarFollowHowDarkItIs() throws {
        try onMainActor {
            let dark = State(wrappedValue: true)
            let (navy, yellow) = (Color(red: 0, green: 0, blue: 128), Color(red: 255, green: 230, blue: 0))
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in TitledPage(title: "Pushed") }
                    .barBackground(dark.wrappedValue ? navy : yellow)
            }
            host.layOut()
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(navigation.bar.content.foreground, .color(red: 255, green: 255, blue: 255, alpha: 255))

            dark.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertEqual(navigation.bar.content.foreground, .color(red: 0, green: 0, blue: 0, alpha: 255))
        }
    }

    /// The status bar's words over the window's painted bar follow it as the bar's own do: light over a dark bar,
    /// dark over a light one, the theme's where the tree paints none.
    func testTheStatusBarsWordsFollowThePaintedBarUnderThem() throws {
        onMainActor {
            let navy = State(wrappedValue: true)
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in TitledPage(title: "Pushed") }
                    .barBackground(navy.wrappedValue ? Color(red: 0, green: 0, blue: 128) : Color(red: 255, green: 230, blue: 0))
            }
            host.layOut()
            XCTAssertEqual(host.statusWords, .light, "over a dark bar")

            navy.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertEqual(host.statusWords, .dark, "over a light one")

            let plain = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in TitledPage(title: "Pushed") }
            }
            plain.layOut()
            XCTAssertEqual(plain.statusWords, .platform, "the theme's over a bar the tree paints none of")
        }
    }

    /// A bar's color the tree changes travels on the display's frames, where nothing arranges the stack: the bar
    /// shows a color on the way, then lands on the new one.
    func testABarsColorTravelsOnTheDisplaysFrames() throws {
        try onMainActor {
            let first = State(wrappedValue: true)
            let clock = DriverClock()
            let host = AndroidRuntime.running(clock: clock) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in TitledPage(title: "Pushed") }
                    .barBackground(first.wrappedValue ? Color(red: 200, green: 0, blue: 0) : Color(red: 0, green: 0, blue: 200))
            }
            host.layOut()
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let (start, end) = (
                MemberValue.color(red: 200, green: 0, blue: 0, alpha: 255), MemberValue.color(red: 0, green: 0, blue: 200, alpha: 255))
            XCTAssertEqual(navigation.bar.content.background, start)

            first.wrappedValue = false
            host.runtime.pump.turn()
            clock.now = 100
            host.frame()
            let midway = navigation.bar.content.background
            XCTAssertNotEqual(midway, start, "the bar moved on a frame")
            XCTAssertNotEqual(midway, end, "the bar is on its way")

            clock.now = 10_000
            host.frame()
            XCTAssertEqual(navigation.bar.content.background, end)
        }
    }

    /// A push: the root navigates from and disappears, then the pushed page appears and is navigated to; a pop the
    /// other way - every phase rendered before the next is heard.
    func testAPushAndAPopAreHeardByThePagesInOrder() {
        onMainActor {
            let path = State(wrappedValue: [Int]())
            let log = Received<String>()
            let host = AndroidRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root", log: log)
                } destination: { number in
                    TitledPage(title: "Pushed", log: log)
                }
            }
            XCTAssertEqual(log.values, ["Root appearing", "Root navigatedTo"])

            log.values = []
            path.wrappedValue.append(1)
            host.runtime.pump.turn()
            XCTAssertEqual(log.values, [
                "Root disappearing", "Root navigatedFrom",
                "Pushed appearing", "Pushed navigatedTo",
            ])

            // The popped page hears it disappears as it leaves the tree, then the page beneath comes back.
            log.values = []
            XCTAssertTrue(host.goBack())
            XCTAssertEqual(log.values, ["Pushed disappearing", "Root appearing", "Root navigatedTo"])
        }
    }

    /// A sidebar in a language written right to left is a drawer at the right edge, the edge that language starts
    /// A bar's action showing its words alone stands with no picture beside them: read from the bar as it is laid out
    /// - its words shown, none of its picture's pixels - as the driver reads it.
    func testABarsActionShowingItsWordsAloneStandsWithoutItsPicture() throws {
        try onMainActor {
            let driver = AndroidDriver()
            let tree = driver.start(clock: nil, reducesMotion: false) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Page").pageTitle("Page").toolbar {
                        Button {} label: { Label("Save", icon: "test_dot.png") }.shows(.textOnly).id("save")
                    }
                } destination: { _ in Text("Pushed") }
            }
            defer { driver.close() }
            for _ in 0..<5 { driver.step() }
            let save = try XCTUnwrap(tree.root?.first(id: .named("save")))

            XCTAssertEqual(try driver.held(TextAndIconElementContract.shows.token, on: save),
                           TextAndIconShown.textOnly.memberValue)
        }
    }

    /// from.
    func testADrawerStandsAtTheEdgeTheLanguageStartsFrom() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TitledPage(title: "Home")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let hebrew = try XCTUnwrap(HostUserLocale(words: ["he-IL", "Asia/Jerusalem", "1", "0", "1", "1"]))
            let english = try XCTUnwrap(HostUserLocale(words: ["en-GB", "Europe/London", "1", "1", "1", "0"]))
            defer { host.runtime.environmentChanged { host.runtime.core.setUserLocale(english) } }
            host.runtime.environmentChanged { host.runtime.core.setUserLocale(hebrew) }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            XCTAssertTrue(split.overlays, "a narrow window's sidebar is a drawer")
            XCTAssertEqual(
                split.drawer.frame.x + split.drawer.frame.width, split.frame.width, "the drawer stands at the right edge")
        }
    }

    /// A detail of tabs keeps its bar and the sidebar's toggle on it as the last tab goes: it is the way back to the list.
    func testADetailWhoseLastTabWentKeepsTheSidebarsToggle() throws {
        try onMainActor {
            let (open, documents) = (State(wrappedValue: false), State(wrappedValue: [1]))
            let host = AndroidRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu", icon: "test_dot.png")
                } detail: {
                    TabView(documents.wrappedValue) { TitledPage(title: "Document \($0)") }
                }
                .showsSidebar(open.projectedValue)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            XCTAssertTrue(split.detailColumn.showsBar)
            XCTAssertEqual(split.detailColumn.bar.content.navigation, .sidebar)

            documents.wrappedValue = []
            host.runtime.pump.turn()
            XCTAssertTrue(split.detailColumn.showsBar, "the last document took the bar with it")
            XCTAssertEqual(split.detailColumn.bar.content.navigation, .sidebar)
            XCTAssertEqual(split.detailColumn.bar.content.title, "", "nothing is shown to name")

            split.detailColumn.bar.clicked()
            XCTAssertTrue(open.wrappedValue)
            XCTAssertTrue(split.isPresented)
        }
    }

    /// On a phone the sidebar slides over the detail: the detail's bar shows the sidebar's picture, pressing it
    /// opens the sidebar and says so, and back closes it.
    func testTheBarOpensTheSidebarAndBackClosesIt() throws {
        try onMainActor {
            let open = State(wrappedValue: false)
            let host = AndroidRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu", icon: "test_dot.png")
                } detail: {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(title: "Home")
                    } destination: { _ in
                        TitledPage(title: "Deeper")
                    }
                }
                .showsSidebar(open.projectedValue)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertTrue(split.overlays)
            XCTAssertEqual(navigation.bar.content.navigation, .sidebar)

            navigation.bar.clicked()
            XCTAssertTrue(open.wrappedValue)
            XCTAssertTrue(split.isPresented)

            XCTAssertTrue(host.goBack())
            XCTAssertFalse(open.wrappedValue)
            XCTAssertFalse(split.isPresented)
        }
    }

    /// On a tablet the sidebar stands beside the detail under a bar of its own - its page's title and picture as the
    /// application's mark, and at its end the toggle hiding the sidebar in Android's own glyph; hidden, the detail's
    /// bar shows the toggle, which shows it again.
    func testTheSidebarsOwnBarHidesItAndTheDetailsShowsIt() throws {
        try onMainActor {
            let open = State(wrappedValue: true)
            let host = AndroidRuntime.running {
                SidebarView {
                    TitledPage(title: "Notes", icon: "test_wide.png")
                } detail: {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(title: "Home")
                    } destination: { _ in
                        TitledPage(title: "Deeper")
                    }
                }
                .showsSidebar(open.projectedValue)
            }
            host.layOut(width: 2000, height: 1600)
            host.runtime.pump.turn()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let sidebar = split.drawer.bar
            XCTAssertFalse(split.overlays, "beside the detail")
            XCTAssertEqual(sidebar.content.title, "Notes")
            XCTAssertEqual(sidebar.content.mark, .file("test_wide.png"))
            XCTAssertEqual(sidebar.content.endButton, .sidebar)
            XCTAssertEqual(navigation.bar.content.navigation, .none, "the toggle on the sidebar's own bar")

            sidebar.chose(Int(AndroidBarButtonPlace.atEnd.rawValue))
            XCTAssertFalse(open.wrappedValue)
            XCTAssertFalse(split.isPresented)
            XCTAssertEqual(navigation.bar.content.navigation, .sidebar, "now on the detail's")

            navigation.bar.clicked()
            XCTAssertTrue(open.wrappedValue)
            XCTAssertTrue(split.isPresented)
            XCTAssertEqual(navigation.bar.content.navigation, .none)
        }
    }

    /// A page pushed in the detail keeps the sidebar's toggle while the sidebar does not show - over the detail on a
    /// phone, hidden beside it on a tablet: the toggle first, then the way back; each does its own.
    func testAPushedPageKeepsTheSidebarsToggleBeforeTheWayBack() throws {
        try onMainActor {
            for (width, height) in [(Int32(1080), Int32(1920)), (2000, 1600)] {
                let open = State(wrappedValue: false)
                let path = State(wrappedValue: [1])
                let host = AndroidRuntime.running {
                    SidebarView {
                        TitledPage(title: "Menu", icon: "test_dot.png")
                    } detail: {
                        NavigationStack(path.projectedValue) {
                            TitledPage(title: "Home")
                        } destination: { _ in
                            TitledPage(title: "Deeper")
                        }
                    }
                    .showsSidebar(open.projectedValue)
                }
                host.layOut(width: width, height: height)
                host.runtime.pump.turn()
                // A first room wide enough shows the sidebar; the program hides it.
                open.wrappedValue = false
                host.runtime.pump.turn()
                host.layOut(width: width, height: height)
                let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
                let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
                XCTAssertFalse(split.isPresented, "\(width)")
                XCTAssertEqual(navigation.bar.content.navigation, .sidebar, "\(width)")
                XCTAssertEqual(navigation.bar.content.afterNavigation, .back, "\(width)")

                navigation.bar.chose(Int(AndroidBarButtonPlace.afterNavigation.rawValue))
                host.runtime.pump.turn()
                XCTAssertEqual(path.wrappedValue, [], "back pops the page, \(width)")
                XCTAssertEqual(navigation.bar.content.afterNavigation, .none, "\(width)")

                navigation.bar.clicked()
                XCTAssertTrue(open.wrappedValue, "the toggle shows the sidebar, \(width)")
            }
        }
    }

    /// A sidebar view offering its toggle at the detail's root alone - a value from the path - leaves a pushed page
    /// the way back first, and the root the toggle; the sidebar's own bar shows it as the sidebar view says.
    func testAPushedPageShowsOnlyTheWayBackWhereTheSidebarViewOffersNoToggle() throws {
        try onMainActor {
            let path = State(wrappedValue: [1])
            let host = AndroidRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    NavigationStack(path.projectedValue) {
                        TitledPage(title: "Home")
                    } destination: { _ in
                        TitledPage(title: "Deeper")
                    }
                }
                .showsSidebar(State(wrappedValue: false).projectedValue)
                .showsSidebarToggle(path.wrappedValue.isEmpty)
            }
            host.layOut(width: 1080, height: 1920)
            host.runtime.pump.turn()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(navigation.bar.content.navigation, .back, "the way back alone")
            XCTAssertEqual(navigation.bar.content.afterNavigation, .none)
            XCTAssertEqual(split.drawer.bar.content.endButton, .none, "no toggle on the sidebar's own bar")

            navigation.bar.clicked()
            host.runtime.pump.turn()
            XCTAssertEqual(path.wrappedValue, [], "back pops the page")
            XCTAssertEqual(navigation.bar.content.navigation, .sidebar, "the root offers the toggle")
            XCTAssertEqual(split.drawer.bar.content.endButton, .sidebar)
        }
    }

    /// The sidebar's bar and the detail's stand as one: at one height, their words on one line.
    func testTheSidebarsBarStandsAsHighAsTheDetails() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                SidebarView {
                    TitledPage(title: "Notes", icon: "test_wide.png")
                } detail: {
                    NavigationStack(State(wrappedValue: [1]).projectedValue) {
                        TitledPage(title: "Home")
                    } destination: { _ in
                        TitledPage(title: "Deeper", actions: [ToolbarButton("Save").icon("test_wide.png")])
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            // Laid out until the bars hold what the first room said of the sidebar, as a window's passes do.
            for _ in 0..<3 {
                host.layOut(width: 2000, height: 1600)
                host.runtime.pump.turn()
            }
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertFalse(split.overlays)
            XCTAssertEqual(split.drawer.bar.frame.height, navigation.bar.frame.height, "one height")
            let beside = BarLines.middles(navigation.bar)
            XCTAssertEqual(beside.count, 3, "the way back, the title, the action: \(beside)")
            XCTAssertEqual(beside.max() ?? 0, beside.min() ?? 0, accuracy: 2, "on one line")
            XCTAssertEqual(BarLines.middles(split.drawer.bar).first ?? 0, beside.first ?? 0, accuracy: 2, "both bars")

            split.drawer.bar.chose(Int(AndroidBarButtonPlace.atEnd.rawValue))
            for _ in 0..<3 {
                host.runtime.pump.turn()
                host.layOut(width: 2000, height: 1600)
            }
            let hidden = BarLines.middles(navigation.bar)
            XCTAssertEqual(hidden.count, 4, "the toggle, the way back, the title, the action: \(hidden)")
            XCTAssertEqual(hidden.max() ?? 0, hidden.min() ?? 0, accuracy: 2, "on one line")
        }
    }

    /// Beside the detail the sidebar stands apart from it by the theme's line down its edge toward the detail; as a
    /// drawer over the detail it stands on its own edge, with no line.
    func testTheSidebarBesideTheDetailStandsApartByALine() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                SidebarView { TitledPage(title: "Menu") } detail: { ZStack {} }.showsSidebar(State(wrappedValue: true).projectedValue)
            }
            for _ in 0..<2 {
                host.layOut(width: 2000, height: 1600)
                host.runtime.pump.turn()
            }
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let column = split.drawer
            XCTAssertTrue(column.heldViews().contains { $0 === column.edge }, "beside the detail")
            let line = column.edge.frame
            XCTAssertGreaterThan(line.width, 0)
            XCTAssertEqual(line.x + line.width, column.frame.width, "at the edge toward the detail")
            XCTAssertEqual(line.height, column.frame.height, "down the whole edge")

            host.layOut(width: 1080, height: 1920)
            XCTAssertFalse(column.heldViews().contains { $0 === column.edge }, "a drawer over the detail")
        }
    }

    /// Beside the detail the sidebar slides on the runtime's frames and the detail follows it live: hiding, the drawer
    /// slides out by its own width as the detail widens, and showing, in by it as the detail narrows; the detail's bar
    /// changes in place, nothing on it sliding.
    func testTheSidebarBesideTheDetailMovesWithIt() throws {
        try onMainActor {
            let clock = DriverClock()
            let open = State(wrappedValue: true)
            let host = AndroidRuntime.running(clock: clock) {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    NavigationStack(State(wrappedValue: [1]).projectedValue) {
                        TitledPage(title: "Home")
                    } destination: { _ in
                        TitledPage(title: "Deeper")
                    }
                    .id("detail")
                }
                .showsSidebar(open.projectedValue)
            }
            defer { host.finish() }
            for _ in 0..<2 {
                host.layOut(width: 2000, height: 1600)
                host.runtime.pump.turn()
            }
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let detail = try XCTUnwrap(host.view(id: .named("detail")) as? AndroidNavigationStackView)
            let (width, beside, column) = (split.frame.width, detail.frame.width, Float(split.drawer.frame.width))
            XCTAssertLessThan(beside, width, "the detail beside the sidebar")

            for (shows, from, to) in [(false, beside, width), (true, width, beside)] {
                open.wrappedValue = shows
                host.runtime.pump.turn()
                for _ in 0..<6 { Self.frame(host, clock) }
                let moving = detail.frame.width
                let across = Java.callFloat(split.drawer.outermost, TestJava.getTranslationX)
                let shifted = BarLines.shifted(detail.bar)
                Self.slideToRest(split, host, clock)

                XCTAssertTrue((min(from, to) + 1..<max(from, to)).contains(moving), "the detail on its way: \(moving)")
                XCTAssertTrue((-column + 1..<0).contains(across), "the sidebar moving by its own width: \(across)")
                XCTAssertEqual(shifted, 0, "nothing on the detail's bar slides")
                XCTAssertEqual(detail.frame.width, to, "where the move ends")
            }
        }
    }

    /// Beside a sliding sidebar the detail's words stand laid out as they will once the slide rests, from its start,
    /// while their box follows the slide - every box's width travels, only the words stand where they are going - and
    /// stand by themselves once it rests.
    func testTheDetailsWordsStandWhereTheSidebarRests() throws {
        try onMainActor {
            let clock = DriverClock()
            let open = State(wrappedValue: true)
            let host = AndroidRuntime.running(clock: clock) {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)).id("notes") }
                }
                .showsSidebar(open.projectedValue)
            }
            defer { host.finish() }
            for _ in 0..<2 {
                host.layOut(width: 2000, height: 1600)
                host.runtime.pump.turn()
            }
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let text = try XCTUnwrap(host.view(id: .named("notes")))
            var stood = (width: Double(text.frame.width), height: Double(text.frame.height))

            for (shows, name) in [(false, "out"), (true, "in")] {
                open.wrappedValue = shows
                host.runtime.pump.turn()
                for _ in 0..<6 { Self.frame(host, clock) }
                let box = (width: Double(text.frame.width), height: Double(text.frame.height))
                let words = text.wordsFrame.map { $0.width * text.density }
                Self.slideToRest(split, host, clock)
                let rest = (width: Double(text.frame.width), height: Double(text.frame.height))
                let (rests, along) = (rest.width, (box.width - stood.width) / (rest.width - stood.width))

                XCTAssertGreaterThan(abs(rests - stood.width), 100, "sliding \(name), the sidebar changed the detail's room")
                XCTAssertTrue(box.width > min(stood.width, rests) + 1 && box.width < max(stood.width, rests) - 1, "sliding \(name), its box on the way: \(box)")
                XCTAssertEqual(
                    box.height, stood.height + (rest.height - stood.height) * along, accuracy: 2,
                    "sliding \(name), its box grows straight from the one it stood in to the one it rests in")
                XCTAssertEqual(words ?? -1, rests, accuracy: 1, "sliding \(name), its words laid out in the box it rests in")
                XCTAssertNil(text.wordsFrame, "rested \(name), the words stand by themselves")
                stood = rest
            }
        }
    }

    /// With motion reduced, the sidebar beside the detail hidden and shown again: the detail's text rests as tall as
    /// its words in the room it rests in, framed nowhere.
    func testWithMotionReducedTheDetailsWordsRestAsTallAsTheyAre() throws {
        try onMainActor {
            let open = State(wrappedValue: true)
            let host = AndroidRuntime.running(reducesMotion: true) {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)).id("notes") }
                }
                .showsSidebar(open.projectedValue)
            }
            defer { host.finish() }
            for _ in 0..<2 {
                host.layOut(width: 2000, height: 1600)
                host.runtime.pump.turn()
            }
            let text = try XCTUnwrap(host.view(id: .named("notes")))

            for (shows, name) in [(false, "hidden"), (true, "shown"), (false, "hidden again")] {
                open.wrappedValue = shows
                host.runtime.pump.turn()
                host.layOut(width: 2000, height: 1600)
                let (width, height) = (text.frame.width, Double(text.frame.height))
                let needs = Double(text.measure(width: width | (1 << 30), height: 0).height)

                XCTAssertNil(text.wordsFrame, "\(name), its words stand by themselves")
                XCTAssertEqual(height, needs, accuracy: 2, "\(name), as tall as its words, \(width) wide")
            }
        }
    }

    /// On a page shaped as the Gallery's - a grid holding a scroller of stacks, a row a button holding content - every
    /// box beside a sliding sidebar follows the slide live, a text's growing between the box it stood in and the one
    /// it rests in, and only the words stand laid out as they will once it rests.
    func testEveryBoxOfAScrolledPageFollowsTheSlide() throws {
        try onMainActor {
            let clock = DriverClock()
            let open = State(wrappedValue: true)
            let host = AndroidRuntime.running(clock: clock) {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    Grid {
                        ScrollView {
                            VStack {
                                Text(String(repeating: "Words that wrap across the detail. ", count: 12)).id("summary")
                                VStack {
                                    Button("A row", action: {}) {
                                        HStack { Text(String(repeating: "A row's words. ", count: 16)).id("rowWords") }
                                    }
                                    .id("row")
                                }
                            }
                        }
                    }
                }
                .showsSidebar(open.projectedValue)
            }
            defer { host.finish() }
            for _ in 0..<2 {
                host.layOut(width: 2000, height: 1600)
                host.runtime.pump.turn()
            }
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let row = try XCTUnwrap(host.view(id: .named("row")))
            let summary = try XCTUnwrap(host.view(id: .named("summary")))
            let rowWords = try XCTUnwrap(host.view(id: .named("rowWords")))
            let widths = { (row: Double(row.frame.width), summary: Double(summary.frame.width), rowWords: Double(rowWords.frame.width)) }
            var stood = widths()

            for (shows, name) in [(false, "out"), (true, "in")] {
                open.wrappedValue = shows
                host.runtime.pump.turn()
                for _ in 0..<6 { Self.frame(host, clock) }
                let midway = widths()
                let words = summary.wordsFrame.map { $0.width * summary.density }
                Self.slideToRest(split, host, clock)
                let rests = widths()

                XCTAssertGreaterThan(abs(rests.row - stood.row), 100, "sliding \(name), the detail's room changed")
                for (part, was, now, end) in [
                    ("row", stood.row, midway.row, rests.row), ("text", stood.summary, midway.summary, rests.summary),
                    ("row's words", stood.rowWords, midway.rowWords, rests.rowWords),
                ] {
                    XCTAssertTrue(
                        now > min(was, end) + 1 && now < max(was, end) - 1,
                        "sliding \(name), the \(part)'s box on the way: \(now) from \(was) to \(end)")
                }
                XCTAssertEqual(words ?? -1, rests.summary, accuracy: 1, "sliding \(name), its words where it rests")
                stood = rests
            }
        }
    }

    /// One display frame 16 ms after the last, the window laid out after it.
    @MainActor
    private static func frame(_ host: AndroidRuntime, _ clock: DriverClock) {
        clock.now += 16
        host.frame()
        host.layOut(width: 2000, height: 1600)
    }

    /// Frames until the sidebar's slide rests - a slide moves at most one longest frame's way a frame.
    @MainActor
    private static func slideToRest(_ split: AndroidSidebarView, _ host: AndroidRuntime, _ clock: DriverClock) {
        for _ in 0..<200 {
            guard split.slide?.target != nil else { break }
            frame(host, clock)
        }
    }

    /// The drawer slides open: a layout while it slides - opening it changes the bar, which lays the page out
    /// again - leaves it sliding rather than putting it where it ends. The test's frames never come, so a
    /// drawer still sliding stands where it started, off the leading edge.
    func testALayoutWhileTheDrawerSlidesLeavesItSliding() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu", icon: "test_dot.png")
                } detail: {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(title: "Home")
                    } destination: { _ in
                        TitledPage(title: "Deeper")
                    }
                }
                .showsSidebar(State(wrappedValue: false).projectedValue)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let drawer = try XCTUnwrap(split.heldViews().last)
            let closed = Java.callFloat(drawer.reference, TestJava.getTranslationX)
            XCTAssertLessThan(closed, 0, "a closed drawer stands off the leading edge")

            try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar.clicked()
            host.runtime.pump.turn()
            Java.call(split.reference, JavaAPI.requestLayout)
            host.layOut()

            XCTAssertTrue(split.isPresented)
            XCTAssertEqual(Java.callFloat(drawer.reference, TestJava.getTranslationX), closed)
        }
    }

    /// A sidebar page with no picture still gives the detail's bar its button: Android's menu glyph.
    func testASidebarWithNoPictureOpensFromTheMenuGlyph() throws {
        try onMainActor {
            let host = AndroidRuntime.running { drawerOverStack(sidebar: TitledPage(title: "Menu")) }
            host.layOut()
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)

            XCTAssertEqual(navigation.bar.content.navigation, .sidebar)
            let glyph = Java.frame { Java.callObject(navigation.bar.reference, TestJava.getNavigationIcon) != nil }
            XCTAssertTrue(glyph, "the bar shows a button to open the sidebar")
        }
    }

    /// A drawer over the detail stands on a surface of its own - the theme's floating one - never on the window's: a
    /// window painted clear leaves the drawer opaque, the detail hidden behind a sidebar page that paints nothing.
    func testADrawerUnderAClearWindowStandsOnASurfaceOfItsOwn() throws {
        try onMainActor {
            Renderer.shared.setApplication(OneWindowApplication {
                WindowPainted(color: .transparent) {
                    drawerOverStack(sidebar: TitledPage(title: "Menu", icon: "test_dot.png"))
                }
            })
            // In the activity's window, which the window's color paints; its theme's back comes back after.
            let host = AndroidRuntime.start(context: TestContext.window, root: TestJava.root(), density: 2)
            defer {
                Java.callStatic(
                    JavaAPI.environment, JavaAPI.setWindowBackground, .object(TestContext.window.reference), .int(0),
                    .bool(false))
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let drawer = try XCTUnwrap(split.heldViews().last)
            try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar.clicked()

            let color = Java.callStaticLong(JavaAPI.views, AndroidDriver.sidebarColor, .object(drawer.reference))
            XCTAssertNotEqual(color, Int64.min, "the drawer stands on a surface")
            XCTAssertEqual(UInt32(truncatingIfNeeded: color) >> 24, 0xFF, "an opaque one, whatever the window is")
        }
    }

    /// A closed drawer holds nothing the keyboard or assistive technology reaches: it stands invisible, shows as it
    /// slides open, and stands invisible again once it has slid away.
    func testAClosedDrawerStandsInvisible() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                drawerOverStack(sidebar: TitledPage(title: "Menu", icon: "test_dot.png"))
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            let drawer = try XCTUnwrap(split.heldViews().last)
            let visibility = { Java.callInt(drawer.reference, TestJava.getVisibility) }
            XCTAssertEqual(visibility(), AndroidViewConstants.invisible)

            try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar.clicked()
            XCTAssertEqual(visibility(), AndroidViewConstants.visible, "shown as it slides open")

            XCTAssertTrue(host.goBack())
            XCTAssertEqual(visibility(), AndroidViewConstants.visible, "shown while it slides away")
            TestWindow.run(for: AndroidSidebarView.slide + 250)
            XCTAssertEqual(visibility(), AndroidViewConstants.invisible)
        }
    }

    /// The tabs' titles along the bottom; a tab the user selects shows its page and lands on the selection.
    func testATabSelectedShowsItsPageAndSaysSo() throws {
        try onMainActor {
            let tab = State(wrappedValue: 0)
            let host = AndroidRuntime.running {
                TabView([0, 1]) { number in
                    TitledPage(title: "Tab \(number)")
                }
                .selection(tab.projectedValue)
            }
            host.layOut()
            let tabs = try XCTUnwrap(host.views(AndroidTabView.self).first)
            let pages = host.views(AndroidSingleChildView.self)
            XCTAssertTrue(tabs.heldViews().first === pages[0])

            tabs.selectByUser(1)
            XCTAssertEqual(tab.wrappedValue, 1)
            XCTAssertTrue(tabs.heldViews().first === pages[1])
        }
    }

    /// A tab asked for past the last shows the last there is, and the row marks that one - no selection of the user's.
    func testTheRowMarksTheTabShown() throws {
        try onMainActor {
            let tab = State(wrappedValue: 0)
            let host = AndroidRuntime.running {
                TabView([0, 1, 2]) { number in TitledPage(title: "Tab \(number)") }.selection(tab.projectedValue)
            }
            host.layOut()
            let tabs = try XCTUnwrap(host.views(AndroidTabView.self).first)
            let pages = host.views(AndroidSingleChildView.self)
            var row = AndroidTabView.Row()
            row.tabs = (0..<3).map { ShownChoice("Tab \($0)", picture: nil) }
            let tabbed = try XCTUnwrap(host.runtime.tree.root?.first(type: .tabView))

            tabs.show(row, requested: 5, among: tabbed.arrangedChildren.map(\.id))
            host.layOut()
            XCTAssertEqual(tabs.markedTab, 2, "the row marks the tab shown")
            XCTAssertTrue(tabs.heldViews().first === pages.last, "the last there is")
            XCTAssertEqual(tab.wrappedValue, 0, "and no selection of the user's heard")
        }
    }

    /// What a page puts on the bar: its actions in their order, each standing alone a group of its own and the
    /// overflow's last, each with its picture and whether it can be chosen - the picture of one that cannot be
    /// dimmed - a destructive one in the theme's error color; choosing one runs its handler, and one that cannot be
    /// chosen runs nothing.
    func testAPagesToolbarItemsAreTheBarsActions() throws {
        try onMainActor {
            let heard = Received<String>()
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [
                        ToolbarButton("Delete").placement(at: .overflow).role(.destructive)
                            .onClicked { heard.values.append("delete") },
                        ToolbarButton("Add").icon("test_wide.png").isEnabled(false)
                            .onClicked { heard.values.append("add") },
                        ToolbarButton("Save").icon("test_wide.png").onClicked { heard.values.append("save") },
                    ])
                } destination: { _ in
                    TitledPage(title: "Note")
                }
            }
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(navigation.bar.content.actions.map(\.onBar), [true, true, false])

            let menu = JavaObject(try XCTUnwrap(Java.callObject(navigation.bar.reference, TestMenus.getMenu)))
            XCTAssertEqual(TestMenus.describe(menu), "Add (off) (dimmed picture) | Save (picture) | Delete (red)")
            for words in ["Add", "Save", "Delete"] { TestMenus.choose(menu, words) }
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["save", "delete"])
        }
    }

    /// The page's search on its bar is the bar's search action, the search field its action view; the page's actions
    /// changing keep the same action holding the same field, so a search the user opened stays open.
    func testThePagesSearchIsTheBarsSearchActionHoldingItsField() throws {
        try onMainActor {
            let sharing = State(wrappedValue: false)
            let query = State(wrappedValue: "")
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar {
                        Button("Add") {}
                        if sharing.wrappedValue { Button("Share") {} }
                        SearchField(query.projectedValue).id("search")
                    }
                } destination: { _ in Text("Note") }
            }
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let menu = try XCTUnwrap(Java.callObject(navigation.bar.reference, TestMenus.getMenu))
            let findItem = Java.method(Java.findClass("android/view/Menu"), "findItem", "(I)Landroid/view/MenuItem;")
            let getActionView = Java.method(
                Java.findClass("android/view/MenuItem"), "getActionView", "()Landroid/view/View;")
            let field = try XCTUnwrap(
                (host.runtime.tree.root?.first(id: .named("search"))?.native as? AndroidElement)?.view)
            let item = try XCTUnwrap(Java.callObject(menu, findItem, .int(Int32.max)), "the bar's search action")
            let held = try XCTUnwrap(Java.callObject(item, getActionView))
            XCTAssertTrue(Java.jni.IsSameObject(Java.env, held, field.reference) != 0, "the field its action view")

            sharing.wrappedValue = true
            host.runtime.pump.turn()
            let kept = try XCTUnwrap(Java.callObject(menu, findItem, .int(Int32.max)), "kept as the actions change")
            XCTAssertTrue(Java.jni.IsSameObject(Java.env, kept, item) != 0, "the same action")
        }
    }

    /// A search at a page's foot is that bar's search action, and one in a toolbar in content the toolbar's: neither
    /// stands on the page's top bar, and each is something its bar shows with no action beside it.
    func testASearchStandsOnTheBarItIsWrittenOn() throws {
        try onMainActor {
            let query = State(wrappedValue: "")
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    VStack {
                        Toolbar { SearchField(query.projectedValue).id("inner") }
                    }
                    .pageTitle("Notes")
                    .toolbar(.bottom) { SearchField(query.projectedValue).collapses(.always).id("foot") }
                } destination: { _ in Text("Note") }
            }
            let view = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? AndroidElement)?.view }
            let bars = host.views(AndroidBarView.self)
            XCTAssertNil(try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar.search, "none on the top bar")
            let foot = try XCTUnwrap(host.views(AndroidPageView.self).first?.toolbar)
            XCTAssertTrue(foot.search === view("foot"))
            XCTAssertTrue(bars.contains { $0 !== foot && $0.search === view("inner") && view("inner") != nil })
        }
    }

    /// Collapsing the bar's search by the bar's own arrow ends the search: its field empties, and so does the state -
    /// no page stays filtered by words nobody sees.
    func testCollapsingTheBarsSearchEmptiesItsState() throws {
        try onMainActor {
            let query = State(wrappedValue: "")
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes \(query.wrappedValue)").pageTitle("Notes").toolbar {
                        SearchField(query.projectedValue).id("search")
                    }
                } destination: { _ in Text("Note") }
            }
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let menu = try XCTUnwrap(Java.callObject(navigation.bar.reference, TestMenus.getMenu))
            let findItem = Java.method(Java.findClass("android/view/Menu"), "findItem", "(I)Landroid/view/MenuItem;")
            let item = try XCTUnwrap(Java.callObject(menu, findItem, .int(Int32.max)))
            let menuItem = Java.findClass("android/view/MenuItem")
            let expand = Java.method(menuItem, "expandActionView", "()Z")
            let collapse = Java.method(menuItem, "collapseActionView", "()Z")
            let setText = Java.method(Java.findClass("android/widget/TextView"), "setText", "(Ljava/lang/CharSequence;)V")
            let field = try XCTUnwrap(
                (host.runtime.tree.root?.first(id: .named("search"))?.native as? AndroidElement)?.view)

            _ = Java.callBool(item, expand)
            Java.frame { Java.call(field.reference, setText, .object(Java.string("Ga"))) }
            host.runtime.pump.turn()
            XCTAssertEqual(query.wrappedValue, "Ga", "typed")

            _ = Java.callBool(item, collapse)
            host.runtime.pump.turn()
            XCTAssertEqual(query.wrappedValue, "", "collapsed, the search ends")
        }
    }

    /// Groups placed behind the bar's overflow are sections of its menu: each a group of Android's menu, a line
    /// between two.
    func testGroupsBehindTheOverflowAreSectionsOfItsMenu() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar {
                        ToolbarGroup {
                            Button("Rename")
                            Button("Move")
                        }
                        .placement(at: .overflow)
                        Button("Delete").placement(at: .overflow)
                    }
                } destination: { _ in Text("Note") }
            }
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)

            let menu = JavaObject(try XCTUnwrap(Java.callObject(navigation.bar.reference, TestMenus.getMenu)))
            XCTAssertEqual(TestMenus.describe(menu), "Rename, Move | Delete")
        }
    }

    /// Past a stack's top inset its bar reaches under the status bar no more: the words there are the theme's, over the
    /// window's own color, and the bar's again as the inset goes.
    func testTheStatusBarsWordsAreTheThemesAboveAStacksTopInset() {
        onMainActor {
            let shows = State(wrappedValue: true)
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in TitledPage(title: "Pushed") }
                    .safeAreaInset(edge: .top) { Rectangle().fill(.red).height(40).isVisible(shows.wrappedValue) }
                    .barBackground(Color(red: 0, green: 0, blue: 128))
            }
            host.layOut()
            XCTAssertEqual(host.statusWords, .platform, "over the window's own color")
            shows.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertEqual(host.statusWords, .light, "over the dark bar again")
        }
    }

    /// A search its page declares no more takes its magnifier with it, off the stack's bar and off the page's foot.
    func testASearchThatGoesTakesItsMagnifierWithIt() throws {
        try onMainActor {
            let findItem = Java.method(Java.findClass("android/view/Menu"), "findItem", "(I)Landroid/view/MenuItem;")
            for edge in [ToolbarEdge.top, .bottom] {
                let (query, searches) = (State(wrappedValue: ""), State(wrappedValue: true))
                let host = AndroidRuntime.running(reducesMotion: true) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Notes").pageTitle("Notes").toolbar(edge) {
                            Button("Add") {}
                            if searches.wrappedValue { SearchField(query.projectedValue).id("search") }
                        }
                    } destination: { _ in Text("Note") }
                }
                let stack = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
                let bar = try edge == .top ? stack.bar : XCTUnwrap(host.views(AndroidPageView.self).first?.toolbar)
                let magnifier = {
                    Java.frame {
                        let menu = Java.callObject(bar.reference, TestMenus.getMenu)
                        return menu.flatMap { Java.callObject($0, findItem, .int(Int32.max)) } != nil
                    }
                }
                XCTAssertTrue(magnifier(), "\(edge): its search")

                searches.wrappedValue = false
                host.runtime.pump.turn()
                XCTAssertFalse(magnifier(), "\(edge): gone with its search")
            }
        }
    }

    func testAProgramTakingASearchOffTheBarKeepsItsWords() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let query = State(wrappedValue: "rain")
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(path.projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar {
                        SearchField(query.projectedValue).id("search")
                    }
                } destination: { _ in Text("Next").pageTitle("Next") }
            }
            defer { host.finish() }
            let bar = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar
            let field = try XCTUnwrap(bar.search as? AndroidTextInputView)
            let menu = try XCTUnwrap(Java.callObject(bar.reference, TestMenus.getMenu))
            let find = Java.method(Java.findClass("android/view/Menu"), "findItem", "(I)Landroid/view/MenuItem;")
            let expanded = Java.method(Java.findClass("android/view/MenuItem"), "isActionViewExpanded", "()Z")
            let visible = {
                Java.frame {
                    Java.callObject(menu, find, .int(Int32.max)).map { Java.callBool($0, expanded) } == true
                }
            }
            XCTAssertEqual(field.text, "rain")
            XCTAssertTrue(visible())
            path.wrappedValue = [1]
            host.runtime.pump.turn()
            XCTAssertNil(bar.search)
            XCTAssertEqual(query.wrappedValue, "rain")
            XCTAssertEqual(field.text, "rain")

            path.wrappedValue = []
            host.runtime.pump.turn()
            XCTAssertTrue(bar.search === field)
            XCTAssertTrue(visible())
            XCTAssertEqual(field.text, query.wrappedValue)
            query.wrappedValue = ""
            host.runtime.pump.turn()
            XCTAssertFalse(visible())
            query.wrappedValue = "snow"
            host.runtime.pump.turn()
            XCTAssertTrue(visible())
            XCTAssertFalse(Java.callBool(field.reference, JavaAPI.hasFocus))
        }
    }

    func testTheSearchActionTakesTheFieldsEnablement() throws {
        try onMainActor {
            let enabled = State(wrappedValue: false)
            let query = State(wrappedValue: "")
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").toolbar {
                        SearchField(query.projectedValue).isEnabled(enabled.wrappedValue)
                    }
                } destination: { _ in Text("Next") }
            }
            defer { host.finish() }
            let bar = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar
            let menu = try XCTUnwrap(Java.callObject(bar.reference, TestMenus.getMenu))
            let find = Java.method(Java.findClass("android/view/Menu"), "findItem",
                                   "(I)Landroid/view/MenuItem;")
            let isEnabled = Java.method(Java.findClass("android/view/MenuItem"), "isEnabled", "()Z")
            for value in [false, true, false] {
                enabled.wrappedValue = value
                host.runtime.pump.turn()
                let item = try XCTUnwrap(Java.callObject(menu, find, .int(Int32.max)))
                XCTAssertEqual(Java.callBool(item, isEnabled), value, "the native search action")
            }
        }
    }

    /// A page whose content is hidden stands its bars still: the bar at its foot along the page's foot, before the
    /// content first shows.
    func testAPageWhoseContentIsHiddenStandsItsBars() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").isVisible(false).pageTitle("Notes")
                } destination: { _ in Text("Note") }
                    .toolbar(.bottom) { Button("Add") {} }
            }
            host.layOut()
            let page = try XCTUnwrap(host.views(AndroidPageView.self).first)
            let foot = try XCTUnwrap(page.toolbar)
            XCTAssertGreaterThan(foot.frame.height, 0, "it stands")
            XCTAssertEqual(foot.frame.y + foot.frame.height, page.frame.height, "along the page's foot")
        }
    }

    /// A SCROLLER KEEPS CLEAR ON EVERY SIDE of what stands over its page, across the way it scrolls too.
    func testAScrollerKeepsClearAcrossItsStationaryAxis() throws {
        try onMainActor {
            for axes in [Orientations.vertical, .horizontal, .all] {
                let host = AndroidRuntime.running(reducesMotion: true) {
                    ScrollView {
                        Rectangle().fill(.red).width(2000).height(2000)
                    }
                    .orientations(axes)
                    .ignoresSafeArea(.all)
                }
                defer { host.finish() }

                host.insetsChanged(
                    left: 48, top: 72, right: 96, bottom: 120, keyboard: 0)
                host.layOut()

                let view = try XCTUnwrap(host.views(AndroidScrollView.self).first)
                let sides = [
                    JavaAPI.getPaddingLeft, JavaAPI.getPaddingTop,
                    JavaAPI.getPaddingRight, JavaAPI.getPaddingBottom,
                ]
                let actual = view.scrollers.map { scroll in
                    sides.map { Java.callInt(scroll.reference, $0) }
                }
                let expected: [[Int32]] = axes == .all
                    ? [[0, 72, 0, 120], [48, 0, 96, 0]]
                    : [[48, 72, 96, 120]]

                XCTAssertEqual(actual, expected,
                               "clear on every side, orientations \(axes.rawValue)")
            }
        }
    }

    /// A BAR AT A PAGE'S FOOT STANDS ITS ACTIONS CLEAR OF THE SYSTEM'S SIDES: a cutout, the navigation buttons of a phone on its side.
    func testAFootBarsActionsStandClearOfTheSystemsSides() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack {}
                    .toolbar(.bottom) { Button("Save") {} }
            }
            host.insetsChanged(
                left: 48, top: 0, right: 96, bottom: 0, keyboard: 0)
            host.layOut(width: 1920, height: 1080)

            let page = try XCTUnwrap(host.views(AndroidPageView.self).first)
            let foot = try XCTUnwrap(page.toolbar)
            let first = foot.frame.x
                + Java.callInt(foot.reference, JavaAPI.getPaddingLeft)
            let last = foot.frame.x + foot.frame.width
                - Java.callInt(foot.reference, JavaAPI.getPaddingRight)

            XCTAssertGreaterThanOrEqual(first, 48, "clear of the cutout")
            XCTAssertLessThanOrEqual(last, 1824, "clear of the navigation buttons")
        }
    }

    /// Tabs in a sidebar view's detail stand under the detail column's bar: the shown tab's title and actions, and the way to
    /// the sidebar.
    func testTabsInTheDetailHaveTheColumnsBar() throws {
        try onMainActor {
            let driver = AndroidDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                SidebarView {
                    Text("Sections")
                } detail: {
                    TabView([0, 1]) { number in
                        Text("Page \(number)")
                            .pageTitle("Tab \(number)")
                            .toolbar { Button("Edit \(number)") {} }
                    }
                }
            }
            defer { driver.close() }
            let tabs = try XCTUnwrap(tree.root?.first(type: .tabView))
            for index in [0, 1, 0] {
                if index != 0 || tabs.selectedTab !== tabs.arrangedChildren[0] {
                    try driver.perform(.choose(index), on: tabs)
                }
                driver.step()
                let page = try XCTUnwrap(tabs.visiblePage)
                let bar = try XCTUnwrap(AndroidDriver.bar(over: page),
                                       "the detail's tab has no top bar")
                XCTAssertEqual(bar.content.actions.map(\.text), ["Edit \(index)"])
                XCTAssertEqual(bar.content.title, "Tab \(index)")
            }
        }
    }

    /// A tab the user selects with no state behind it changes the bar of the stack around the tabs, with no render to do it.
    func testAnUnboundTabChangesTheBarOfTheStackAroundIt() throws {
        try onMainActor {
            let driver = AndroidDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TabView([0, 1]) { number in
                        Text("Page \(number)")
                            .pageTitle("Tab \(number)")
                            .toolbar { Button("Edit \(number)") {} }
                    }
                } destination: { _ in
                    Text("Next")
                }
            }
            defer { driver.close() }
            let tabs = try XCTUnwrap(tree.root?.first(type: .tabView))
            let stack = try XCTUnwrap(
                driver.runtime?.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(stack.bar.content.actions.map(\.text), ["Edit 0"])

            try driver.perform(.choose(1), on: tabs)
            driver.step()
            XCTAssertTrue(tabs.selectedTab === tabs.arrangedChildren[1])
            XCTAssertEqual(stack.bar.content.actions.map(\.text), ["Edit 1"],
                           "the bar still acts on the tab left behind")
        }
    }

    /// The status bar's words follow the bar under them: a tab's own bar where nothing stands above it, on a frame too.
    func testTheStatusBarFollowsOnlyTheTabBarUnderIt() throws {
        try onMainActor {
            let inset = State(wrappedValue: true)
            let color = State(wrappedValue: Color(red: 0, green: 0, blue: 128))
            let driver = AndroidDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                TabView([0]) { _ in
                    Text("Notes").toolbar { Button("Add") {} }
                }
                .barBackground(color.projectedValue)
                .safeAreaInset(edge: .top) {
                    Rectangle().fill(.white).height(40).isVisible(inset.wrappedValue)
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            driver.standUnderSystemBars(top: 24, bottom: 0)
            driver.step()
            XCTAssertEqual(host.statusWords, .platform,
                           "the tab's bar stands below the inset")

            inset.wrappedValue = false
            driver.turn()
            driver.step()
            XCTAssertEqual(host.statusWords, .light)

            color.wrappedValue = Color(red: 255, green: 230, blue: 0)
            for _ in 0..<5 { driver.step() }
            XCTAssertEqual(host.statusWords, .dark,
                           "the status words kept the old bar's color")
        }
    }

    /// The driver presses the action it reads on the bar of a page in no stack.
    func testTheDriverCanPressTheActionItReadsOnALoneTab() throws {
        try onMainActor {
            let heard = Received<Int>()
            let driver = AndroidDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                TabView([0]) { _ in
                    Text("Draft").toolbar {
                        Button("Save") { heard.values.append(1) }.id("save")
                    }
                }
            }
            defer { driver.close() }
            driver.step()
            let page = try XCTUnwrap(tree.root?.first(type: .tabView)?.visiblePage)
            XCTAssertTrue(try driver.bar(of: page, at: .top).contains("save"))
            let save = try XCTUnwrap(tree.root?.first(id: .named("save")))
            try driver.perform(.activate, on: save)
            driver.turn()
            XCTAssertEqual(heard.values, [1])
        }
    }

    /// The system's Back takes a sheet's page hiding its bar before it takes the sheet.
    func testSystemBackPopsAHiddenBarPageBeforeItsSheet() throws {
        onMainActor {
            let open = State(wrappedValue: true)
            let path = State(wrappedValue: [1])
            let host = AndroidRuntime.running(reducesMotion: true) {
                Text("Under").sheet(isPresented: open.projectedValue) {
                    NavigationStack(path.projectedValue) {
                        Text("Draft")
                    } destination: { _ in
                        Text("Preview").showsNavigationBar(false)
                    }
                }
            }
            defer { host.finish() }
            host.layOut()

            XCTAssertTrue(host.goBack())
            XCTAssertTrue(open.wrappedValue, "Back discarded the draft sheet")
            XCTAssertEqual(path.wrappedValue, [], "the preview should go first")
            XCTAssertTrue(host.goBack())
            XCTAssertFalse(open.wrappedValue)
        }
    }

    /// A sheet filling the window has its own bar under the status bar, whose words it says; gone, the page's again.
    func testAFullScreenSheetsBarDeterminesTheStatusWords() throws {
        onMainActor {
            let showing = State(wrappedValue: false)
            let host = AndroidRuntime.running(reducesMotion: true) {
                Text("Under").sheet(isPresented: showing.projectedValue) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        Text("Draft").pageTitle("Draft")
                    } destination: { _ in Text("Next") }
                    .barBackground(Color(red: 0, green: 0, blue: 128))
                }
            }
            defer { host.finish() }
            let width = Java.callStaticInt(
                JavaAPI.views, JavaAPI.windowDp,
                .object(AndroidRuntime.context), .bool(true))
            showing.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()

            XCTAssertEqual(host.statusWords, width < 600 ? .light : .platform,
                           "the status bar read the page behind the sheet")
            showing.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertEqual(host.statusWords, .platform)
        }
    }

    /// A sidebar of tabs keeps nothing of its last one as it goes: no title, no action, its toggle alone.
    func testEmptySidebarTabsLeaveNoOldActions() throws {
        try onMainActor {
            let documents = State(wrappedValue: [1])
            let host = AndroidRuntime.running {
                SidebarView {
                    TabView(documents.wrappedValue) { _ in
                        Text("Folders")
                            .pageTitle("Mail")
                            .toolbar { Button("Archive") {} }
                    }
                } detail: {
                    Text("Draft")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            host.layOut(width: 2000, height: 1600)
            host.runtime.pump.turn()
            let split = try XCTUnwrap(host.views(AndroidSidebarView.self).first)
            XCTAssertEqual(split.drawer.bar.content.title, "Mail")
            XCTAssertFalse(split.drawer.bar.items.isEmpty)

            documents.wrappedValue = []
            host.runtime.pump.turn()
            XCTAssertNotEqual(split.drawer.bar.content.title, "Mail")
            XCTAssertTrue(split.drawer.bar.items.isEmpty,
                          "the sidebar kept the departed tab's actions")
            XCTAssertTrue(split.drawer.bar.content.actions.isEmpty)
            XCTAssertEqual(split.drawer.bar.content.endButton, .sidebar)
        }
    }
}

extension AndroidPagesTests {
    /// A bar with no leading edge beside its navigation button: a leading group stands first among the actions, the
    /// trailing ones after it.
    func testALeadingGroupStandsFirstAmongTheActions() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [ToolbarButton("Save"), ToolbarButton("Filter").placement(at: .start)])
                } destination: { _ in
                    TitledPage(title: "Note")
                }
            }
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(navigation.bar.content.actions.map(\.text), ["Filter", "Save"])
        }
    }

    /// The actions standing on a painted bar take their words from the bar's theme - light on a dark bar, dark on a
    /// light one - as Android's own bars do; their pictures take the bar's words' color itself. A bar painted
    /// again in the other shade is made again in its theme.
    func testTheBarsActionsStandInItsWordsColor() throws {
        try onMainActor {
            let dark = State(wrappedValue: true)
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [
                        ToolbarButton("Scan"),
                        ToolbarButton("Save").icon("test_wide.png"),
                    ])
                } destination: { _ in
                    TitledPage(title: "Note")
                }
                .barBackground(dark.wrappedValue ? .purple : .yellow)
                .barForegroundColor(dark.wrappedValue ? .white : .navy)
            }
            host.layOut()
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let onDark = TestMenus.onBar(navigation.bar)

            dark.wrappedValue = false
            host.runtime.pump.turn()
            host.layOut()

            XCTAssertEqual(onDark, "Scan light, picture #ffffffff")
            XCTAssertEqual(TestMenus.onBar(navigation.bar), "Scan dark, picture #ff000080")
        }
    }

    /// A bar's title and its overflow's picture stand in the color it is given, and in the theme's again once it is
    /// given none: Android otherwise keeps the color it was last given.
    func testABarGivenNoForegroundStandsInTheThemesAgain() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [ToolbarButton("Scan")])
                } destination: { _ in
                    TitledPage(title: "Note")
                }
            }
            host.layOut()
            let bar = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar
            let theme = TestMenus.foreground(of: bar)
            var red = bar.content
            red.foreground = .color(red: 255, green: 0, blue: 0, alpha: 255)

            bar.show(red)
            XCTAssertEqual(TestMenus.foreground(of: bar), "title #ffff0000, overflow #ffff0000")
            var none = red
            none.foreground = nil
            bar.show(none)
            XCTAssertEqual(TestMenus.foreground(of: bar), theme, "the theme's again")
        }
    }

    /// Two actions captioned alike, one on the bar and one behind its overflow, are read where each stands: by the
    /// item each view of the bar stands for, never by its words.
    func testActionsCaptionedAlikeStandWhereEachIsPlaced() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [
                        ToolbarButton("Same"), ToolbarButton("Same").placement(at: .overflow),
                    ])
                } destination: { _ in
                    TitledPage(title: "Note")
                }
            }
            host.layOut()
            let bar = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar
            let onBar = TestMenus.laidOut(bar).map { $0.split(separator: " ").dropFirst(2).first.map(String.init) }

            XCTAssertEqual(onBar, ["1", "0"], "the first on the bar, the second behind its overflow")
        }
    }

    func testTheBarRestoresSearchOnReturnToThePage() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let host = AndroidRuntime.running {
                NavigationStack(path.projectedValue) {
                    SearchingPage()
                } destination: { _ in
                    TitledPage(title: "Result")
                }
            }
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let bar = navigation.bar
            let field = try XCTUnwrap(bar.search)
            XCTAssertEqual(Self.title(of: bar), "Search")

            path.wrappedValue = [1]
            host.runtime.pump.turn()
            XCTAssertNil(bar.search)
            XCTAssertEqual(Self.title(of: bar), "Result")

            XCTAssertTrue(host.goBack())
            host.runtime.pump.turn()
            XCTAssertIdentical(bar.search, field)
            XCTAssertEqual(Self.title(of: bar), "Search")
        }
    }

    /// The stack colors its bar; a page says whether the bar shows and whether it has a way back, and what
    /// its ground is and how far in its content stands.
    func testAStackAndItsPagesSayHowTheBarAndThePageLook() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let host = AndroidRuntime.running {
                NavigationStack(path.projectedValue) {
                    FurnishedPage(title: "Root")
                } destination: { number in
                    FurnishedPage(title: "Page \(number)", showsBackButton: number != 1, showsNavigationBar: number != 2)
                }
                .barBackground(.red)
                .barForegroundColor(.white)
            }
            host.layOut()
            let navigation = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            XCTAssertEqual(Self.color(of: navigation.bar), 0xFFFF_0000)
            XCTAssertEqual(navigation.bar.content.foreground.flatMap(AndroidView.argb), Int32(bitPattern: 0xFFFF_FFFF))
            let page = try XCTUnwrap(host.views(AndroidSingleChildView.self).first)
            XCTAssertEqual(Self.color(of: page), 0xFF00_00FF)
            let words = try XCTUnwrap(host.views(AndroidTextView.self).first)
            XCTAssertEqual(Java.callInt(words.reference, TestJava.getLeft), 16, "8 points in, at two pixels a point")

            path.wrappedValue = [1]
            host.runtime.pump.turn()
            XCTAssertEqual(navigation.bar.content.navigation, .none, "a page without a back button")
            XCTAssertTrue(host.goBack(), "the system's back left the application from a page to finish")
            host.runtime.pump.turn()
            XCTAssertEqual(path.wrappedValue, [1], "and no page went")
            path.wrappedValue = [1, 2]
            host.runtime.pump.turn()
            XCTAssertFalse(navigation.showsBar, "a page without a navigation bar")
            XCTAssertTrue(host.goBack(), "the system's back takes a page hiding its bar back")
            host.runtime.pump.turn()
            XCTAssertEqual(path.wrappedValue, [1])
        }
    }

    /// Tabs whose selected tab is a stack, pushed on a stack, stand under that tab's bar alone: the outer stack's bar
    /// hides over them and shows again over its own page.
    func testTabsOfStacksOnAStackStandUnderOneBar() throws {
        try onMainActor {
            let path = State(wrappedValue: [1])
            let host = AndroidRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in
                    TabView([0, 1]) { tab in
                        NavigationStack(State(wrappedValue: [Int]()).projectedValue) { TitledPage(title: "Tab \(tab)") }
                            destination: { number in TitledPage(title: "Pushed \(number)") }
                    }
                }
            }
            host.layOut()
            let stacks = host.views(AndroidNavigationStackView.self)
            let (outer, tab) = (try XCTUnwrap(stacks.first), try XCTUnwrap(stacks.dropFirst().first))
            XCTAssertFalse(outer.showsBar, "no bar laid over the tabs")
            XCTAssertTrue(tab.showsBar, "the tab's own")

            XCTAssertEqual(tab.bar.content.navigation, .back, "the only visible bar has no way back")
            tab.bar.onNavigation?()
            host.runtime.pump.turn()
            XCTAssertEqual(path.wrappedValue, [], "Back did not take the tabs off the outer stack")
            XCTAssertTrue(outer.showsBar, "the root's bar")
        }
    }

    /// A tab's picture and a bar action's stand at Android's icon size, 24 dp tall, as wide as their shape -
    /// a picture of 6 by 4 pixels and one of 40 by 20 points alike.
    func testATabsAndAnActionsPicturesStandAtTheIconSize() throws {
        try onMainActor {
            let host = AndroidRuntime.running {
                TabView([0, 1]) { number in
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(
                            title: "Tab \(number)",
                            actions: [ToolbarButton("Dot").icon("test_dot.png"), ToolbarButton("Wide").icon("test_wide.png")])
                    } destination: { _ in
                        TitledPage(title: "Pushed")
                    }
                    .pageIcon(number == 0 ? "test_dot.png" : "test_wide.png")
                }
            }
            host.layOut()
            let row = try XCTUnwrap(host.views(AndroidTabView.self).first?.heldViews().last)
            let bar = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first).bar
            let tall = TestPictures.pixels(24)
            let icons = "\(Int((Double(tall) * 1.5).rounded()))x\(tall), \(tall * 2)x\(tall)"

            XCTAssertEqual(TestPictures.tabs(row), icons)
            XCTAssertEqual(TestPictures.menu(JavaObject(try XCTUnwrap(Java.callObject(bar.reference, TestMenus.getMenu)))), icons)
        }
    }

    /// The color a view's background is painted in.
    @MainActor
    private static func color(of view: AndroidView) -> UInt32 {
        Java.frame {
            Java.callObject(view.reference, TestJava.getBackground).map {
                UInt32(bitPattern: Java.callInt($0, TestJava.getColor))
            } ?? 0
        }
    }

    /// The words the bar shows as its title; none where a view stands in for it.
    @MainActor
    private static func title(of bar: AndroidBarView) -> String {
        Java.frame {
            Java.callObject(bar.reference, TestJava.getToolbarTitle).map { words in
                Java.text(Java.callObject(words, TestJava.toText))
            } ?? ""
        }
    }

    /// A page a view presents as a sheet stands over the window's page; back takes it down, its state hears it,
    /// and the page under it shows again.
    func testASheetPresentsOverThePageAndBackTakesItDown() {
        onMainActor {
            let (first, second) = (State(wrappedValue: false), State(wrappedValue: false))
            let log = Received<String>()
            let host = AndroidRuntime.running(reducesMotion: true) { sheetsPage(first, second, log: log) }
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 1)

            log.values = []
            first.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 2, "the page, and the sheet over it")
            XCTAssertEqual(
                log.values.filter { $0.hasSuffix("appearing") }, ["Page disappearing", "Sheet 1 appearing"])

            log.values = []
            XCTAssertTrue(host.goBack())
            XCTAssertFalse(first.wrappedValue)
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 1)
            XCTAssertEqual(log.values.filter { $0.hasSuffix("appearing") }, ["Sheet 1 disappearing", "Page appearing"])
        }
    }

    /// The card of a page with a bar at its foot holds the bar under what the page asks, never in its place.
    func testASheetsCardHoldsTheBarAtItsPagesFoot() throws {
        try onMainActor {
            let bar = State(wrappedValue: false)
            let host = AndroidRuntime.running(reducesMotion: true) {
                Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                    VStack { Rectangle().width(300).height(300) }
                        .toolbar(.bottom) { if bar.wrappedValue { ToolbarButton("Keep") } }
                }
            }
            defer { host.finish() }
            host.runtime.pump.turn()
            let window = try XCTUnwrap(host.runtime.tree.root?.first(type: .window))
            let sheet = try XCTUnwrap(host.runtime.tree.presentedSheets(in: window).first)
            let size = Size(width: 1000, height: 800)
            let bare = AndroidSheets.card(for: sheet, in: size).height
            XCTAssertEqual(bare, 600, "what the page asks, two pixels a point")

            bar.wrappedValue = true
            host.runtime.pump.turn()
            let foot = try XCTUnwrap(((sheet.native as? AndroidElement)?.view as? AndroidPageView)?.toolbar).height(width: 560)
            XCTAssertGreaterThan(foot, 0)
            XCTAssertEqual(AndroidSheets.card(for: sheet, in: size).height, bare + Int32((foot * 2).rounded()))
        }
    }

    /// A sheet fills a window narrower than 600 points; in a wider one it stands on a card as large as its page asks
    /// - here the least, its words few - and one holding a stack, whose pages come and go, at the standard size, two
    /// pixels a point.
    func testASheetStandsOnACardAsLargeAsItsPageInAWideWindow() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                VStack {
                    Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) { Text("A note") }
                    Text("Under").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                        NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Root") } destination: { _ in
                            Text("Next")
                        }
                    }
                }
            }
            host.runtime.pump.turn()
            let window = try XCTUnwrap(host.runtime.tree.root?.first(type: .window))
            let sheets = host.runtime.tree.presentedSheets(in: window)
            XCTAssertEqual(sheets.count, 2)
            let (note, stack) = (sheets[0], sheets[1])
            @MainActor func card(_ sheet: MountedElement, _ width: Double) -> [Int32] {
                let card = AndroidSheets.card(for: sheet, in: Size(width: width, height: 800))
                return [card.width, card.height]
            }

            XCTAssertEqual(card(note, 599), [0, 0], "filling a narrow window")
            XCTAssertEqual(card(note, 1000), [560, 360], "its least")
            XCTAssertEqual(card(stack, 1000), [1120, 1280], "the standard size")

            let page = TestJava.root()
            let holder = try withExtendedLifetime(page) {
                try XCTUnwrap(Java.callStaticObject(
                    JavaAPI.views, JavaAPI.sheet, .object(AndroidRuntime.context), .object(page.reference),
                    .int(600), .int(400)).map(JavaObject.init))
            }
            Java.call(holder.reference, JavaAPI.measure, .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, 2000)),
                      .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, 1600)))
            Java.call(holder.reference, JavaAPI.layout, .int(0), .int(0), .int(2000), .int(1600))
            let shown = try XCTUnwrap(Java.callObject(holder.reference, TestJava.getChildAt, .int(0)).map(JavaObject.init))
            XCTAssertEqual([Java.callInt(shown.reference, TestJava.getWidth), Java.callInt(shown.reference, TestJava.getHeight)],
                           [600, 400], "a card in the middle")
        }
    }

    /// A sheet on a card stands on the whole window as the window narrows past 600 points, and on a card again as it
    /// widens: the same page, and what is laid over it, moved from one to the other.
    func testASheetCrossesFromCardToWindowAsTheWindowDoes() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) { ZStack {} }
            defer { withExtendedLifetime(host) {} }
            let page = TestJava.root(), over = TestJava.root()
            let holder = try withExtendedLifetime(page) {
                try XCTUnwrap(Java.callStaticObject(
                    JavaAPI.views, JavaAPI.sheet, .object(AndroidRuntime.context), .object(page.reference),
                    .int(600), .int(400)).map(JavaObject.init))
            }
            @MainActor func child(of parent: jobject, _ index: Int32 = 0) -> JavaObject? {
                Java.callObject(parent, TestJava.getChildAt, .int(index)).map(JavaObject.init)
            }
            @MainActor func same(_ one: JavaObject?, _ other: JavaObject) -> Bool {
                Java.jni.IsSameObject(Java.env, one?.reference, other.reference) != 0
            }
            @MainActor func size(_ width: Int32, _ height: Int32) -> Bool {
                Java.callStaticBool(JavaAPI.views, JavaAPI.sizeSheet, .object(holder.reference), .int(width), .int(height))
            }
            let card = try XCTUnwrap(child(of: holder.reference))
            Java.call(card.reference, JavaAPI.addView, .object(over.reference), .int(-1), .int(-1))
            XCTAssertTrue(same(child(of: card.reference), page), "on a card in a wide window")

            XCTAssertTrue(size(0, 0), "moved")
            XCTAssertTrue(same(child(of: holder.reference), page), "the page on the whole narrow window")
            XCTAssertTrue(same(child(of: holder.reference, 1), over), "with what is laid over it")

            XCTAssertTrue(size(600, 400), "moved back")
            XCTAssertFalse(size(600, 400), "standing where it is")
            Java.call(holder.reference, JavaAPI.measure, .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, 2000)),
                      .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, 1600)))
            Java.call(holder.reference, JavaAPI.layout, .int(0), .int(0), .int(2000), .int(1600))
            let widened = try XCTUnwrap(child(of: holder.reference))
            XCTAssertTrue(same(child(of: widened.reference), page), "on a card again as the window widens")
            XCTAssertTrue(same(child(of: widened.reference, 1), over))
            XCTAssertEqual(
                [Java.callInt(widened.reference, TestJava.getWidth), Java.callInt(widened.reference, TestJava.getHeight)],
                [600, 400])
        }
    }

    /// The activity's root drawn edge to edge, as an application's is, hears what stands over it in its window: the
    /// status bar at the top.
    func testARootDrawnEdgeToEdgeHearsTheStatusBar() {
        onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) { ZStack {} }
            let (window, root) = (TestContext.window.reference, host.root.reference)
            Java.call(window, AndroidDriver.setContentView, .object(root))
            Java.callStatic(JavaAPI.views, Self.edgeToEdge, .object(window), .object(root), .bool(true))
            defer { Java.callStatic(Self.systemBars, Self.fitted, .object(window), .object(root)) }
            TestWindow.run(for: 300)
            XCTAssertGreaterThan(host.windowInsets.top, 0, "the status bar")
        }
    }

    @MainActor private static let edgeToEdge = Java.staticMethod(
        JavaAPI.views, "edgeToEdge", "(Landroid/app/Activity;Landroid/view/View;Z)V")
    @MainActor private static let systemBars = Java.findClass("stateui/android/test/TestSystemBars")
    @MainActor private static let fitted = Java.staticMethod(
        systemBars, "fitted", "(Landroid/app/Activity;Landroid/view/View;)V")

    /// Drawn edge to edge, a page's content stands clear of what stands over the window - the status bar, the
    /// navigation bar - and where it lets itself under the bars it reaches the window's edges; two pixels a point.
    func testAPageStandsClearOfTheSystemsBarsUnlessItSaysSo() throws {
        try onMainActor {
            let under = State(wrappedValue: false)
            let host = AndroidRuntime.running(reducesMotion: true) {
                ZStack {}.ignoresSafeArea(under.wrappedValue ? .all : []).id("content")
            }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            host.layOut()
            let content = try XCTUnwrap(host.view(id: .named("content")))
            XCTAssertEqual([content.frame.y, content.frame.height], [48, 1920 - 48 - 96], "clear of both bars")

            under.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertEqual([content.frame.y, content.frame.height], [0, 1920], "under them")
        }
    }

    /// A stack's bar reaches under the status bar, its own words clear of it, and its page stands below it, clear of
    /// the navigation bar.
    func testAStacksBarReachesUnderTheStatusBar() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    ZStack {}.id("content").pageTitle("Under the bar")
                } destination: { _ in Text("Next") }
            }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            host.layOut()
            let stack = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let bar = stack.bar
            XCTAssertEqual(bar.frame.y, 0, "from the screen's top")
            XCTAssertEqual(Java.callInt(bar.reference, TestJava.getPaddingTop), 48, "its words clear of the status bar")
            let content = try XCTUnwrap(host.view(id: .named("content")))
            XCTAssertEqual(content.frame.y, 0, "the page right below the bar, in its own place")
            XCTAssertEqual(content.frame.height, 1920 - bar.frame.height - 96, "clear of the navigation bar")
        }
    }

    /// A STACK'S INSETS STAND AROUND ITS BAR AND ITS PAGES: a banner below the status bar with the stack's bar below it,
    /// a player over the navigation bar - and a page pushed leaves both where they stand, the same views.
    func testAStacksInsetsStandAroundItsBarAndItsPages() throws {
        try onMainActor {
            let path = State(wrappedValue: [Int]())
            let host = AndroidRuntime.running(reducesMotion: true) {
                NavigationStack(path.projectedValue) {
                    ZStack {}.id("root").pageTitle("Root")
                } destination: { _ in ZStack {}.id("next").pageTitle("Next") }
                .safeAreaInset(edge: .top) { Rectangle().fill(.red).height(40).id("banner") }
                .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(60).id("player") }
            }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            host.layOut()
            let stack = try XCTUnwrap(host.views(AndroidNavigationStackView.self).first)
            let views = try ["banner", "player"].map { try XCTUnwrap(host.view(id: .named($0))) }
            // The system's bars are told in pixels, the insets asked in points.
            let (banner, player) = (40 * stack.density, 60 * stack.density)
            for page in ["root", "next"] {
                let content = try XCTUnwrap(host.view(id: .named(page)))
                XCTAssertEqual(Self.top(views[0]), 48, "\(page): the banner below the status bar")
                XCTAssertEqual(Self.top(stack.bar), 48 + banner, "\(page): the stack's bar below the banner")
                XCTAssertEqual(Java.callInt(stack.bar.reference, TestJava.getPaddingTop), 0, "no status bar over it")
                XCTAssertEqual(Self.top(views[1]), 1920 - 96 - player, "\(page): the player over the navigation bar")
                XCTAssertEqual(Self.top(content) + Double(content.frame.height), 1920 - 96 - player, "\(page): its page above it")
                path.wrappedValue = [1]
                host.runtime.pump.turn()
                host.layOut()
                XCTAssertTrue(try ["banner", "player"].map { try XCTUnwrap(host.view(id: .named($0))) }
                    .elementsEqual(views, by: ===), "the same views")
            }
        }
    }

    /// Where `view` stands down from the window's top, in pixels.
    @MainActor private static func top(_ view: AndroidView) -> Double {
        var (y, each) = (0.0, Optional(view.outermost))
        Java.frame {
            while let one = each {
                y += Double(Java.callInt(one, TestJava.getTop))
                let parent = Java.callObject(one, JavaAPI.getParent)
                each = parent.flatMap { Java.jni.IsInstanceOf(Java.env, $0, JavaAPI.view) != 0 ? $0 : nil }
            }
        }
        return y
    }

    /// A page's scroller let under the navigation bar keeps its depth clear at its end, Android's padding drawn
    /// through, so its last row scrolls out from under it.
    func testAPagesScrollerUnderTheNavigationBarKeepsItsLastRowClear() throws {
        try onMainActor {
            let host = AndroidRuntime.running(reducesMotion: true) {
                Grid { ScrollView { Text("rows").height(2000) } }.ignoresSafeArea(.all)
            }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            host.layOut()
            let scroll = try XCTUnwrap(host.views(AndroidScrollView.self).first?.scrollers.first)
            XCTAssertEqual(Java.callInt(scroll.reference, TestJava.getPaddingTop), 48)
            XCTAssertEqual(Java.callInt(scroll.reference, TestJava.getPaddingBottom), 96)
        }
    }

    /// A page's scroller keeps the bars clear as its orientations change: the scrollers made for the new orientations
    /// keep them too.
    func testAPagesScrollerKeepsTheBarsClearAsItsAxesChange() throws {
        try onMainActor {
            let both = State(wrappedValue: false)
            let host = AndroidRuntime.running(reducesMotion: true) {
                Grid {
                    ScrollView { Text("rows").height(2000).width(2000) }
                        .orientations(both.wrappedValue ? .all : .vertical)
                }
                .ignoresSafeArea(.all)
            }
            host.insetsChanged(left: 0, top: 48, right: 0, bottom: 96, keyboard: 0)
            host.layOut()
            both.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            let scrollers = try XCTUnwrap(host.views(AndroidScrollView.self).first?.scrollers)
            XCTAssertEqual(scrollers.count, 2, "one down, one across")
            let down = try XCTUnwrap(scrollers.first)
            XCTAssertEqual(Java.callInt(down.reference, TestJava.getPaddingTop), 48)
            XCTAssertEqual(Java.callInt(down.reference, TestJava.getPaddingBottom), 96)
        }
    }

    /// Whether `view` stands in `ancestor`, through its parents.
    @MainActor private static func standsIn(_ ancestor: jobject, _ view: jobject) -> Bool {
        let getParent = Java.method(JavaAPI.view, "getParent", "()Landroid/view/ViewParent;")
        var each = Java.callObject(view, getParent)
        while let parent = each {
            if Java.jni.IsSameObject(Java.env, parent, ancestor) != 0 { return true }
            each = Java.callObject(parent, getParent)
        }
        return false
    }

    /// A sheet stays over the window as the arrangement under it changes - the view presenting it showing another:
    /// the new arrangement stands in the window, under the sheet.
    func testASheetStaysAsTheArrangementUnderItChanges() throws {
        try onMainActor {
            let (swapped, presented) = (State(wrappedValue: false), State(wrappedValue: true))
            let host = AndroidRuntime.running(reducesMotion: true) {
                Swapping(swapped: swapped.wrappedValue)
                    .sheet(isPresented: presented.projectedValue) { Text("Sheet").id("sheet") }
            }
            host.layOut()
            let sheet = try XCTUnwrap(host.view(id: .named("sheet")))
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 2, "the page and the sheet")

            swapped.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            XCTAssertNotNil(host.view(id: .named("after")), "the new arrangement")
            XCTAssertTrue(host.view(id: .named("sheet")) === sheet, "the same sheet")
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 2, "the new page and the sheet")
            XCTAssertTrue(Self.standsIn(host.root.reference, sheet.outermost), "the sheet still stands in the window")
        }
    }

    /// A sheet stays over the window as the window is arranged anew under it - a branch choosing another stack, the
    /// sheet written on the branch: the new stack stands in the window, and the sheet still over it.
    func testASheetStaysAsTheWindowIsArrangedAnew() throws {
        try onMainActor {
            let (stacked, presented) = (State(wrappedValue: false), State(wrappedValue: true))
            let host = AndroidRuntime.running(reducesMotion: true) {
                Arranging(stacked: stacked.wrappedValue)
                    .sheet(isPresented: presented.projectedValue) { Text("Sheet").id("sheet") }
            }
            host.layOut()
            let sheet = try XCTUnwrap(host.view(id: .named("sheet")))
            XCTAssertTrue(Self.standsIn(host.root.reference, sheet.outermost), "the sheet stands in the window")

            stacked.wrappedValue = true
            host.runtime.pump.turn()
            host.layOut()
            let stack = try XCTUnwrap(host.view(id: .named("stacked")), "the stack")
            XCTAssertTrue(Self.standsIn(host.root.reference, stack.outermost), "the stack stands in the window")
            let shown = try XCTUnwrap(host.view(id: .named("sheet")), "the sheet")
            XCTAssertTrue(shown === sheet, "the same sheet")
            XCTAssertTrue(Self.standsIn(host.root.reference, shown.outermost), "the sheet still stands in the window")
        }
    }

    /// The program closing sheets takes their pages down after the tree has let them go - a page shown hears it
    /// disappears as it leaves, and nothing more - and the page under them shows again.
    func testThePageUnderPagesTheProgramTakesDownShowsAgain() {
        onMainActor {
            let (first, second) = (State(wrappedValue: false), State(wrappedValue: false))
            let log = Received<String>()
            let host = AndroidRuntime.running(reducesMotion: true) { sheetsPage(first, second, log: log) }
            (first.wrappedValue, second.wrappedValue) = (true, true)
            host.runtime.pump.turn()
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 3)

            log.values = []
            second.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 2)
            XCTAssertEqual(log.values.filter { $0.hasSuffix("appearing") }, ["Sheet 2 disappearing", "Sheet 1 appearing"])

            log.values = []
            first.wrappedValue = false
            host.runtime.pump.turn()
            XCTAssertEqual(Java.callInt(host.root.reference, TestJava.getChildCount), 1)
            XCTAssertEqual(log.values.filter { $0.hasSuffix("appearing") }, ["Sheet 1 disappearing", "Page appearing"])
        }
    }

    /// A window showing another arrangement: the one the tree let go hears it disappears as it goes, then the new one
    /// appears.
    func testAnArrangementTheWindowShowsInsteadAppears() {
        onMainActor {
            let stacked = State(wrappedValue: false)
            let path = State(wrappedValue: [Int]())
            let log = Received<String>()
            let host = AndroidRuntime.running {
                if !stacked.wrappedValue { return TitledPage(title: "Page", log: log) }
                return NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root", log: log)
                } destination: { _ in
                    TitledPage(title: "Pushed")
                }
            }

            log.values = []
            stacked.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(host.views(AndroidTextView.self).map(\.text), ["Root"])
            XCTAssertEqual(log.values.filter { $0.hasSuffix("appearing") }, ["Page disappearing", "Root appearing"])
        }
    }

    /// The inspector docked in the window is its overlay: over the page and under a sheet presented over it, as
    /// every overlay of the window, taking no touch beside its panel, and gone once the inspector closes.
    func testTheWindowsOverlayStandsOverItsPagesAndLetsATouchBesideItThrough() throws {
        try onMainActor {
            let (first, second) = (State(wrappedValue: false), State(wrappedValue: false))
            let windows = Received<WindowSession>()
            let host = AndroidRuntime.running(reducesMotion: true) { sheetsPage(first, second, windows: windows) }
            let session = try XCTUnwrap(windows.values.last)
            defer { session.debugInspector = nil }
            host.layOut()

            session.debugInspector = .bottom
            host.runtime.pump.turn()
            host.layOut()
            let overlay = try XCTUnwrap((host.runtime.tree.root?.first(type: .overlay)?.native as? AndroidElement)?.view, "no overlay view")
            let root = host.root.reference
            XCTAssertEqual(Java.callInt(root, TestJava.getChildCount), 2, "the page, and the overlay over it")
            XCTAssertEqual(Java.callInt(root, TestJava.indexOfChild, .object(overlay.reference)), 1)
            XCTAssertEqual(overlay.frame.width, 1080)
            XCTAssertEqual(overlay.frame.height, 1920)
            XCTAssertFalse(overlay.touched(x: 540, y: 100), "the overlay took a touch beside its panel")

            first.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertEqual(Java.callInt(root, TestJava.getChildCount), 3)
            XCTAssertEqual(Java.callInt(root, TestJava.indexOfChild, .object(overlay.reference)), 1,
                           "the window's, under the sheet that rose over it")

            session.debugInspector = nil
            host.runtime.pump.turn()
            XCTAssertEqual(Java.callInt(root, TestJava.getChildCount), 2, "the page and the sheet")
            XCTAssertEqual(Java.callInt(root, TestJava.indexOfChild, .object(overlay.reference)), -1)
        }
    }
}

/// A page on a blue ground with its words 8 points in, saying whether its bar shows and has a way back.
private struct FurnishedPage: View {
    let title: String
    var showsBackButton = true
    var showsNavigationBar = true

    var body: some View {
        VStack { Text(title) }
            .padding(8)
            .pageTitle(title)
            .pageBackground(.blue)
            .showsBackButton(showsBackButton)
            .showsNavigationBar(showsNavigationBar)
    }
}

/// A page with search in the toolbar.
private struct SearchingPage: View {
    @State private var query = ""

    var body: some View {
        let query = $query
        return Text("Results")
            .toolbar { SearchField(query).placeholder("Search") }
            .pageTitle("Search")
    }
}

/// A page telling its window, presenting a sheet while `first` which presents another in it while `second`.
@MainActor
private func sheetsPage(
    _ first: State<Bool>, _ second: State<Bool>, log: Received<String> = Received(),
    windows: Received<WindowSession> = Received()
) -> some View {
    ScenePage(log: log, windows: windows)
        .sheet(isPresented: first.projectedValue) {
            TitledPage(title: "Sheet 1", log: log)
                .sheet(isPresented: second.projectedValue) { TitledPage(title: "Sheet 2", log: log) }
        }
}

/// A window arranged as one stack, or as another once stacked.
private struct Arranging: View {
    let stacked: Bool
    @State private var path: [Int] = []
    @State private var other: [Int] = []

    var body: some View {
        if stacked {
            NavigationStack($path) { Text("Stacked").id("stacked") } destination: { _ in Text("Next") }
        } else {
            NavigationStack($other) { Text("Plain").id("plain") } destination: { _ in Text("Next") }
        }
    }
}

/// An arrangement of one kind, or of another once swapped.
private struct Swapping: View {
    let swapped: Bool

    var body: some View {
        if swapped { ZStack { Text("After").id("after") } } else { VStack { Text("Before").id("before") } }
    }
}

/// A page that tells its window as it comes.
private struct ScenePage: View {
    let log: Received<String>
    let windows: Received<WindowSession>

    @Environment(\.window) private var window

    var body: some View {
        let (windows, window) = (self.windows, self.window)
        return TitledPage(title: "Page", log: log).onCreated { windows.values.append(window) }
    }
}

/// A split whose sidebar slides over a stack, as on a phone.
@MainActor
private func drawerOverStack(sidebar: some View) -> some View {
    SidebarView {
        sidebar
    } detail: {
        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
            TitledPage(title: "Home")
        } destination: { _ in
            TitledPage(title: "Deeper")
        }
    }
    .showsSidebar(State(wrappedValue: false).projectedValue)
}

/// `content` in a window painted `color`.
private struct WindowPainted<Content: View>: View {
    @Environment(\.window) private var window
    let color: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        let (window, color) = (self.window, self.color)
        return content().onCreated { window.background = .color(color) }
    }
}

/// A page that names itself, and writes each phase it hears into `log`.
private struct TitledPage: View {
    let title: String
    var icon: ImageSource? = nil
    var log: Received<String>? = nil
    var actions: [ToolbarButton] = []

    var body: some View {
        let words = Text(title).toolbar { actions }.pageTitle(title)
        return (icon.map { words.pageIcon($0) } ?? words).loggingPhases(log, as: title)
    }
}

/// Where the bar's buttons and words stand: `TestBars.java`.
@MainActor
private enum BarLines {
    private static let shiftedViews = Java.staticMethod(
        Java.findClass("stateui/android/test/TestBars"), "shifted", "(Landroid/view/View;)I")

    /// How many views `bar` holds stand shifted across, as a slide moves them.
    static func shifted(_ bar: AndroidView) -> Int {
        Int(Java.callStaticInt(Java.findClass("stateui/android/test/TestBars"), shiftedViews, .object(bar.reference)))
    }

    private static let owner = Java.findClass("stateui/android/test/TestBars")
    private static let read = Java.staticMethod(owner, "middles", "(Landroid/widget/Toolbar;)Ljava/lang/String;")

    /// The vertical middle, in pixels from the bar's top, of each button and line of words it shows - the bar laid
    /// out again at its size first, as a window lays out a toolbar that asked for it.
    static func middles(_ bar: AndroidView) -> [Double] {
        bar.layOut(width: bar.frame.width, height: bar.frame.height)
        let said = Java.frame {
            Java.callStaticObject(owner, read, .object(bar.reference)).map { Java.text($0) } ?? ""
        }
        return said.split(separator: ",").compactMap { Double($0) }
    }
}

/// The color a page's view stands on, as ARGB.
@MainActor
private enum PageGround {
    private static let colorDrawable = Java.findClass("android/graphics/drawable/ColorDrawable")
    private static let getColor = Java.method(colorDrawable, "getColor", "()I")

    /// The color `page`'s view is painted in; nil where it paints none, or no one color.
    static func color(of page: MountedElement) -> UInt32? {
        guard let view = (page.native as? AndroidElement)?.view,
              let ground = Java.callObject(view.reference, JavaAPI.getBackground)
        else { return nil }
        defer { Java.release(local: ground) }
        guard Java.jni.IsInstanceOf(Java.env, ground, colorDrawable) != 0 else { return nil }
        return UInt32(truncatingIfNeeded: Java.callInt(ground, getColor))
    }
}
