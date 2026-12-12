import StateUI

enum StudioLanguage: LanguageTag, CaseIterable {
    case english = "en"
    case polish = "pl"
}

enum StudioCatalog: LanguageCatalog {
    static let defaultLanguage = StudioLanguage.english
}

enum StudioWord: String {
    case panels = "Panels", tabs = "Tabs", panel = "Panel", menu = "Panel menu"
    case leftPanel = "Left panel", rightPanel = "Right panel", bottomPanel = "Bottom panel", editors = "Editors"
    case keep = "Keep layout", restoreLayout = "Restore layout", reset = "Reset sizes"
    case save = "Save", saveAll = "Save all", revert = "Revert to saved", lock = "Lock"
    case beside = "Open beside", preview = "Open preview", source = "Open source", addTasks = "Add Tasks", help = "Help"
    case restore = "Restore", maximize = "Maximize", right = "Split right", down = "Split down"
    case moveTab = "Move tab to", movePanel = "Move panel to", separately = "Open separately", panelSeparately = "Open panel separately"
    case closeTab = "Close tab", closePanel = "Close panel", discard = "Close Without Saving"
    case saved = "Saved", dirty = "Unsaved changes", locked = "Read-only", previewStatus = "Read-only preview"
    case tool = "Tool panel", empty = "Empty panel", openReadme = "Open README.md", openFiles = "Open Files"
    case files = "Files", search = "Search", calendar = "Calendar", clock = "Clock", tasks = "Tasks", alerts = "Alerts"

    var polish: String {
        switch self {
        case .panels: "Panele"
        case .tabs: "Karty"
        case .panel: "Panel"
        case .menu: "Menu panelu"
        case .leftPanel: "Lewy panel"
        case .rightPanel: "Prawy panel"
        case .bottomPanel: "Dolny panel"
        case .editors: "Edytory"
        case .keep: "Zapamiętaj układ"
        case .restoreLayout: "Odtwórz układ"
        case .reset: "Przywróć rozmiary"
        case .save: "Zapisz"
        case .saveAll: "Zapisz wszystko"
        case .revert: "Wróć do zapisanej wersji"
        case .lock: "Zablokuj"
        case .beside: "Otwórz obok"
        case .preview: "Otwórz podgląd"
        case .source: "Otwórz źródło"
        case .addTasks: "Dodaj zadania"
        case .help: "Pomoc"
        case .restore: "Przywróć"
        case .maximize: "Powiększ"
        case .right: "Podziel w prawo"
        case .down: "Podziel w dół"
        case .moveTab: "Przenieś kartę do"
        case .movePanel: "Przenieś panel do"
        case .separately: "Otwórz osobno"
        case .panelSeparately: "Otwórz panel osobno"
        case .closeTab: "Zamknij kartę"
        case .closePanel: "Zamknij panel"
        case .discard: "Zamknij bez zapisywania"
        case .saved: "Zapisano"
        case .dirty: "Niezapisane zmiany"
        case .locked: "Tylko do odczytu"
        case .previewStatus: "Podgląd tylko do odczytu"
        case .tool: "Panel narzędzi"
        case .empty: "Pusty panel"
        case .openReadme: "Otwórz README.md"
        case .openFiles: "Otwórz pliki"
        case .files: "Pliki"
        case .search: "Szukaj"
        case .calendar: "Kalendarz"
        case .clock: "Zegar"
        case .tasks: "Zadania"
        case .alerts: "Powiadomienia"
        }
    }
}

extension DeskSession {
    func word(_ key: StudioWord) -> String {
        localization.resolvedLanguage == .polish ? key.polish : key.rawValue
    }

    func title(_ item: DeskItem) -> String {
        switch item {
        case .source(let file): file.title
        case .preview(let file): file.title + (localization.resolvedLanguage == .polish ? " · podgląd" : " preview")
        case .tool(let tool): word(StudioWord(rawValue: tool.rawValue)!)
        }
    }

    func title(_ region: DeskRegion?) -> String {
        let key: StudioWord = switch region {
        case .left: .leftPanel
        case .right: .rightPanel
        case .bottom: .bottomPanel
        case .editors: .editors
        case nil: .panel
        }
        return word(key)
    }
}
