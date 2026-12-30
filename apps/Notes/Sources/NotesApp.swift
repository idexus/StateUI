// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUI

/// A notebook shared by every window. Each window chooses which note to open.
public struct NotesApp: Application {
    @State private var notebook: Notebook?

    /// Opens the example's own folder in the user's application data.
    public init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        self.init(notebook: support.map { folder in
            let url = folder.appendingPathComponent("com.example.firstday.notes/Notes")
            return Notebook(folder: NoteFolder(url: url))
        })
    }

    init(notebook: Notebook?) {
        _notebook = State(wrappedValue: notebook)
    }

    /// The list and the editor for each window.
    public var body: some Scene {
        WindowGroup {
            if let notebook {
                MainPage(notebook: notebook)
            } else {
                Text("Notes cannot find the application data folder.")
            }
        }
    }
}
