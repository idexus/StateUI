# Continuing someone else's work

<!-- stateui-explain SearchField TestElement.frame -->

**The request.** “Let me sort the search results by title. When I turn
sorting off, put them back in their original order.”

The person making this request has already changed the search by hand.
Could an agent who gets only the project add the switch and keep that edit?

## Where to start

| Who | What they leave for the next author |
| --- | --- |
| The person | A list of notes. Typing `mi` should find Milk. Clearing the field should bring the list back. |
| The first agent | A [search field](../controls/SearchField.md) bound to `query` and a test that types and clears it. |
| The person, working by hand | A rule in `visibleNotes` that hides archived notes, even for an empty query. The test now includes an archived note called Milk powder. |
| The next agent | A switch that sorts the matches and a test for their order. |
| A reviewer | A check that changing the query while sorting is on still hides archived notes. |
| The person, back in the code | A search containing only spaces works like an empty field. |

Start from the current files, including uncommitted changes. Where the
project keeps [a work plan](keeping-project-knowledge.md#the-work-plan),
find the task there. Run `NoteSearchTests` before editing. The archive rule and its test are already
there. They still apply even though the new request says nothing about them.

## What to choose

Keep the search in one place. `visibleNotes` filters the original notes once.
Sort that result when the switch is on. Turning it off then restores the
original order without a second copy of the list in state.

The page has five fixed notes, so [`ForEach`](../interface/composition-and-identity.md)
can show every match. Each note keeps its own ID when it moves.

## The code

[NoteSearch.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/NoteSearch.swift):

```swift
import StateUI

struct NoteSearch: View {
    private struct Note {
        let id: Int
        let title: String
        let archived: Bool
    }

    private let notes = [
        Note(id: 1, title: "Milk", archived: false),
        Note(id: 2, title: "Almonds", archived: false),
        Note(id: 3, title: "Lime", archived: false),
        Note(id: 4, title: "Bread", archived: false),
        Note(id: 5, title: "Milk powder", archived: true)
    ]
    @State private var query = ""
    @State private var byTitle = false

    private var visibleNotes: [Note] {
        let words = query.lowercased()
        let isBlank = words.allSatisfy(\.isWhitespace)
        let matches = notes.filter {
            !$0.archived && (isBlank || $0.title.lowercased().contains(words))
        }
        return byTitle ? matches.sorted { $0.title < $1.title } : matches
    }

    var body: some View {
        VStack {
            SearchField($query).placeholder("Find a note").accessibilityIdentifier("query")
            Toggle("Sort by title", isOn: $byTitle).accessibilityIdentifier("sort")
            let results = visibleNotes
            if results.isEmpty {
                Text("No notes with those words").accessibilityIdentifier("empty")
            }
            ForEach(results, id: \.id) { note in
                Text(note.title).accessibilityIdentifier("note.\(note.id)")
            }
        }
    }
}
```

## The slip to avoid

Type `l` and turn on **Sort by title**. The first three titles contain that
letter. Bread does not. Milk powder contains it but is archived.

| What the page does | What you see |
| --- | --- |
| Sorts the original `notes` | Bread and Milk powder both return. |
| Repeats only the text filter before sorting | Milk powder returns. |
| Reverses the matches | Lime comes before Almonds. |
| Sorts `matches` by title | Almonds, Lime, Milk. |

A test with only two matching titles in descending order would let a reversal
pass for a sort.

## The test

[NoteSearchTests.swift](../../lib/StateUI/StateUI.Testing/Tests/Recipes/NoteSearchTests.swift):

```swift quote
import StateUI
import StateUITesting
import XCTest

@MainActor final class NoteSearchTests: XCTestCase {
    func testSearchAndClearKeepArchivedNotesHidden() async throws {
        let window = try await TestWindow { NoteSearch() }
        let query = try window.element("query")
        try await query.perform(.type("mi"))
        try window.element("note.1").expect(TextElementContract.text, "Milk")
        for id in 2...5 {
            XCTAssertEqual(try window.count("note.\(id)"), 0)
        }
        try await query.perform(.type("powder"))
        try window.element("empty").expect(TextElementContract.text, "No notes with those words")
        try await query.perform(.type(""))
        XCTAssertEqual(try window.count("empty"), 0)
        try window.element("note.4").expect(TextElementContract.text, "Bread")
        XCTAssertEqual(try window.count("note.5"), 0)
        try await window.close()
    }

    func testSortingOnlyReordersTheMatches() async throws {
        var layout = TestLayout(size: Size(width: 320, height: 480))
        for id in ["query", "sort", "note.1", "note.2", "note.3", "note.4", "note.5"] {
            layout.measure(id) { _ in TestMeasure(size: Size(width: 160, height: 32)) }
        }
        let window = try await TestWindow(configuration: .init(layout: layout), motionLaw: .none) { NoteSearch() }
        let query = try window.element("query")
        let sort = try window.element("sort")
        let milk = try window.element("note.1")
        let almonds = try window.element("note.2")
        let lime = try window.element("note.3")
        try await query.perform(.type("l"))
        XCTAssertLessThan(try milk.frame().y, try almonds.frame().y)
        try await sort.perform(.toggle)
        XCTAssertLessThan(try almonds.frame().y, try lime.frame().y)
        XCTAssertLessThan(try lime.frame().y, try milk.frame().y)
        XCTAssertEqual(try window.count("note.4"), 0)
        XCTAssertEqual(try window.count("note.5"), 0)
        try await query.perform(.type(""))
        let bread = try window.element("note.4")
        XCTAssertLessThan(try almonds.frame().y, try bread.frame().y)
        XCTAssertLessThan(try bread.frame().y, try lime.frame().y)
        XCTAssertEqual(try window.count("note.5"), 0)
        try await sort.perform(.toggle)
        XCTAssertLessThan(try milk.frame().y, try almonds.frame().y)
        XCTAssertLessThan(try almonds.frame().y, try lime.frame().y)
        XCTAssertLessThan(try lime.frame().y, try bread.frame().y)
        try await window.close()
    }

    func testSpacesAloneShowAllActiveNotes() async throws {
        let window = try await TestWindow { NoteSearch() }
        try await window.element("query").perform(.type("  "))
        for id in 1...4 {
            XCTAssertEqual(try window.count("note.\(id)"), 1)
        }
        XCTAssertEqual(try window.count("note.5"), 0)
        try await window.close()
    }
}
```

The first test protects the person's edit. Both Milk and Milk powder match
`mi`, but only Milk belongs on screen. Checking that Almonds and Lime also
disappear catches a search that uses only the first letter. The second uses a
[measured window](../interface/testing.md#test-a-measured-page) to compare
the order of the rows. It asks which row comes first, so a change of spacing
leaves the test alone. Clearing the query while sorting is on brings Bread
back between Almonds and Lime. Milk powder stays hidden.

## Run it

Copy both files into the application's `Tests/` and run the three tests.

```sh
stateui test run --suite Notes --filter NoteSearchTests
```

In a StateUI checkout the tests are there already.

```sh
stateui repo test --suite testing --filter NoteSearchTests
```

## Hand it back

The reviewer tries sorting all notes by changing `matches.sorted` to
`notes.sorted` in a separate copy. The first test still passes. The second
catches both unwanted rows. Restore the line and run the tests again.

The person opens `visibleNotes` and changes what counts as a blank query.
Try their edit in reverse. Replace `words.allSatisfy(\.isWhitespace)` with
`words.isEmpty`. The first two tests pass. Only the third fails. Restore the
line and all three pass. The person can now change that rule independently
and check that both the archive rule and sorting still work.

[All recipes](README.md#recipes)
