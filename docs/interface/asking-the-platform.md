# Asking the platform

Ask the current window to present a dialog, file picker or share sheet.
Use the application for services shared across windows, such as the
clipboard and network requests.

| You want to | Write |
| --- | --- |
| ask yes or no, tell something, ask for words, offer a few actions | [`window.confirm`, `alert`, `prompt`, `chooseAction`](#dialogs) |
| open a file, save one | [`window.openFile`, `openFiles`, `saveFile`](#files-and-links) |
| save back into the file opened | [`file.replaceContents`](#update-a-selected-document) |
| open an address, a mail, a call | [`application.launch`](#files-and-links), or a [Link](../controls/Link.md) |
| copy and paste | [`application.clipboard`](#the-clipboard) |
| share | [`window.share`](#sharing) |
| fetch from a server | [`application.send`](#requests-to-a-server) |

Await the result inside the action that needs it. On a button, choose
[what a second press does](concurrency.md#when-the-event-comes-again).
For a form with its own controls and state, present a [Sheet](../controls/Sheet.md)
or [Popover](../controls/Popover.md).

## Dialogs

Use `window.confirm` for a yes-or-no decision. The handler waits for
the answer, so you don't need a second state to track the open dialog.

```swift
struct DraftPage: View {
    @Environment(\.window) private var window
    @State private var drafts = ["Plans"]

    var body: some View {
        VStack {
            Text(drafts.first ?? "No drafts")
            Button("Delete", policy: .ignoreWhileRunning, action: removeDraft)
                .isEnabled(!drafts.isEmpty)
        }
    }

    private func removeDraft() async throws {
        let confirmed = try await window.confirm(
            "Delete draft?",
            message: "This cannot be undone",
            accept: "Delete",
            cancel: "Keep")
        if confirmed { drafts.removeAll() }
    }
}
```

Press **Delete** and choose **Keep**. The page still shows **Plans**.
Confirm the deletion instead and the page shows **No drafts** with the
button disabled.

StateUI also provides a one-button `alert`, a `chooseAction` that returns the
action chosen - one of the values it offers, or `nil` for its cancel - and a
prompt that returns typed text or `nil` on cancellation. An accepted empty
prompt is `""`, distinct from cancellation. Every question takes the same
words: a title, a `message` under it where one is given, and its buttons'
captions. A caption left unnamed says the system's own word, in the user's
language - "OK", "Cancel" - and a button that does something reads best named
for what it does, as `accept: "Delete"` above:

```swift
enum Share: CaseIterable {
    case mail, messages, delete

    var title: String {
        switch self {
        case .mail: "Mail"
        case .messages: "Messages"
        case .delete: "Delete"
        }
    }
}

@Environment(\.window) private var window
@State private var drafts = ["Plans"]

let choice = try await window.chooseAction(
    "Share via", among: Share.allCases, caption: \.title, destructive: .delete)
if choice == .delete { drafts.removeAll() }
```

An `alert` only tells, and a `prompt` answers the words typed:

```swift
struct RenameDraft: View {
    @Environment(\.window) private var window
    @State private var name = "Draft"

    var body: some View {
        Button("Rename", policy: .ignoreWhileRunning, action: rename)
    }

    private func rename() async throws {
        guard let typed = try await window.prompt("Rename", placeholder: "Name", initialValue: name) else { return }
        if typed.isEmpty {
            try await window.alert("A name is needed")
        } else {
            name = typed
        }
    }
}
```

A prompt opens with the words of `initialValue:`, or shows `placeholder:` while
it is empty. `maximumLength:` limits the characters, `inputPurpose:` asks for the
fitting keyboard. Check the answer yourself: the user may still paste anything.

The host presents a dialog over the window that asked, on the page it shows,
including the top modal page; a view outside every window asks in the window
the user is in. Dialogs show one at a time, in the order asked; one asked while
another is up waits until that one is answered, and one whose window closed
meanwhile is answered as if the user dismissed it.

## Files and links

The dialogs that open and save files are dialogs too, a window's and awaited the
same way; launching an address is the application's:

```swift
struct ReportPage: View {
    @Environment(\.window) private var window
    @Environment(\.application) private var application
    @State private var report = "<h1>Report</h1>"
    @State private var opened = ""

    var body: some View {
        VStack {
            Button("Save report…", policy: .ignoreWhileRunning) {
                let page = FileType("HTML page", extensions: ["html"])
                let saved = try await window.saveFile(
                    Array(report.utf8), name: "Report", types: [page])
                if let saved { try await saved.launch() }
            }
            Button("Open…", policy: .ignoreWhileRunning) {
                guard let file = try await window.openFile() else { return }
                opened = String(decoding: try await file.read(), as: UTF8.self)
            }
            Button("Help", policy: .ignoreWhileRunning) {
                try await application.launch("https://www.swift.org")
            }
        }
    }
}
```

`window.openFile` answers the `ChosenFile` the user picked, or `nil` on
cancellation; `window.openFiles` answers as many as they pick, none on
cancellation. A `FileType` gives a kind of file its caption and extensions;
the dialog that opens shows only those kinds, the one that saves offers them
with the first chosen. No kind means any file.

`window.saveFile` takes the contents first and writes them where the user
says, answering the file saved or `nil`. Its name gains the first kind's
extension where it ends in none of theirs. A browser with no save dialog
downloads the file instead, and the call answers it at once.

A `ChosenFile` shows only its `name`. Where it is belongs to the platform -
a path, a document's address, a browser's file - so the application reads it
with `read()` and hands it to the system with `launch()`, which opens it in
the application the system gives its kind. `application.launch` does the same for an
address. Both answer whether an application took it. A chosen file stays good
while the application runs.

`read(atMost:)` reads no more than so many bytes from the file's start, so a
file longer than the application takes is never read whole - one byte past
the limit is enough to tell it is too long:

```swift
struct NotePage: View {
    @Environment(\.window) private var window
    @State private var note = ""

    var body: some View {
        Button("Open a note…", policy: .ignoreWhileRunning) {
            guard let file = try await window.openFile() else { return }
            let start = try await file.read(atMost: 1025)
            note = start.count > 1024
                ? "\(file.name) is longer than 1 KB"
                : String(decoding: start, as: UTF8.self)
        }
    }
}
```

### Update a selected document

`ChosenFile.replaceContents(_:)` asks the provider to replace the bytes of a
file chosen in this session. Keep the document ID, edit revision and bytes
together when you start. Only mark that revision saved. Ignore a late result
after switching or closing the document. For a new destination, use
`window.saveFile(_:name:types:)`. A browser download exports a copy.

```swift
import StateUI

struct Draft: View {
    @State private var document: ChosenFile?
    @State private var text = ""
    @State private var revision = 0
    @State private var savedRevision: Int?
    @State private var writing = Gate(.ignoreWhileRunning)
    @Environment(\.window) private var window

    var body: some View {
        VStack {
            TextEditor($text).onTextChanged { _ in revision += 1 }
            Button("Save as", policy: .through(writing), action: saveAs)
                .isEnabled(!writing.isBusy)
            Button("Save", policy: .through(writing), action: save)
                .isEnabled(!writing.isBusy && document != nil && revision != savedRevision)
        }
    }

    private func saveAs() async throws {
        let edit = revision
        if let file = try await window.saveFile(Array(text.utf8), name: "Draft.txt") {
            document = file
            savedRevision = edit
        }
    }

    private func save() async throws {
        guard let file = document else { return }
        let edit = revision
        do {
            try await file.replaceContents(Array(text.utf8))
        } catch DocumentWriteError.unsupported {
            // The provider only exports: the next save chooses a destination.
            if document == file { document = nil }
            return
        }
        try Task.checkCancellation()
        if document == file { savedRevision = edit }
    }
}
```

`DocumentWriteError` distinguishes read-only access (`readOnly`), lost
access (`accessLost`), export-only destinations (`unsupported`), a concurrent
write to the same address (`conflict`) and failure before writing (`failed`).
When the provider cannot confirm the result (`outcomeUnknown`), verify the
destination before retrying. A browser only exports: there `replaceContents`
throws `unsupported` for every file, and the example lets the next save choose
a destination.

The `conflict` check covers `replaceContents` calls in the current session: a
write whose caller stopped waiting - its window closed - still runs to the
provider's answer, and the file takes no other `replaceContents` until then. A
save dialog's write is not checked against them, so both buttons of the example
pass through one [`Gate`](concurrency.md#one-gate-for-several), whose
`isBusy` dims them too: a Boolean of your own dims them, and stops no press
already on its way. Nothing detects edits made by another
application. A file chosen in an earlier run of the application is not held:
its write fails with `accessLost` until the user chooses it again.

## The clipboard

The system's clipboard is the application's `clipboard`, a `Clipboard`: `write(_:)` puts
words on it in place of what it held, and `read()` reads the words it holds,
`nil` where it holds none.

```swift
struct LinkRow: View {
    @Environment(\.application) private var application
    let link: String

    var body: some View {
        HStack {
            Text(link)
            Button("Copy", policy: .ignoreWhileRunning) {
                try await application.clipboard.write(link)
            }
        }
    }
}
```

Await the write before showing a success message. A refused write throws.
A platform may ask the user before the application reads what another
application put there - iOS and a browser do. A browser's read throws where
the user refuses, and a page served over plain http has no clipboard. Android
lets only the window in focus read it: a read from elsewhere throws.

## Sharing

A window offers what the user shares to the platform's share sheet:
`share(text:)`, `share(address:)`, or both together with `share(text:address:)`. The
call returns a `ShareResult`. Use `.completed` for a completed activity and
`.targetSelected` when only the choice of a target is known. A reported
cancellation is `.cancelled`. A window that closes without a result gives
`.unconfirmed`. None of these confirms delivery to a recipient. An error
from the service throws. Try choosing a target and dismissing the sheet in
Gallery's Share example to see what your platform confirms.

```swift
struct TalkPage: View {
    @Environment(\.window) private var window
    let talk = "https://www.swift.org"

    var body: some View {
        Button("Share the talk", policy: .ignoreWhileRunning) {
            try await window.share(text: "The talk I mentioned", address: talk)
        }
    }
}
```

GNOME offers an application no share sheet, and a browser may have none:
there the call throws with that reason.

## Requests to a server

`application.send` sends an `HTTPRequest` through the platform's own
networking - its certificates, proxy and network rules hold - and answers
the server's `HTTPResponse`: its `status`, its `headers` by name and its
`body`, `text` reading the body as UTF-8.

```swift
struct WeatherPage: View {
    @Environment(\.application) private var application
    @State private var said = "Ask for the weather"

    var body: some View {
        VStack {
            Button("Weather", policy: .cancelPrevious) {
                let response = try await application.send(HTTPRequest(
                    "https://api.open-meteo.com/v1/forecast?latitude=50.06&longitude=19.94&current=temperature_2m"))
                said = response.status == 200 ? response.text : "The server answered \(response.status)"
            }
            Text(said)
        }
    }
}
```

Any status is an answer - a 404 is the server's word; what throws is no
answer at all: no connection, no server, an address the platform cannot
read. A request carries a method - an `HTTPMethod`, `.get` unless said -
headers and a body (`HTTPRequest(address, method: .post, headers:, body:)`),
and a header's name is read in any case (`response.header("Content-Type")`).
Named methods use their standard uppercase tokens; a custom method such as
`HTTPMethod("ReadRecord")` preserves its case, which is part of its identity.
The host hands the method to its platform's networking, which may refuse
it, and the request then fails with that reason: Android Views sends
OPTIONS, GET, HEAD, POST, PUT, DELETE, TRACE and PATCH only, and a page on
the Web cannot send CONNECT, TRACE or TRACK.

Response headers are the combined view exposed by the platform's networking,
with lowercase names. The provider can combine or filter fields, and each
value stays intact, including any commas it contains. On the Web, the
browser filters fields such as `Set-Cookie`. The platform's session manages
cookies, so a session a server opens holds for the requests after it.
Constructing an `HTTPResponse` from a dictionary combines names that differ
only in case in the UTF-8 order of their original names.

A request ends with the run that sent it: under `.cancelPrevious` the next tap
stops the one under way, and so does the view that owns the handler leaving the
application. A page beneath another, in a tab not selected or under a sheet has not
left, and is still given its answer. Nothing takes back what the server has done
([a run no longer wanted](concurrency.md#a-run-no-longer-wanted)).

An address names its scheme. On the Web an address with none is on the
page's own, and the browser's rules for another site's answers hold. An
Android application declares
`<uses-permission android:name="android.permission.INTERNET" />` in its
manifest, and a plain `http:` address there needs its leave too.
