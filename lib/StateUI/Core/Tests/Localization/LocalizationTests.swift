// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A localization: which language it resolves to, and the parts of resources a view reads through it.
//
// The promises pinned here:
//
//   - no language chosen follows the user's languages in order, the catalog's default where none matches;
//   - a part read with `@Environment` comes in the nearest localization's language;
//   - a change of language rebuilds the readers and never the provider, nor a document with its own;
//   - `speaking(_:)` is one stable object per language, its formats following its base.

import XCTest
@_spi(Host) @testable import StateUI

enum TestLanguage: LanguageTag, CaseIterable {
    case english = "en"
    case polish = "pl"
}

enum TestCatalog: LanguageCatalog {
    static let defaultLanguage = TestLanguage.english
}

struct TestWords: LocalizedResources {
    typealias Catalog = TestCatalog

    let save: String
    let files: Message<Int>

    static func resources(for language: TestLanguage) -> TestWords {
        switch language {
        case .english: .english
        case .polish: .polish
        }
    }

    static let english = TestWords(
        save: "Save",
        files: Message { count, context in
            let number = context.number(count)
            return context.plural(count, one: "\(number) file", other: "\(number) files")
        })

    static let polish = TestWords(
        save: "Zapisz",
        files: Message { count, context in
            let number = context.number(count)
            return context.plural(
                count, one: "\(number) plik", few: "\(number) pliki", many: "\(number) plików",
                other: "\(number) pliku")
        })
}

enum Serbian: LanguageTag, CaseIterable {
    case cyrillic = "sr-Cyrl"
    case latin = "sr-Latn"
}

enum SerbianCatalog: LanguageCatalog {
    static let defaultLanguage = Serbian.cyrillic
}

/// Counts how often a body ran.
private final class Builds {
    var count = 0
}

/// Reads one part of the resources - the view a change of language rebuilds.
private struct SaveLabel: View {
    let builds: Builds
    @Environment var words: TestWords

    var body: some View {
        builds.count += 1
        return AnyView(node: label(words.save))
    }
}

/// Owns a localization, gives it, and reads nothing of it.
private struct Provider: View {
    let builds: Builds
    let reader: Builds
    let localization: Localization<TestCatalog>

    var body: some View {
        builds.count += 1
        return AnyView(node: stack([SaveLabel(builds: reader).environment(localization).node]))
    }
}

/// The interface and a document beside it, each with its own localization.
private struct InterfaceAndDocument: View {
    let interfaceReader: Builds
    let documentReader: Builds
    let interface: Localization<TestCatalog>
    let document: Localization<TestCatalog>

    var body: some View {
        VStack {
            SaveLabel(builds: interfaceReader)
            SaveLabel(builds: documentReader).environment(document)
        }
        .environment(interface)
    }
}

