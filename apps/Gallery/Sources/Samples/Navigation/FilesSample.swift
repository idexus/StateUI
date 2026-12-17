import StateUI

/// Files the user opens and saves in the platform's own dialogs, and what the system launches.
struct FilesSample: SampleContent, ExampleContent {
    // listing: FilesSample
    @Environment(\.window) private var window
    @Environment(\.application) private var application
    @State private var words = "Words to keep"
    @State private var saved: ChosenFile?
    @State private var answer = "nothing opened or saved yet"
    @State private var dropping = false
    // listing: end

    static let id = "files"
    static let title = "Files"
    static let summary = "A file opened or dropped and read, words saved, and a file or an address launched."

    // listing: FilesSample
    var body: some View {
        VStack {
            TextEditor($words)
                .height(96)

            // The contents go first; nil is a cancel.
            Button("Save…", policy: .ignoreWhileRunning) {
                let text = FileType("Text", extensions: ["txt"])
                saved = try await window.saveFile(Array(words.utf8), name: "Note", types: [text])
                answer = saved.map { "saved as \($0.name)" } ?? "cancelled"
            }

            Button("Update saved file", policy: .ignoreWhileRunning, action: updateSavedFile)
                .isEnabled(saved != nil)

            // No file longer than 1 KB is read whole: one byte past it says it is longer.
            Button("Open…", policy: .ignoreWhileRunning) {
                let text = FileType("Text", extensions: ["txt", "md"])
                guard let file = try await window.openFile(types: [text]) else {
                    return answer = "cancelled"
                }
                let start = try await file.read(atMost: 1025)
                guard start.count <= 1024 else { return answer = "\(file.name) is longer than 1 KB" }
                words = String(decoding: start, as: UTF8.self)
                answer = "opened \(file.name)"
            }

            // The system opens it in the application it gives its kind.
            Button("Launch the saved file", policy: .ignoreWhileRunning) { if let saved { try await saved.launch() } }
                .isEnabled(saved != nil)

            Button("Launch swift.org", policy: .ignoreWhileRunning) { try await application.launch("https://www.swift.org") }

            // A text file dragged from the system onto it is read into the editor.
            ZStack {
                Text(dropping ? "let go to read it" : "Drop a text file here")
                    .font(.size(15))
                    .textAlignment(horizontal: .center)
                    .padding(20)
            }
            .stroke(dropping ? Palette.accent : Palette.outline)
            .lineWidth(dropping ? 2 : 1)
            .shape(.roundedRectangle(10))
            .onDragEntered { dropping = true }
            .onDragExited { dropping = false }
            .onDropped(files: [FileType("Text", extensions: ["txt", "md"])], policy: .waitForPrevious) { files in
                dropping = false
                let start = try await files[0].read(atMost: 1025)
                guard start.count <= 1024 else { return answer = "\(files[0].name) is longer than 1 KB" }
                words = String(decoding: start, as: UTF8.self)
                answer = "dropped \(files[0].name)"
            }

            Text(answer)
                .font(.size(17))
                .textAlignment(horizontal: .center)
        }
        .spacing(12)
    }

    // The words written now go to the file saved before; a later edit stays unsaved.
    private func updateSavedFile() async throws {
        guard let target = saved else { return }
        let snapshot = words
        do {
            try await target.replaceContents(Array(snapshot.utf8))
            guard saved == target else { return }
            answer = words == snapshot ? "Saved" : "Newer edits are still unsaved"
        } catch DocumentWriteError.outcomeUnknown {
            answer = "Check the file before trying again"
        } catch {
            answer = "Use Save… to choose a destination"
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("A dialog or a drop answers a file whose name the application reads; where it stands is the "
            + "platform's own, so the host reads it and launches it. A file of 1 KB at most is read: "
            + "`read(atMost:)` takes one byte more and stops, so a longer one is never read whole.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
