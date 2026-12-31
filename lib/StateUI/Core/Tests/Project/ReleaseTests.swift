// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

@MainActor
final class ReleaseTests: XCTestCase {
    /// Every place that names the release names the one the library's own `application.info.libraryVersion`
    /// states, the release's only home: the published-package line in the root's Package.swift, the editor
    /// extension's `package.json`, the `stateui` tool's release - the version of the UIKit and Android hosts' test
    /// applications - each application's `stateui.json` - the version of its every head - the bug report's example,
    /// the first-day example's `AGENTS.md`, whose section no command renews, and the newest section of the changes.
    /// A reader copying any of them gets this release, not the one before.
    func testEveryMentionOfTheReleaseNamesThisOne() throws {
        let home = "lib/StateUI/Core/Sources/Types/Environment/ApplicationInfo.swift"
        let release = try XCTUnwrap(
            try String(contentsOf: SourceTree.repository.appendingPathComponent(home), encoding: .utf8)
                .occurrences(between: "libraryVersion = \"", and: "\"").first,
            "\(home) states no libraryVersion.")

        var mentions: [(file: String, before: String, after: String)] = [
            ("Package.swift", "exact: \"", "\""),
            (home, "libraryVersion = \"", "\""),
            ("editors/VSCode/package.json", "\"version\": \"", "\""),
            ("tools/StateUI.CLI/Sources/StateUITooling/Release/Release.swift", "version = \"", "\""),
            (".github/ISSUE_TEMPLATE/bug.yml", "placeholder: StateUI ", ","),
            ("apps/Notes/AGENTS.md", "## StateUI ", "\n"),
        ]

        for application in try SourceTree.applications() {
            let name = application.lastPathComponent
            mentions.append(("apps/\(name)/stateui.json", "\"version\" : \"", "\""))
        }

        for mention in mentions {
            let text = try String(
                contentsOf: SourceTree.repository.appendingPathComponent(mention.file), encoding: .utf8)
            XCTAssertEqual(
                text.occurrences(between: mention.before, and: mention.after), [release],
                "\(mention.file) names a release other than \(release).")
        }

        let changes = try String(contentsOf: SourceTree.repository.appendingPathComponent("CHANGELOG.md"), encoding: .utf8)
        XCTAssertEqual(
            ReleaseText.newest(in: changes)?.version, release,
            "CHANGELOG.md says nothing of \(release) above the releases before it: its section is headed by the "
                + "number alone or by its number and date, and only `## Unreleased` stands above it.")
    }

    func testTheNewestReleaseKeepsItsWholeVersionedSection() throws {
        let older = "## 1.3.0 - 2020-02-01\n`Older` is gone."
        let changes = "### API\n`First` is gone.\n\n### Controls\n`Second` is gone."

        // The number alone until its tag, which dates it; a tagged release's section says the date.
        for heading in ["1.4.0", "1.4.0 - 2020-03-01"] {
            let changelog = "# Changes\n\n## \(heading)\n\n\(changes)\n\n\(older)"
            let newest = try XCTUnwrap(ReleaseText.newest(in: changelog))
            XCTAssertEqual(newest.version, "1.4.0")
            XCTAssertEqual(ReleaseText.namesSaidGone(in: newest.section), ["First", "Second"])
        }
        XCTAssertNil(ReleaseText.newest(in: "## 1.4.0\n" + older + "\n## 1.4.0 - 2020-01-01"))
        XCTAssertNil(ReleaseText.newest(in: "## 1.4.0 - Draft\n" + older))
        XCTAssertNil(ReleaseText.newest(in: "## Other\n" + older))
    }

    /// What follows a tagged release waits under `## Unreleased` until its number is chosen: one section, above
    /// every release, read beside the newest of them.
    func testWhatIsUnreleasedStandsOnceAboveTheNewestRelease() throws {
        let released = "## 1.3.0\n`Older` is gone.\n\n"
        let draft = "## Unreleased\n\n`Newer` is gone.\n\n"

        let newest = try XCTUnwrap(ReleaseText.newest(in: "# Changes\n\n" + draft + released))
        XCTAssertEqual(newest.version, "1.3.0")
        XCTAssertEqual(ReleaseText.namesSaidGone(in: newest.section), ["Older"])
        XCTAssertEqual(ReleaseText.namesSaidGone(in: newest.unreleased), ["Newer"])
        XCTAssertEqual(try XCTUnwrap(ReleaseText.newest(in: released)).unreleased, "")

        XCTAssertNil(ReleaseText.newest(in: released + draft), "below a release")
        XCTAssertNil(ReleaseText.newest(in: draft + draft + released), "twice")
        XCTAssertNil(ReleaseText.newest(in: "## Unreleased - 2020-03-01\n" + released), "dated")
        XCTAssertNil(ReleaseText.newest(in: draft), "with no release under it")
    }

