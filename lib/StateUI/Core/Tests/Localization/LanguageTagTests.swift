// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@testable import StateUI

/// A language tag as StateUI reads it: its parts, its standard spelling, and whether it is one at all.
final class LanguageTagTests: XCTestCase {
    func testATagIsReadIntoItsParts() {
        let tag: LanguageTag = "sr-Latn-RS"

        XCTAssertEqual(tag.language, "sr")
        XCTAssertEqual(tag.script, "Latn")
        XCTAssertEqual(tag.region, "RS")
        XCTAssertTrue(tag.isValid)
    }

    func testATagIsKeptInItsStandardSpelling() {
        XCTAssertEqual(LanguageTag("PL_pl").identifier, "pl-PL")
        XCTAssertEqual(LanguageTag("zh-hant-tw").identifier, "zh-Hant-TW")
        XCTAssertEqual(LanguageTag("pl_PL.UTF-8@euro").identifier, "pl-PL",
            "a POSIX locale names its language and region")
        XCTAssertEqual(LanguageTag("de@euro").identifier, "de")
        for text in [".en", "@en", ".UTF-8", "@euro", "."] {
            XCTAssertFalse(LanguageTag(text).isValid, "\(text): a POSIX suffix with no language before it is no tag")
            XCTAssertEqual(LanguageTag(text).identifier, text)
        }
        XCTAssertEqual(LanguageTag("es-419").region, "419")
    }

    func testTextThatIsNoTagSaysSo() {
        XCTAssertFalse(LanguageTag("").isValid)
        XCTAssertFalse(LanguageTag("polish").isValid)
        XCTAssertFalse(LanguageTag("pl-PL-").isValid)
        XCTAssertEqual(LanguageTag("polish").identifier, "polish", "what is no tag is kept as written")
    }

    /// A tag is read as BCP 47 writes it, in ASCII letters and digits: a singleton with its parts after it, a
    /// private use alone, each part where it stands.
    func testATagIsReadAsBCP47WritesIt() {
        XCTAssertFalse(LanguageTag("en-x").isValid, "a singleton with nothing after it")
        XCTAssertFalse(LanguageTag("en-u").isValid)
        XCTAssertFalse(LanguageTag("żół-PL").isValid, "letters outside ASCII")
        XCTAssertFalse(LanguageTag("pl-٣٣٣").isValid, "digits outside ASCII")
        XCTAssertFalse(LanguageTag("pl-PL-Latn").isValid, "a script after the region")
        XCTAssertTrue(LanguageTag("x-private").isValid, "a private use alone")
        XCTAssertEqual(LanguageTag("X-Private").identifier, "x-private")
        XCTAssertEqual(LanguageTag("x-private").language, "", "which names no language")
        XCTAssertEqual(LanguageTag("en-us-u-ca-gregory").identifier, "en-US-u-ca-gregory", "an extension")
        XCTAssertEqual(LanguageTag("DE-ch-1996").identifier, "de-CH-1996", "a variant")
        XCTAssertEqual(LanguageTag("sl-rozaj-biske-x-mine").identifier, "sl-rozaj-biske-x-mine")
    }

    /// A variant or an extension's singleton stands once in a tag, a private use's parts as often as written; and the
    /// text is ASCII as written, before any case is changed - the Kelvin sign lowers to an ASCII `k`.
    func testATagSaysEachVariantAndSingletonOnceInASCII() {
        XCTAssertFalse(LanguageTag("de-DE-1901-1901").isValid, "a variant twice")
        XCTAssertFalse(LanguageTag("en-a-bbb-a-ccc").isValid, "a singleton twice")
        XCTAssertTrue(LanguageTag("en-a-bbb-b-ccc-x-a-a").isValid, "a private use's parts repeat")
        XCTAssertFalse(LanguageTag("\u{212A}K-PL").isValid, "the Kelvin sign")
    }

    /// An extended language stands between the language and its script and region, and leaves both read.
    func testAnExtendedLanguageKeepsItsScriptAndRegion() {
        let tag = LanguageTag("ZH-CMN-hant-tw")

        XCTAssertTrue(tag.isValid)
        XCTAssertEqual(tag.identifier, "zh-cmn-Hant-TW")
        XCTAssertEqual(tag.language, "zh")
        XCTAssertEqual(tag.script, "Hant")
        XCTAssertEqual(tag.region, "TW")
        XCTAssertEqual(tag.likelyScript, "Hant")
    }

    func testAScriptLeftUnsaidIsTheOneItsLanguageIsWrittenIn() {
        XCTAssertEqual(LanguageTag("sr").likelyScript, "Cyrl")
        XCTAssertEqual(LanguageTag("zh-TW").likelyScript, "Hant")
        XCTAssertEqual(LanguageTag("zh").likelyScript, "Hans")
        XCTAssertEqual(LanguageTag("pl").likelyScript, "Latn")
        XCTAssertEqual(LanguageTag("sr-Latn").likelyScript, "Latn", "a script said wins")
    }

    func testRightToLeftScriptsAreKnown() {
        XCTAssertEqual(LanguageTag("ar").writingDirection, .rightToLeft)
        XCTAssertEqual(LanguageTag("he-IL").writingDirection, .rightToLeft)
        XCTAssertEqual(LanguageTag("pl").writingDirection, .leftToRight)
        XCTAssertEqual(LanguageTag("pa-Arab").writingDirection, .rightToLeft, "a script said decides")
    }
}
