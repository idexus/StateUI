import XCTest
@testable import GalleryUI

/// A theme's look is composed field by field, each field a state the scene keeps under a key of its own.
@MainActor
final class ComposedLookTests: XCTestCase {
    /// Each theme wears the gallery's own look until the user composes one.
    func testEachThemeWearsItsOwnLookAtFirst() {
        let appearance = SessionAppearance()

        XCTAssertEqual(appearance.lightLook, .light)
        XCTAssertEqual(appearance.darkLook, .dark)
    }

    /// A field composed is worn by its theme alone; back to its own look, the theme's fields start from it again.
    func testAComposedFieldIsWornByItsThemeAlone() {
        let appearance = SessionAppearance()

        appearance.darkBarsMaterial = .color
        appearance.darkComposed = true
        XCTAssertEqual(appearance.darkLook.bars.material, .color)
        XCTAssertEqual(appearance.lightLook, .light, "the other theme untouched")

        appearance.wearOwnLook(dark: true)
        XCTAssertEqual(appearance.darkLook, .dark)
        XCTAssertEqual(appearance.darkBarsMaterial, ThemeLook.dark.bars.material)
    }
}