    /// What the newest release, and what is unreleased above it, says is gone is gone: no name listed there before
    /// "is gone" or "are gone" stands in the public API's record - a release taking nothing away says none. A name a
    /// later change brought back makes the release's word untrue.
    func testWhatTheNewestReleaseSaysIsGoneIsNotInTheAPI() throws {
        let changes = try String(contentsOf: SourceTree.repository.appendingPathComponent("CHANGELOG.md"), encoding: .utf8)
        let record = try APISurfaceTests.recorded()
        let declared = Set(record.split(separator: "\n").compactMap { line -> String? in
            guard let space = line.firstIndex(of: " "), let colon = line.range(of: ": ") else { return nil }
            return String(line[line.index(after: space)..<colon.lowerBound])
        })

        let newest = try XCTUnwrap(ReleaseText.newest(in: changes))
        for (place, section) in [("newest release", newest.section), ("Unreleased section", newest.unreleased)] {
            let gone = ReleaseText.namesSaidGone(in: section)
            // A section taking nothing away says nothing is gone; one saying so names what, and the guard reads it.
            let saysGone = section.range(of: #"\s(is|are)\s+gone"#, options: .regularExpression) != nil
            XCTAssertEqual(gone.isEmpty, !saysGone, "The guard reads no name the \(place) says is gone.")
            for name in gone where ReleaseText.isDeclared(name, among: declared) {
                XCTFail("CHANGELOG.md's \(place) says `\(name)` is gone, but the public API declares it.")
            }
        }
    }
}

/// How the changes' prose names what a release took away.
private enum ReleaseText {
    /// The newest release and its section, with what stands under `## Unreleased` above it, empty when nothing does.
    static func newest(in changes: String) -> (version: String, section: String, unreleased: String)? {
        let headingPattern = #"^[0-9]+\.[0-9]+\.[0-9]+(?:[-+][A-Za-z0-9.+-]+)?(?: - [0-9]{4}-[0-9]{2}-[0-9]{2})?$"#
        var versions: Set<String> = []
        var first: (version: String, section: String)?
        var unreleased = ""

        for (place, section) in ("\n" + changes).components(separatedBy: "\n## ").dropFirst().enumerated() {
            let heading = section.prefix { !$0.isNewline }
            if place == 0, heading == "Unreleased" {
                unreleased = section
                continue
            }
            guard heading.range(of: headingPattern, options: .regularExpression) != nil else { return nil }
            let version = String(heading.prefix { $0 != " " })
            guard versions.insert(version).inserted else { return nil }
            if first == nil { first = (version, section) }
        }
        return first.map { ($0.version, $0.section, unreleased) }
    }

    /// The names in backticks a section lists before "is gone" or "are gone" - a list joined by commas and "and",
    /// a rename's target (`a` is `b`) left out - each `.member` given the owner named before it.
    static func namesSaidGone(in section: String) -> [String] {
        let text = section.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        var names: [String] = []
        var searched = text.startIndex
        while let said = text.range(of: #" (is|are) gone"#, options: .regularExpression, range: searched..<text.endIndex) {
            searched = said.upperBound
            var before = Substring(text[..<said.lowerBound])
            var found: [String] = []
            while true {
                let trimmed = before.trimmingSuffix(\.isWhitespace)
                if trimmed.hasSuffix("`"), let opening = trimmed.dropLast().lastIndex(of: "`") {
                    found.append(String(trimmed[trimmed.index(after: opening)..<trimmed.index(before: trimmed.endIndex)]))
                    before = trimmed[..<opening]
                    continue
                }
                if let joint = [",", " and", " the", " its", " of", " events"].first(where: { trimmed.hasSuffix($0) }) {
                    before = trimmed.dropLast(joint.count)
                    continue
                }
                if trimmed.hasSuffix(" is") || trimmed.hasSuffix(" are"), !found.isEmpty {
                    found.removeLast()
                }
                break
            }
            // A member written `.name` in a list belongs to the owner named before it: `Motion.law`, `.curve`.
            var owner: Substring?
            for name in found.reversed() {
                if name.hasPrefix("."), let owner {
                    names.append("\(owner)\(name)")
                } else {
                    names.append(name)
                    owner = name.firstIndex(of: "(") == nil ? name.lastIndex(of: ".").map { name[..<$0] } : nil
                }
            }
        }
        return names
    }

    /// Whether the record declares `name`: a signature written with its labels (`Binding(get:set:)`,
    /// `.magnification(throwing:)`) matched whole, a bare name (`showsMenuArrow`, `Motion.law`) by its base;
    /// code and labels (`Button().icon(_:)`, `sync:`) are no name.
    static func isDeclared(_ name: String, among declared: Set<String>) -> Bool {
        var name = Substring(name)
        while name.first == "." { name = name.dropFirst() }
        if name.hasSuffix(":") || name.contains(" ") || name.contains("{") || name.contains("$") { return false }
        if let parenthesis = name.firstIndex(of: "("), name[parenthesis...].contains(".") { return false }

        let call = name.firstIndex(of: "(")
        let head = call.map { name[..<$0] } ?? name
        var owner: Substring? = head.lastIndex(of: ".").map { head[..<$0] }
        let base = head.lastIndex(of: ".").map { head[head.index(after: $0)...] } ?? head
        if let given = owner, given.first?.isLowercase == true { owner = nil }

        let arguments = call.map { name[name.index(after: $0)..<name.index(before: name.endIndex)] }
        let labels = arguments.map { $0.allSatisfy { $0.isLetter || $0 == "_" || $0 == ":" } } ?? false

        return declared.contains { path in
            let components = path.split(separator: ".")
            guard let last = components.last else { return false }
            if let owner, components.count < 2 || components[components.count - 2] != owner { return false }
            if labels, let arguments {
                if owner == nil, base.first?.isUppercase == true {
                    return path == "\(base).init(\(arguments))"
                }
                return last == "\(base)(\(arguments))"
            }
            return last.prefix { $0 != "(" } == base
        }
    }
}

private extension Substring {
    /// The text with whatever trailing characters `drop` names taken off.
    func trimmingSuffix(_ drop: (Character) -> Bool) -> Substring {
        var text = self
        while let last = text.last, drop(last) { text = text.dropLast() }
        return text
    }
}