@MainActor
final class LocalizationTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
    }

    override func tearDown() async throws {
        HostBoundary.setUserLocale(HostUserLocale(
            language: nil, timeZone: nil, uses24HourClock: false, firstDayOfWeek: .sunday,
            isMetric: true, writingDirection: .leftToRight))
        Renderer.shared.clearInvalidation()
    }

    private var changed: Set<ObjectIdentifier> { Renderer.shared.pendingChanges }

    private func system(_ name: String, languages: [String] = []) {
        let tag = LanguageTag(name)
        HostBoundary.setUserLocale(HostUserLocale(
            language: tag, timeZone: "Europe/Warsaw",
            uses24HourClock: true, firstDayOfWeek: .monday, isMetric: true, writingDirection: .leftToRight,
            languages: languages.map { LanguageTag($0) }))
    }

    // MARK: - Which language

    func testWithNothingSaidTheCatalogsDefaultSpeaks() {
        XCTAssertEqual(Localization(TestCatalog.self).resolvedLanguage, .english)
    }

    func testTheSystemsLanguageSpeaksWhereTheCatalogHasIt() {
        system("pl-PL")

        XCTAssertEqual(Localization(TestCatalog.self).resolvedLanguage, .polish)
    }

    func testTheFirstOfTheUsersLanguagesTheCatalogHasSpeaks() {
        system("de-CH", languages: ["de-CH", "pl-PL", "en-US"])

        XCTAssertEqual(Localization(TestCatalog.self).resolvedLanguage, .polish)
    }

    func testNoneOfTheUsersLanguagesFallsBackToTheDefault() {
        system("de-CH", languages: ["de-CH", "fr-CH"])

        XCTAssertEqual(Localization(TestCatalog.self).resolvedLanguage, .english)
    }

    func testAFixedLanguageWinsOverTheSystems() {
        system("pl-PL")
        let localization = Localization(TestCatalog.self, language: .english)

        XCTAssertEqual(localization.resolvedLanguage, .english)
    }

    func testAScriptTellsTwoVariantsOfOneLanguageApart() {
        system("sr-Latn-RS", languages: ["sr-Latn-RS"])
        XCTAssertEqual(Localization(SerbianCatalog.self).resolvedLanguage, .latin)

        system("sr-RS", languages: ["sr-RS"])
        XCTAssertEqual(Localization(SerbianCatalog.self).resolvedLanguage, .cyrillic, "Serbian is Cyrillic unless said")
    }

    // MARK: - Reading a part

    func testAPartComesInTheLanguageOfTheLocalizationAbove() {
        let renders = Renders()
        let localization = Localization(TestCatalog.self, language: .polish)

        let patch = renders.render(stack(
            [Provider(builds: Builds(), reader: Builds(), localization: localization).node], id: "root"))

        XCTAssertEqual(patch.child(.numbered(1))?.child(.numbered(2))?.properties["text"], .string("Zapisz"))
    }

    func testAChangeOfLanguageRebuildsTheReaderAndNotTheProvider() {
        let renders = Renders()
        let owner = Builds(), reader = Builds()
        let localization = Localization(TestCatalog.self)
        renders.render(stack([Provider(builds: owner, reader: reader, localization: localization).node], id: "root"))

        localization.language = .polish
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(owner.count, 1, "the provider passes a reference and reads nothing of it")
        XCTAssertEqual(reader.count, 2)
        XCTAssertEqual(patch.child(.numbered(1))?.child(.numbered(2))?.properties["text"], .string("Zapisz"))
    }

    func testTheSystemsChangeReachesTheReader() {
        let renders = Renders()
        let localization = Localization(TestCatalog.self)
        renders.render(stack(
            [Provider(builds: Builds(), reader: Builds(), localization: localization).node], id: "root"))

        system("pl-PL")
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(patch.child(.numbered(1))?.child(.numbered(2))?.properties["text"], .string("Zapisz"))
    }

    func testADocumentKeepsItsOwnLanguage() {
        let renders = Renders()
        let interfaceReader = Builds(), documentReader = Builds()
        let interface = Localization(TestCatalog.self)
        let document = Localization(TestCatalog.self, language: .polish)
        let view = InterfaceAndDocument(
            interfaceReader: interfaceReader, documentReader: documentReader, interface: interface,
            document: document)
        let first = renders.render(stack([view.node], id: "root"))
        XCTAssertEqual(first.child(.numbered(1))?.child(.numbered(2))?.properties["text"], .string("Save"))
        XCTAssertEqual(first.child(.numbered(1))?.child(.numbered(3))?.properties["text"], .string("Zapisz"))

        interface.language = .polish
        renders.revisit(changed: changed)
        Renderer.shared.clearInvalidation()
        interface.language = .english
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(interfaceReader.count, 3)
        XCTAssertEqual(documentReader.count, 1, "the document reads its own localization")
        XCTAssertEqual(patch.child(.numbered(1))?.child(.numbered(2))?.properties["text"], .string("Save"))
    }

    // MARK: - The language a branch is written in

    /// The element a localization is given on - a composed view's root - says the language in use, and says it again
    /// as it changes: that element is described again, the provider rebuilding nothing.
    func testTheElementALocalizationIsGivenOnSaysItsLanguage() {
        let renders = Renders()
        let owner = Builds(), reader = Builds()
        let localization = Localization(TestCatalog.self)
        let first = renders.render(stack([Provider(builds: owner, reader: reader, localization: localization).node], id: "root"))
        XCTAssertEqual(first.child(.numbered(1))?.child(.numbered(2))?.properties["language"], .name("en"))

        localization.language = .polish
        let patch = renders.revisit(changed: changed)

        XCTAssertEqual(owner.count, 1, "the provider reads nothing of it")
        XCTAssertEqual(patch.child(.numbered(1))?.child(.numbered(2))?.properties["language"], .name("pl"))
    }

    /// A document with a localization of its own says its own language under the interface's.
    func testADocumentSaysItsOwnLanguage() {
        let renders = Renders()
        let view = InterfaceAndDocument(
            interfaceReader: Builds(), documentReader: Builds(), interface: Localization(TestCatalog.self),
            document: Localization(TestCatalog.self, language: .polish))
        let first = renders.render(stack([view.node], id: "root"))

        XCTAssertEqual(first.child(.numbered(1))?.properties["language"], .name("en"))
        XCTAssertNil(first.child(.numbered(1))?.child(.numbered(2))?.properties["language"], "the interface's, held from above")
        XCTAssertEqual(first.child(.numbered(1))?.child(.numbered(3))?.properties["language"], .name("pl"))
    }

    // MARK: - A fragment in another language

    func testSpeakingIsOneObjectPerLanguage() {
        let localization = Localization(TestCatalog.self)

        XCTAssertTrue(localization.speaking(.polish) === localization.speaking(.polish))
        XCTAssertFalse(localization.speaking(.polish) === localization.speaking(.english))
        XCTAssertEqual(localization.speaking(.polish).resolvedLanguage, .polish)
    }

    func testAFragmentsFormatsFollowItsBase() {
        let localization = Localization(TestCatalog.self, formatLocale: "pl-PL")
        let english = localization.speaking(.english)

        XCTAssertEqual(english.number(12_345), "12\u{A0}345")
        localization.formatLocale = "en-US"
        XCTAssertEqual(english.number(12_345), "12,345")
    }

    /// A fragment's own choice of formats and zone holds over its base's, and nil gives it back to the base's.
    func testAFragmentsOwnChoiceHoldsUntilItIsTakenBack() {
        system("pl-PL")
        let localization = Localization(TestCatalog.self, formatLocale: "pl-PL", timeZone: "Europe/Paris")
        let english = localization.speaking(.english)

        english.formatLocale = "en-US"
        english.timeZone = "America/New_York"
        XCTAssertEqual(english.number(12_345), "12,345")
        XCTAssertEqual(english.resolvedTimeZone, "America/New_York")

        english.formatLocale = nil
        english.timeZone = nil
        XCTAssertEqual(english.number(12_345), "12\u{A0}345")
        XCTAssertEqual(english.resolvedTimeZone, "Europe/Paris")
    }

    /// Each choice is a state a picker takes by its binding: a choice made through it is the one in use, and nil
    /// gives it back to the system.
    func testAChoiceMadeThroughItsBindingHolds() {
        system("pl-PL")
        let localization = Localization(TestCatalog.self)

        localization.$language.wrappedValue = .english
        localization.$formatLocale.wrappedValue = "en-US"
        localization.$timeZone.wrappedValue = "Asia/Tokyo"
        XCTAssertEqual(localization.resolvedLanguage, .english)
        XCTAssertEqual(localization.number(12_345), "12,345")
        XCTAssertEqual(localization.resolvedTimeZone, "Asia/Tokyo")

        localization.$language.wrappedValue = nil
        localization.$formatLocale.wrappedValue = nil
        localization.$timeZone.wrappedValue = nil
        XCTAssertEqual(localization.resolvedLanguage, .polish)
        XCTAssertEqual(localization.number(12_345), "12\u{A0}345")
        XCTAssertEqual(localization.resolvedTimeZone, "Europe/Warsaw")
    }

    // MARK: - Messages

    func testAMessageIsSaidInTheResolvedLanguage() {
        let english = Localization(TestCatalog.self, language: .english, formatLocale: "en-US")
        let polish = Localization(TestCatalog.self, language: .polish, formatLocale: "pl-PL")

        XCTAssertEqual(english.text(TestWords.english.files, 22), "22 files")
        XCTAssertEqual(english.text(TestWords.english.files, 1), "1 file")
        XCTAssertEqual(polish.text(TestWords.polish.files, 22), "22 pliki")
        XCTAssertEqual(polish.text(TestWords.polish.files, 12_345), "12\u{A0}345 plików")
    }
}
