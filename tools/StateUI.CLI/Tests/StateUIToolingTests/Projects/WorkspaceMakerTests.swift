// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@testable import StateUITooling
import StateUIToolingProtocol
import XCTest

final class WorkspaceMakerTests: XCTestCase {
    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("stateui-cli-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func text(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    /// A repository's releases are its tags named three numbers whole - not a tag ending in them - from the minimum,
    /// newest first.
    func testReleasesAreTagsOfThreeNumbersNewestFirst() async throws {
        let listing = "a\trefs/tags/0.4.0\nb\trefs/tags/0.9.1\nc\trefs/tags/v1\nd\trefs/tags/0.10.0\ne\trefs/tags/1.0.0-beta\n"
            + "f\trefs/tags/archive/refs/tags/9.0.0\n"
        XCTAssertEqual(ReleaseCatalog.releases(in: listing, from: "0.5.0"), ["0.10.0", "0.9.1"])

        let origin = try await GitFixture.repository(tagged: ["0.8.5", "0.8.6", "0.9.1", "0.10.0", "v2"])
        let releases = try await ReleaseCatalog().releases(of: origin.url, from: Release.oldestUsable)
        XCTAssertEqual(releases, ["0.10.0", "0.9.1"])
    }

    /// A workspace building with a checkout names it by the path from the workspace, lists its first application,
    /// and ignores what builds write.
    /// A path written for a folder reads back as that folder: one beside the workspace from the workspace's own, and
    /// a whole path - a checkout on another drive, on Windows - by itself.
    func testAWrittenPathReadsBackAsItsFolder() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("written-\(UUID().uuidString)")
        let (demo, near) = (root.appendingPathComponent("work/Demo"), root.appendingPathComponent("a/StateUI"))
        let written = ApplicationMaker.relativePath(from: demo, to: near)
        XCTAssertEqual(written, "../../a/StateUI")
        XCTAssertEqual(ApplicationMaker.folder(named: written, from: demo).path, RealPath.lexical(near).path)
        #if os(Windows)
        let far = URL(fileURLWithPath: #"D:\a\StateUI"#)
        let home = URL(fileURLWithPath: #"C:\work\Demo"#)
        XCTAssertEqual(ApplicationMaker.folder(named: ApplicationMaker.relativePath(from: home, to: far), from: home).path, far.path)
        let workspace = Workspace(folder: home, file: WorkspaceFile(library: .init(path: "D:/a/StateUI"), projects: []))
        XCTAssertEqual(workspace.library?.path, far.path)
        #else
        XCTAssertEqual(ApplicationMaker.folder(named: "/a/StateUI", from: demo).path, "/a/StateUI")
        #endif
    }

    func testAWorkspaceOfACheckoutListsItsFirstApplication() async throws {
        let parent = try folder()
        let change = try await WorkspaceMaker().make(
            "Demo", in: parent, library: .checkout(ProjectReaderTests.repository), application: "Notes")
        let demo = RealPath.of(parent).appendingPathComponent("Demo")

        let file = try WorkspaceFile.read(demo.appendingPathComponent("stateui-workspace.json"))
        XCTAssertEqual(file.projects, ["Notes"])
        XCTAssertEqual(file.library?.path, ApplicationMaker.relativePath(from: demo, to: ProjectReaderTests.repository))
        XCTAssertEqual(change.changedUris.count, 2)
        let ignored = try text(demo.appendingPathComponent(".gitignore"))
        XCTAssertTrue(ignored.contains(".build*/") && ignored.contains(".stateui/"))
        XCTAssertFalse(ignored.contains("/StateUI/"))
        let project = try await ProjectReader().describe(containing: demo)
        XCTAssertEqual(project.applications.map(\.name), ["Notes"])
    }

    /// A workspace building with a release clones it into its `StateUI/`, which its applications name and Git
    /// leaves out.
    func testAWorkspaceOfAReleaseClonesIt() async throws {
        let origin = try await GitFixture.repository(tagged: ["0.9.1"])
        let parent = try folder()
        _ = try await WorkspaceMaker().make("Demo", in: parent, library: .release("0.9.1", repository: origin.url), application: "Notes")
        let demo = RealPath.of(parent).appendingPathComponent("Demo")

        XCTAssertNotNil(Checkout(at: demo.appendingPathComponent("StateUI")))
        XCTAssertEqual(
            try WorkspaceFile.read(demo.appendingPathComponent("stateui-workspace.json")).library?.path, "StateUI")
        XCTAssertTrue(try text(demo.appendingPathComponent("Notes/Package.swift")).contains(#"path: "../StateUI")"#))
        XCTAssertTrue(try text(demo.appendingPathComponent(".gitignore")).contains("/StateUI/"))
    }

    /// A name no build tool takes, a folder holding files, a release older than the tool builds with and a name that
    /// is no release are refused, leaving nothing.
    func testWhatCannotBeIsRefusedLeavingNothing() async throws {
        let parent = try folder()
        for (name, library, code) in [
            ("Bad Name", WorkspaceMaker.Library.checkout(ProjectReaderTests.repository), ToolingErrorCode.invalidName),
            ("Old", .release("0.4.0", repository: "file:///nowhere"), .incompatibleLibrary),
            ("Short", .release("99.0", repository: "file:///nowhere"), .incompatibleLibrary),
            ("Candidate", .release("99.0.0-rc.1", repository: "file:///nowhere"), .incompatibleLibrary),
            ("Qualified", .release("refs/tags/99.0.0", repository: "file:///nowhere"), .incompatibleLibrary),
        ] {
            do {
                _ = try await WorkspaceMaker().make(name, in: parent, library: library, application: nil)
                XCTFail("\(name) was made")
            } catch let error as ToolingError {
                XCTAssertEqual(error.code, code, name)
            }
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: parent.path), [])
    }

    /// A library changed is named by every manifest of every listed application - its own and each head's - and by the
    /// file; a manifest naming its checkout in another form is refused, and nothing is rewritten.
    func testALibraryChangedRewritesEveryManifest() async throws {
        let origin = try await GitFixture.repository(tagged: ["0.9.1"])
        let parent = try folder()
        _ = try await WorkspaceMaker().make(
            "Demo", in: parent, library: .checkout(ProjectReaderTests.repository), application: "Notes")
        let demo = RealPath.of(parent).appendingPathComponent("Demo")
        var workspace = try XCTUnwrap(try Workspace.nearest(from: demo))

        let rewritten = try workspace.use(origin.folder)
        let manifest = try text(demo.appendingPathComponent("Notes/Package.swift"))
        let path = ApplicationMaker.relativePath(from: demo.appendingPathComponent("Notes"), to: origin.folder)
        XCTAssertTrue(manifest.contains("path: \"\(path)\")"), manifest)
        XCTAssertTrue(manifest.contains("path: \"\(path)/lib/StateUI/StateUI.Testing\")"), manifest)
        let notes = demo.appendingPathComponent("Notes")
        XCTAssertEqual(rewritten.map(\.path), (ApplicationManifest.manifests(of: notes) + [demo.appendingPathComponent("AGENTS.md"), demo.appendingPathComponent("stateui-workspace.json")]).map(\.path))
        XCTAssertEqual(ApplicationManifest.manifests(of: notes).count, 1 + HostFamily.allCases.count)

        let other = demo.appendingPathComponent("Notes/Package.swift")
        try manifest.replacingOccurrences(of: "\"StateUIRoot\", path:", with: "\"StateUIRoot\",  path:").write(to: other, atomically: true, encoding: .utf8)
        let before = try text(demo.appendingPathComponent("stateui-workspace.json"))
        XCTAssertThrowsError(try workspace.use(ProjectReaderTests.repository)) {
            XCTAssertEqual(($0 as? ToolingError)?.code, .invalidConfiguration)
        }
        XCTAssertEqual(try text(demo.appendingPathComponent("stateui-workspace.json")), before)
    }

    /// A workspace holds the one StateUI section of its applications, in the `AGENTS.md` beside its file: made with
    /// the workspace, none in an application made in it, refreshed as the library changes - an application's own
    /// marked section left as it stands - and the projects' own words kept.
    func testAWorkspaceHoldsTheOneStateUISection() async throws {
        let origin = try await GitFixture.repository(tagged: ["0.9.1"])
        let parent = try folder()
        _ = try await WorkspaceMaker().make(
            "Demo", in: parent, library: .checkout(ProjectReaderTests.repository), application: "Notes")
        let demo = RealPath.of(parent).appendingPathComponent("Demo")
        let guide = demo.appendingPathComponent("AGENTS.md")
        let made = try text(guide)
        XCTAssertTrue(made.contains(AuthorInstructions.start) && made.contains(AuthorInstructions.end), made)
        let library = ApplicationMaker.relativePath(from: demo, to: ProjectReaderTests.repository)
        XCTAssertTrue(made.contains("`\(library)/docs/authoring/README.md`"), made)
        let handbook = try text(ProjectReaderTests.repository.appendingPathComponent("docs/authoring/README.md"))
        let section = "As the project grows"
        XCTAssertTrue(made.contains("\"\(section)\""), made)
        XCTAssertTrue(handbook.components(separatedBy: .newlines).contains("## \(section)"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: demo.appendingPathComponent("docs").path))
        XCTAssertTrue(made.contains("Write code a person or another agent can join at any line"), made)
        XCTAssertTrue(made.contains("not in a conversation"), made)
        XCTAssertTrue(made.contains("Do not change StateUI or work around it"), made)
        XCTAssertTrue(made.contains("`stateui-suggestions.md`") && made.contains("`\(library)/docs/concepts/why.md`"), made)
        XCTAssertFalse(FileManager.default.fileExists(atPath: demo.appendingPathComponent("Notes/AGENTS.md").path))
        _ = try await ToolingService().createApplication("Tasks", in: demo, from: nil)
        XCTAssertFalse(FileManager.default.fileExists(atPath: demo.appendingPathComponent("Tasks/AGENTS.md").path))

        let own = "Our words\n\(AuthorInstructions.start)\nold\n\(AuthorInstructions.end)\n"
        let decisions = demo.appendingPathComponent("docs/decisions")
        try FileManager.default.createDirectory(at: decisions, withIntermediateDirectories: true)
        let record = decisions.appendingPathComponent("0001-window-state.md")
        let decision = "# Each window owns its search query\n"
        try decision.write(to: record, atomically: true, encoding: .utf8)
        try Data(("Group rules\n" + made).utf8).write(to: guide)
        try Data(own.utf8).write(to: demo.appendingPathComponent("Notes/AGENTS.md"))
        var workspace = try XCTUnwrap(try Workspace.nearest(from: demo))
        _ = try workspace.use(origin.folder)
        let refreshed = try text(guide)
        XCTAssertTrue(refreshed.hasPrefix("Group rules\n"), refreshed)
        XCTAssertTrue(refreshed.contains("\"\(section)\""), refreshed)
        XCTAssertFalse(refreshed.contains("`docs/"), "a project that keeps decisions has the same section")
        XCTAssertEqual(try text(record), decision)
        XCTAssertTrue(refreshed.contains("`\(ApplicationMaker.relativePath(from: demo, to: origin.folder))/docs/authoring/README.md`"), refreshed)
        XCTAssertEqual(try text(demo.appendingPathComponent("Notes/AGENTS.md")), own, "an application's section is the workspace's")
    }

    func testChoosingAWorkflowOnlyChangesTheNearestProject() async throws {
        let parent = try folder()
        let service = ToolingService()
        _ = try await service.createApplication("Outer", in: parent, from: ProjectReaderTests.repository)
        let outer = parent.appendingPathComponent("Outer")
        let guide = outer.appendingPathComponent("AGENTS.md")
        let original = try text(guide)
        do {
            _ = try await service.setAuthoring(enabled: false, in: outer.appendingPathComponent("Missing"))
            XCTFail("a missing project selected its parent")
        } catch { XCTAssertEqual((error as? ToolingError)?.code, .projectNotFound) }
        XCTAssertEqual(try text(guide), original)
        _ = try await service.createWorkspace("Inner", in: outer, checkout: ProjectReaderTests.repository,
            release: nil, repository: nil, application: nil)
        let inner = outer.appendingPathComponent("Inner")
        _ = try await service.setAuthoring(enabled: false, in: inner)
        XCTAssertTrue(try text(inner.appendingPathComponent("AGENTS.md")).contains("stateui:authoring=off"))
        XCTAssertEqual(try text(guide), original)
    }

    func testTheWorkspaceKeepsItsWorkflowAcrossApplicationsAndLibraryChanges() async throws {
        let parent = try folder()
        let service = ToolingService()
        _ = try await service.createWorkspace("Desk", in: parent, checkout: ProjectReaderTests.repository,
            release: nil, repository: nil, application: nil, authoring: false)
        let desk = RealPath.of(parent).appendingPathComponent("Desk")
        let guide = desk.appendingPathComponent("AGENTS.md")
        let off = try text(guide)
        XCTAssertTrue(off.contains("stateui:authoring=off"))
        _ = try await service.createApplication("Notes", in: desk, from: nil)
        let notes = desk.appendingPathComponent("Notes")
        XCTAssertFalse(FileManager.default.fileExists(atPath: notes.appendingPathComponent("AGENTS.md").path))
        do {
            _ = try await service.setAuthoring(enabled: true, in: notes.appendingPathComponent("Sources"))
            XCTFail("one application changed the whole workspace's choice")
        } catch { XCTAssertEqual((error as? ToolingError)?.code, .invalidConfiguration) }
        do {
            _ = try await service.createApplication("Draft", in: desk, from: nil, authoring: false)
            XCTFail("one application chose its own workflow")
        } catch { XCTAssertEqual((error as? ToolingError)?.code, .invalidConfiguration) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: desk.appendingPathComponent("Draft").path))
        let other = try await GitFixture.repository(tagged: ["0.9.1"])
        let change = try await service.useLibrary(in: desk, checkout: other.folder, release: nil, repository: nil)
        XCTAssertFalse(change.changedUris.contains(FileURI.string(guide)))
        XCTAssertEqual(try text(guide), off)
        _ = try await service.setAuthoring(enabled: true, in: desk)
        let root = ApplicationMaker.relativePath(from: desk, to: other.folder)
        XCTAssertTrue(try text(guide).contains("`\(root)/docs/authoring/README.md`"))
        _ = try await service.setAuthoring(enabled: false, in: desk)
        XCTAssertEqual(try text(guide), off)
    }

    /// An application listed in a workspace builds with the workspace's library: asked for another checkout of its
    /// own, it is refused, and nothing is rewritten.
    func testAnApplicationOfAWorkspaceTakesItsWorkspacesLibrary() async throws {
        let origin = try await GitFixture.repository(tagged: ["0.9.1"])
        let parent = try folder()
        _ = try await WorkspaceMaker().make(
            "Demo", in: parent, library: .checkout(ProjectReaderTests.repository), application: "Notes")
        let notes = RealPath.of(parent).appendingPathComponent("Demo/Notes")
        let before = try text(notes.appendingPathComponent("Package.swift"))
        do {
            _ = try await ToolingService().useLibrary(
                in: notes.appendingPathComponent("Sources"), checkout: origin.folder, release: nil, repository: nil)
            XCTFail("an application of a workspace took a checkout of its own")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
            XCTAssertTrue(error.message.contains("workspace"), error.message)
        }
        XCTAssertEqual(try text(notes.appendingPathComponent("Package.swift")), before)
    }

    /// An application standing in no workspace takes another checkout in its manifest alone; a release, which a
    /// workspace's clone holds, is refused, and nothing is rewritten.
    func testAnApplicationTakesACheckoutOfItsOwn() async throws {
        let origin = try await GitFixture.repository(tagged: ["0.9.1"])
        let parent = try folder()
        _ = try await ToolingService().createApplication("Notes", in: parent, from: ProjectReaderTests.repository)
        let made = RealPath.of(parent).appendingPathComponent("Notes")

        let change = try await ToolingService().useLibrary(
            in: made.appendingPathComponent("Sources"), checkout: origin.folder, release: nil, repository: nil)
        let path = ApplicationMaker.relativePath(from: made, to: origin.folder)
        XCTAssertEqual(change.projectUri, FileURI.string(made))
        XCTAssertEqual(change.library, path)
        XCTAssertEqual(change.changedUris, (ApplicationManifest.manifests(of: made) + [made.appendingPathComponent("AGENTS.md")]).map(FileURI.string))
        let manifest = try text(made.appendingPathComponent("Package.swift"))
        XCTAssertTrue(manifest.contains("path: \"\(path)\")"), manifest)

        do {
            _ = try await ToolingService().useLibrary(in: made, checkout: nil, release: "0.9.1", repository: origin.url)
            XCTFail("an application outside a workspace took a release")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
        }
        XCTAssertEqual(try text(made.appendingPathComponent("Package.swift")), manifest)
        XCTAssertFalse(FileManager.default.fileExists(atPath: made.appendingPathComponent("StateUI").path))
    }

    /// A release replaces a workspace's clone only where the clone holds no changes of its own.
    func testAReleaseReplacesOnlyACleanClone() async throws {
        let origin = try await GitFixture.repository(tagged: ["0.9.1", "0.10.0"])
        let parent = try folder()
        _ = try await WorkspaceMaker().make("Demo", in: parent, library: .release("0.9.1", repository: origin.url), application: nil)
        let demo = RealPath.of(parent).appendingPathComponent("Demo")

        _ = try await ToolingService().useLibrary(in: demo, checkout: nil, release: "0.10.0", repository: origin.url)
        try "changed".write(to: demo.appendingPathComponent("StateUI/Package.swift"), atomically: true, encoding: .utf8)
        do {
            _ = try await ToolingService().useLibrary(in: demo, checkout: nil, release: "0.9.1", repository: origin.url)
            XCTFail("a clone with changes was replaced")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .alreadyExists)
        }
        XCTAssertEqual(try text(demo.appendingPathComponent("StateUI/Package.swift")), "changed")
    }

    /// A REFUSAL AFTER THE CLONE LEAVES THE RELEASE IT WOULD HAVE REPLACED: a guide whose markers do not pair is
    /// refused once the new release is cloned, and the workspace's clone is the one it was.
    func testARefusalAfterTheCloneLeavesTheReleaseItWouldReplace() async throws {
        let first = try await GitFixture.repository(tagged: ["0.9.1"])
        let second = try await GitFixture.repository(tagged: ["0.9.2"])
        let parent = try folder()
        _ = try await WorkspaceMaker().make("Desk", in: parent, library: .release("0.9.1", repository: first.url), application: nil)
        let desk = RealPath.of(parent).appendingPathComponent("Desk")
        let config = desk.appendingPathComponent("StateUI/.git/config")
        let original = try Data(contentsOf: config)
        try Data(AuthorInstructions.start.utf8).write(to: desk.appendingPathComponent("AGENTS.md"))
        do {
            _ = try await ToolingService().useLibrary(in: desk, checkout: nil, release: "0.9.2", repository: second.url)
            XCTFail("a guide whose markers do not pair was taken")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
        }
        XCTAssertEqual(try Data(contentsOf: config), original, "the clone is the release it was")
        let left = try FileManager.default.contentsOfDirectory(atPath: desk.path).filter { $0.hasPrefix(".StateUI.") }
        XCTAssertEqual(left, [], "nothing set aside stays")
    }

    /// A FOLDER OF TESTS ALONE IS NO LIBRARY: one whose test manifest says it is the repository, holding no library
    /// package, is refused as a workspace's library, and the workspace keeps its own.
    func testAFolderOfTestsAloneIsNoLibrary() async throws {
        let parent = RealPath.of(try folder())
        let tests = parent.appendingPathComponent("TestsOnly")
        try FileManager.default.createDirectory(at: tests, withIntermediateDirectories: true)
        try #"{"schemaVersion":1,"repository":true,"suites":[]}"#
            .write(to: tests.appendingPathComponent(TestManifest.name), atomically: true, encoding: .utf8)
        let file = parent.appendingPathComponent(WorkspaceFile.name)
        try WorkspaceFile(library: .init(path: "Original"), projects: []).write(to: file)
        do {
            _ = try await ToolingService().useLibrary(in: parent, checkout: tests, release: nil, repository: nil)
            XCTFail("a folder with no library package became the library")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .projectNotFound)
        }
        XCTAssertEqual(try WorkspaceFile.read(file).library?.path, "Original")
    }

    /// AN APPLICATION MADE IN A WORKSPACE BUILDS WITH ITS LIBRARY: another checkout named for it is refused, nothing
    /// made; the workspace's own, named, is taken.
    func testAnApplicationMadeInAWorkspaceTakesNoOtherCheckout() async throws {
        let origin = try await GitFixture.repository(tagged: ["0.9.1"])
        let parent = try folder()
        _ = try await WorkspaceMaker().make(
            "Demo", in: parent, library: .checkout(ProjectReaderTests.repository), application: nil)
        let demo = RealPath.of(parent).appendingPathComponent("Demo")
        do {
            _ = try await ToolingService().createApplication("Tasks", in: demo, from: origin.folder)
            XCTFail("an application of a workspace took a checkout of its own")
        } catch let error as ToolingError {
            XCTAssertEqual(error.code, .invalidConfiguration)
            XCTAssertTrue(error.message.contains("stateui project library"), error.message)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: demo.appendingPathComponent("Tasks").path), "nothing made")
        _ = try await ToolingService().createApplication("Tasks", in: demo, from: ProjectReaderTests.repository)
        XCTAssertTrue(FileManager.default.fileExists(atPath: demo.appendingPathComponent("Tasks/Package.swift").path))
    }
}
