// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance

/// What the Android driver reads of the bar an arrangement declares: Android's toolbar over the page it shows - the
/// color it is painted and the color its title is drawn in - and of a page's bar.
extension AndroidDriver {
    /// `property` of the bar the page `element` shows stands under; nil where no stack gives that page a bar.
    static func barHolds(_ property: PropertyKey, of element: MountedElement) -> MemberValue? {
        // A toolbar standing in content wears its look itself; an arrangement's is its stack's bar's.
        let own = element.type == .toolbar ? (element.native as? AndroidElement)?.view as? AndroidBarView : nil
        var each = element.visiblePage
        while let found = each, found.type != .navigationStack { each = found.parent }
        guard let bar = own ?? ((each?.native as? AndroidElement)?.view as? AndroidNavigationStackView)?.bar
        else { return nil }
        let asked = own.map { _ in HostMaterial(element.value(.barBackground)).painted } ?? element.barMaterial.painted
        switch property {
        case .barBackground where HostBrush(asked).isGradient:
            return gradient(on: bar, asked: asked)
        case .barBackground, .barForegroundColor:
            let reading = property == .barBackground ? barBackground : barForeground
            let argb = UInt32(bitPattern: Java.callStaticInt(testBars, reading, .object(bar.reference)))
            guard argb != 0 else { return nil }
            let painted = Color(
                red: Int(argb >> 16 & 0xFF), green: Int(argb >> 8 & 0xFF), blue: Int(argb & 0xFF),
                opacity: Double(argb >> 24) / 255)
            // The bar's color, or the blur it stands in for: Android blurs nothing behind a bar.
            return property == .barBackground ? StandIns.material(painted: painted).memberValue : painted.memberValue
        default:
            return nil
        }
    }

    /// The gradient the bar's background draws: `asked`, the line's gradient the tree asks of the bar, where the
    /// background drawn at the bar's size shows each of its stops' colors where the stop stands - the pixels decide,
    /// the tree's gradient says where to look; nil where they show another.
    private static func gradient(on bar: AndroidBarView, asked: MemberValue?) -> MemberValue? {
        guard case .linear(let from, let to, let stops) = HostBrush(asked) else { return nil }
        for stop in stops {
            guard let wanted = stop.color.color else { return nil }
            let (x, y) = (from.x + stop.offset * (to.x - from.x), from.y + stop.offset * (to.y - from.y))
            let argb = UInt32(bitPattern: Java.callStaticInt(
                testBars, barBackgroundAt, .object(bar.reference), .float(Float(x)), .float(Float(y))))
            let shown = [argb >> 16 & 0xFF, argb >> 8 & 0xFF, argb & 0xFF].map(Int.init)
            guard zip(shown, [wanted.red, wanted.green, wanted.blue]).allSatisfy({ abs($0 - Int($1)) <= 3 })
            else { return nil }
        }
        return asked
    }

    /// Whether the stack a page stands on shows its bar over it, its title, and the way back there -
    /// Android's toolbar as it stands while that page is on top; nil where the page stands on no stack.
    static func pageBarHolds(_ property: PropertyKey, of page: MountedElement) -> MemberValue? {
        guard let stack = page.parent, stack.type == .navigationStack,
              let bar = ((stack.native as? AndroidElement)?.view as? AndroidNavigationStackView)?.bar
        else { return nil }
        switch property {
        case .showsNavigationBar:
            return Java.callStaticBool(testBars, barShown, .object(bar.reference)).memberValue
        case .showsTitle:
            return Java.callStaticBool(testBars, barTitled, .object(bar.reference)).memberValue
        // Where the bar stands the title, as drawn.
        case .titlePosition:
            guard let words = page.value(PageElementContract.title.token)?.string else { return nil }
            let atStart = Java.frame {
                Java.callStaticBool(testBars, barTitleAtStart, .object(bar.reference), .object(Java.string(words)))
            }
            return (atStart ? TitlePosition.start : .automatic).memberValue
        case .showsBackButton:
            let words = Java.frame {
                Java.callStaticObject(testBars, barNavigation, .object(bar.reference)).map { Java.text($0) }
            }
            return (words == "Back").memberValue
        case .showsCloseButton:
            let words = Java.frame {
                Java.callStaticObject(testBars, barNavigation, .object(bar.reference)).map { Java.text($0) }
            }
            return (words == "Close").memberValue
        default:
            return nil
        }
    }

    /// Whether the sidebar view's sidebar's own bar shows the toggle at its end.
    static func sidebarBarOffersToggle(_ split: AndroidSidebarView) -> Bool {
        Java.callStaticBool(testBars, barEndButton, .object(split.drawer.bar.reference))
    }

    private static let testBars = Java.findClass("stateui/android/test/TestBars")
    private static let barEndButton = Java.staticMethod(testBars, "endButton", "(Landroid/widget/Toolbar;)Z")
    private static let barTitleAtStart = Java.staticMethod(
        testBars, "titleAtStart", "(Landroid/widget/Toolbar;Ljava/lang/String;)Z")
    private static let barNavigation = Java.staticMethod(
        testBars, "navigation", "(Landroid/widget/Toolbar;)Ljava/lang/String;")
    private static let barShown = Java.staticMethod(testBars, "shown", "(Landroid/widget/Toolbar;)Z")
    private static let barPressNavigation = Java.staticMethod(
        testBars, "pressNavigation", "(Landroid/widget/Toolbar;)Z")

    /// Presses the navigation button of the bar over `page`, as a touch does; false where it shows none.
    static func pressNavigation(over page: MountedElement) -> Bool {
        guard let stack = page.parent, stack.type == .navigationStack,
              let bar = ((stack.native as? AndroidElement)?.view as? AndroidNavigationStackView)?.bar
        else { return false }
        return Java.callStaticBool(testBars, barPressNavigation, .object(bar.reference))
    }
    private static let barTitled = Java.staticMethod(testBars, "titled", "(Landroid/widget/Toolbar;)Z")
    private static let barBackground = Java.staticMethod(testBars, "background", "(Landroid/widget/Toolbar;)I")
    private static let barBackgroundAt = Java.staticMethod(testBars, "backgroundAt", "(Landroid/widget/Toolbar;FF)I")
    private static let barForeground = Java.staticMethod(testBars, "foreground", "(Landroid/widget/Toolbar;)I")
}
