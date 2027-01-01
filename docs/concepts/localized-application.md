# An application in two languages

Build a file list in English and Polish. The person using the app can
read the interface in English and prepare a report in Polish. You can
change either language without losing the search query.

| To follow the example | Look for |
| --- | --- |
| Share a language across the window | `FilesRoot` provides one `Localization` in the environment. |
| Let the user switch languages | `LanguageSettings` edits that object's `$language`. |
| Keep the report independent | `ReportPage` supplies a second `Localization` to `ReportView`. |
| Check the result | [Try a search, switch languages and test the plural forms](#see-that-it-works). |

## Organize the files

Each feature keeps its [localized resources](localization.md#the-catalog-and-its-parts)
beside its views, with a file for each language.

```text
Files/
  FilesApp.swift
  AppLanguage.swift         the languages, and the catalog
  TextMetrics.swift
  FileItem.swift
  Files/
    FilesResources.swift    the part, and its switch over the languages
    FilesEnglish.swift
    FilesPolish.swift
    FilesRoot.swift
    FilesPage.swift
  Settings/
    SettingsResources.swift
    SettingsEnglish.swift
    SettingsPolish.swift
    LanguageSettings.swift
  Report/
    ReportResources.swift
    ReportEnglish.swift
    ReportPolish.swift
    ReportPage.swift
    ReportView.swift
```

## Build the app

The listing works in one Swift file with `import StateUI`. If you split
it at the filename comments, include that import in each file.
Use `FilesApp` as the application's entry in your project.

```swift
// FilesApp.swift

struct FilesApp: Application {
    var body: some Scene {
        WindowGroup { FilesRoot() }
    }
}

// AppLanguage.swift

/// The languages Files speaks, in its interface and in its documents.
enum AppLanguage: LanguageTag, CaseIterable {
    case english = "en"
    case polish = "pl"

    /// The language's own name, the same in every language.
    var ownName: String {
        switch self {
        case .english: "English"
        case .polish: "Polski"
        }
    }
}

/// Files' languages, and the one it falls back to.
enum AppCatalog: LanguageCatalog {
    static let defaultLanguage = AppLanguage.english
}

// TextMetrics.swift

/// A base typeface; the user's text size still scales it.
struct TextMetrics {
    let size: Double
    let lineHeight: Double
}

// FileItem.swift

/// A file the folder holds: data, so it reads the same in every language.
struct FileItem: Hashable {
    let name: String
    let modified: LocalDate
}

// Files/FilesResources.swift

/// What the file list shows.
struct FilesResources: LocalizedResources {
    typealias Catalog = AppCatalog

    let title: String
    let searchPlaceholder: String
    let fileCount: Message<Int>
    let showReport: String
    let reportLanguage: String
    let heading: TextMetrics
    let emptyState: ImageSource

    static func resources(for language: AppLanguage) -> FilesResources {
        switch language {
        case .english: .english
        case .polish: .polish
        }
    }
}

// Files/FilesEnglish.swift

extension FilesResources {
    static let english = FilesResources(
        title: "Files",
        searchPlaceholder: "Search files",
        fileCount: Message { count, context in
            let number = context.number(count)
            return context.plural(count, one: "\(number) file", other: "\(number) files")
        },
        showReport: "Folder report",
        reportLanguage: "Report language",
        heading: TextMetrics(size: 24, lineHeight: 1.15),
        emptyState: .search)
}

// Files/FilesPolish.swift

extension FilesResources {
    static let polish = FilesResources(
        title: "Pliki",
        searchPlaceholder: "Szukaj plików",
        fileCount: Message { count, context in
            let number = context.number(count)
            return context.plural(
                count,
                one: "\(number) plik",
                few: "\(number) pliki",
                many: "\(number) plików",
                other: "\(number) pliku")
        },
        showReport: "Raport folderu",
        reportLanguage: "Język raportu",
        heading: TextMetrics(size: 24, lineHeight: 1.15),
        emptyState: .search)
}

// Files/FilesRoot.swift

/// The window's view: it owns the interface's localization and gives it to the page.
struct FilesRoot: View {
    @State private var localization = Localization(AppCatalog.self)

    var body: some View {
        FilesPage()
            .environment(localization)
    }
}

// Files/FilesPage.swift

struct FilesPage: View {
    @Environment private var res: FilesResources
    @Environment private var localization: Localization<AppCatalog>
    @State private var query = ""
    @State private var showsReport = false
    private let files = [
        FileItem(name: "Plan.pdf", modified: LocalDate(year: 2026, month: 9, day: 30)),
        FileItem(name: "Budżet.xlsx", modified: LocalDate(year: 2026, month: 10, day: 2)),
        FileItem(name: "Notes.txt", modified: LocalDate(year: 2026, month: 10, day: 9)),
    ]

    var body: some View {
        ScrollView {
            VStack {
                Text(res.title)
                    .font(.size(res.heading.size))
                    .lineHeight(res.heading.lineHeight)

                SearchField($query)
                    .placeholder(res.searchPlaceholder)

                Text(localization.text(res.fileCount, shown.count))
                ForEach(shown, id: \.self) { file in Text(file.name) }

                if shown.isEmpty {
                    Image(res.emptyState)
                        .accessibilityPresence(.hidden)
                }

                Button(res.showReport) { showsReport.toggle() }

                if showsReport {
                    ReportPage(files: files)
                }

                LanguageSettings()
            }
            .spacing(12)
        }
        .pageTitle(res.title)
    }

    private var shown: [FileItem] {
        query.isEmpty ? files : files.filter { $0.name.lowercased().contains(query.lowercased()) }
    }
}

// Settings/SettingsResources.swift

/// What the language setting shows.
struct SettingsResources: LocalizedResources {
    typealias Catalog = AppCatalog

    let interfaceLanguage: String
    let sameAsSystem: String

    static func resources(for language: AppLanguage) -> SettingsResources {
        switch language {
        case .english: .english
        case .polish: .polish
        }
    }
}

// Settings/SettingsEnglish.swift

extension SettingsResources {
    static let english = SettingsResources(interfaceLanguage: "Interface language", sameAsSystem: "Same as system")
}

// Settings/SettingsPolish.swift

extension SettingsResources {
    static let polish = SettingsResources(interfaceLanguage: "Język interfejsu", sameAsSystem: "Jak w systemie")
}

// Settings/LanguageSettings.swift

/// The interface's language: the system's, or one Files speaks. A language's name is its own, in every language.
struct LanguageSettings: View {
    @Environment private var res: SettingsResources
    @Environment private var localization: Localization<AppCatalog>

    var body: some View {
        VStack {
            Text(res.interfaceLanguage)
            Picker([nil] + AppLanguage.allCases.map(Optional.some), selection: localization.$language) { language in
                language?.ownName ?? res.sameAsSystem
            }
        }
    }
}

// Report/ReportResources.swift

/// What the folder report says: the document's own words.
struct ReportResources: LocalizedResources {
    typealias Catalog = AppCatalog

    let heading: String
    let prepared: Message<LocalDate>
    let fileCount: Message<Int>
    let modifiedColumn: String
    let footer: String

    static func resources(for language: AppLanguage) -> ReportResources {
        switch language {
        case .english: .english
        case .polish: .polish
        }
    }
}

// Report/ReportEnglish.swift

extension ReportResources {
    static let english = ReportResources(
        heading: "Folder report",
        prepared: Message { day, context in
            "Prepared on \(context.date(day, format: .long))"
        },
        fileCount: Message { count, context in
            let number = context.number(count)
            return context.plural(
                count, one: "The folder holds \(number) file.", other: "The folder holds \(number) files.")
        },
        modifiedColumn: "Modified",
        footer: "Generated by Files")
}

// Report/ReportPolish.swift

extension ReportResources {
    static let polish = ReportResources(
        heading: "Raport folderu",
        prepared: Message { day, context in
            "Sporządzono \(context.date(day, format: .long))"
        },
        fileCount: Message { count, context in
            let number = context.number(count)
            return context.plural(
                count,
                one: "Folder zawiera \(number) plik.",
                few: "Folder zawiera \(number) pliki.",
                many: "Folder zawiera \(number) plików.",
                other: "Folder zawiera \(number) pliku.")
        },
        modifiedColumn: "Zmieniono",
        footer: "Wygenerowano w aplikacji Pliki")
}

// Report/ReportPage.swift

/// The report's page: its buttons speak the interface's language, the document its own.
struct ReportPage: View {
    @Environment private var res: FilesResources
    @State private var report = Localization(AppCatalog.self, language: .polish, formatLocale: "pl-PL")
    let files: [FileItem]

    var body: some View {
        VStack {
            Text(res.reportLanguage)
            HStack {
                Button("English") {
                    report.language = .english
                    report.formatLocale = "en-US"
                }
                Button("Polski") {
                    report.language = .polish
                    report.formatLocale = "pl-PL"
                }
            }

            ReportView(files: files, prepared: LocalDate(year: 2026, month: 10, day: 11))
                .environment(report)

            Grid {
                ReportView(files: files, prepared: LocalDate(year: 2026, month: 10, day: 11))
                    .environment(report.speaking(.english))
                ReportView(files: files, prepared: LocalDate(year: 2026, month: 10, day: 11))
                    .environment(report.speaking(.polish))
                    .gridColumn(1)
            }
            .columns(.fill, .fill)
        }
    }
}

// Report/ReportView.swift

/// The document: every word and every date in it follows the nearest localization - the report's.
struct ReportView: View {
    @Environment private var res: ReportResources
    @Environment private var localization: Localization<AppCatalog>
    let files: [FileItem]
    let prepared: LocalDate

    var body: some View {
        VStack {
            Text(res.heading)
            Text(localization.text(res.prepared, prepared))
            Text(localization.text(res.fileCount, files.count))
            Text(res.modifiedColumn)
            ForEach(files) { file in
                HStack {
                    Text(file.name)
                    Text(localization.date(file.modified, format: .medium))
                }
            }
            Text(res.footer)
        }
        .spacing(6)
    }
}
```

## See that it works

Open the report before filtering the list. Choose the interface language
in the settings at the bottom and the report language above the report.
The first report follows the buttons. The two previews below it always
show English and Polish side by side.

| Interface | Report | The interface says | The report says |
| --- | --- | --- | --- |
| English | Polish | Files · 3 files · Report language | Raport folderu · Sporządzono 11 października 2026 · Folder zawiera 3 pliki. · 30 wrz 2026 |
| Polish | English | Pliki · 3 pliki · Język raportu | Folder report · Prepared on October 11, 2026 · The folder holds 3 files. · Sep 30, 2026 |

Search for `Bud`. Only `Budżet.xlsx` remains in the list. The report
still counts all three files because `ReportPage` receives `files`, while
the list uses `shown`. Switch the interface language again. The query,
file name and report language stay the same.

To check plural forms without opening a window, add this test to your
application's test target.

```swift
import StateUI
import XCTest

enum Speaks: LanguageTag, CaseIterable {
    case english = "en", polish = "pl"
}

enum Catalog: LanguageCatalog {
    static let defaultLanguage = Speaks.english
}

final class FilesWordsTests: XCTestCase {
    @MainActor func testPolishCounts() {
        let count = Message<Int> { count, context in
            context.plural(count, one: "\(count) plik", few: "\(count) pliki", many: "\(count) plików", other: "\(count) pliku")
        }
        let polish = Localization(Catalog.self, language: .polish)
        XCTAssertEqual([1, 2, 5, 12, 22, 112].map { polish.text(count, $0) },
                       ["1 plik", "2 pliki", "5 plików", "12 plików", "22 pliki", "112 plików"])
    }
}
```

What each piece may hold, and what the compiler refuses:
[the catalog and its parts](localization.md#the-catalog-and-its-parts). A third
language: [adding a language](localization.md#adding-a-language).
