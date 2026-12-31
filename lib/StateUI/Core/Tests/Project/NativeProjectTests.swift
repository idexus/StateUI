// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import XCTest

@MainActor
final class NativeProjectTests: XCTestCase {
    /// Every application is one Swift package - its module and its tests - and each head a package of its own in
    /// `Platforms/<Host>` building that module for its host: the AppKit executable in `Platforms/AppKit` and the
    /// Android library in `Platforms/Android`, both compiling the same `Sources/`. An application written for a
    /// Mac alone is named in `SourceTree.macOnlyApplications`, and AppKit's is the one head it has.
    func testEveryApplicationSharesItsSourcesBetweenItsHostHeads() throws {
        for app in try SourceTree.applications() {
            let name = app.lastPathComponent
            let macOnly = SourceTree.macOnlyApplications.contains(name)
            if macOnly {
                let heads = try FileManager.default.contentsOfDirectory(atPath: app.appendingPathComponent("Platforms").path)
                XCTAssertEqual(heads.filter { !$0.hasPrefix(".") }, ["AppKit"], "\(name) is named as written for a Mac alone")
            }
            for relative in [
                "Package.swift", "Sources", "Resources", "Platforms/AppKit/Package.swift", "Platforms/AppKit/main.swift",
            ] + (macOnly ? [] : [
                "Platforms/Android/Package.swift", "Platforms/Android/build.gradle.kts",
                "Platforms/Android/Swift/\(name)Android.swift",
            ]) {
                XCTAssertTrue(
                    FileManager.default.fileExists(
                        atPath: app.appendingPathComponent(relative).path),
                    "\(name) is missing \(relative)")
            }

            let manifest = try String(
                contentsOf: app.appendingPathComponent("Package.swift"),
                encoding: .utf8)
            XCTAssertTrue(manifest.contains("name: \"\(name)UI\""))
            XCTAssertFalse(manifest.contains("StateUIHead"), "\(name)'s own package declares a head")
            let head = try String(contentsOf: app.appendingPathComponent("Platforms/AppKit/Package.swift"), encoding: .utf8)
            XCTAssertTrue(declaresHead(head, of: name, for: "AppKit"), "\(name)'s AppKit head is no package of its own")

            let entry = try String(
                contentsOf: app.appendingPathComponent("Platforms/AppKit/main.swift"),
                encoding: .utf8)
            XCTAssertTrue(entry.contains("import StateUIAppKit"))
            XCTAssertTrue(entry.contains("\(name)App.register()"))
            XCTAssertTrue(entry.contains("AppKitHost.run("))
        }
    }

    /// Every head gets its host from `lib/StateUI.Head`, which declares a trait per host once for every
    /// application: the trait a head enables brings that host's package alone into the head's graph - re-exporting
    /// nothing, as a head imports its host by its own name - and a WinUI head links as a windowed application. No
    /// head names a host's package itself, and every application declares the same hosts the head package does.
    func testEveryHeadGetsItsHostFromTheHeadPackage() throws {
        let repository = SourceTree.repository
        func text(_ relative: String) throws -> String {
            try String(contentsOf: repository.appendingPathComponent(relative), encoding: .utf8)
        }
        let hosts = ["AppKit", "UIKit", "Android", "WinUI", "GTK", "Web"]
        let list = "let hosts = [" + hosts.map { "\"\($0)\"" }.joined(separator: ", ") + "]"
        let traits = "traits: Set(hosts.map { Trait(name: $0) })"

        let manifest = try text("lib/StateUI.Head/Package.swift")
        for shape in [
            list, traits, "path: \"../StateUI/StateUI.\\($0)\"", "condition: .when(traits: [$0])", "\"/SUBSYSTEM:WINDOWS\"",
            "\"/ENTRY:mainCRTStartup\"",
        ] {
            XCTAssertTrue(manifest.contains(shape), "lib/StateUI.Head/Package.swift does not say \(shape)")
        }
        let source = try text("lib/StateUI.Head/Sources/StateUIHead.swift")
        for host in hosts {
            XCTAssertTrue(
                FileManager.default.fileExists(
                    atPath: repository.appendingPathComponent("lib/StateUI/StateUI.\(host)/Package.swift").path),
                "no host package lib/StateUI/StateUI.\(host)")
            XCTAssertTrue(
                source.contains("if \(host.uppercased())\nimport StateUI\(host)\n"),
                "StateUIHead does not bring StateUI\(host) under #if \(host.uppercased())")
        }
        XCTAssertFalse(source.contains("@_exported"), "StateUIHead re-exports a host: a head imports its host by name")

        for application in try SourceTree.applications() {
            let name = application.lastPathComponent
            let manifest = try String(contentsOf: application.appendingPathComponent("Package.swift"), encoding: .utf8)
            XCTAssertTrue(manifest.contains(list) && manifest.contains(traits), "\(name) declares other hosts than lib/StateUI.Head")
            for host in hosts {
                let folder = application.appendingPathComponent("Platforms/\(host)")
                guard let head = try? String(contentsOf: folder.appendingPathComponent("Package.swift"), encoding: .utf8) else {
                    continue
                }
                XCTAssertTrue(declaresHead(head, of: name, for: host), "\(name)'s \(host) head does not enable its trait")
                XCTAssertFalse(head.contains("StateUI.\(host)\""), "\(name)'s \(host) head names its host's package itself")
                let main = host == "Android" ? "Swift/\(name)Android.swift" : "main.swift"
                let entry = try String(contentsOf: folder.appendingPathComponent(main), encoding: .utf8)
                XCTAssertTrue(entry.contains("import StateUI\(host)\n"), "\(name)'s \(host) head does not import its host")
            }
        }
    }

    /// Whether a head's manifest, `Platforms/<Host>/Package.swift`, declares the head `<Name><Host>` building the
    /// application with the host's trait first - the application's own traits the head hands on may follow it -
    /// StateUIHead bringing the host with the same trait.
    private func declaresHead(_ manifest: String, of name: String, for host: String) -> Bool {
        manifest.contains("name: \"\(name)\(host)\"")
            && manifest.contains(".package(name: \"\(name)UI\", path: \"../..\", traits: [\"\(host)\"")
            && manifest.contains(".package(name: \"StateUIHead\", path: \"../../../../lib/StateUI.Head\", traits: [\"\(host)\"])")
            && manifest.contains(".product(name: \"StateUIHead\", package: \"StateUIHead\")")
    }

    /// Every host is Swift, and code in a platform's own language is a relay
    /// beneath one - Java through JNI, C++ behind a C ABI. No C# source, .NET
    /// project or solution stands in the tree: there is no host for it.
    func testNoDotNetProjectStandsInTheTree() throws {
        // Build output never: Gradle's `build/`, the extension's packages and
        // its compiled code besides what `entersSources` leaves out.
        let entered = { (relative: String) -> Bool in
            SourceTree.entersSources(relative)
                && !["node_modules", "build", "out"].contains(SourceTree.name(of: relative))
        }
        let found = try SourceTree.files(under: SourceTree.repository, entering: entered).filter { path in
            [".cs", ".csproj", ".props", ".targets", ".sln", ".slnx"].contains { path.hasSuffix($0) }
        }

        XCTAssertEqual(found, [], "a .NET source or project with no host to build it")
    }

    /// The core's tests assert on the patch by the rule it keeps; none keeps a
    /// stored copy of one to compare with, so `lib/StateUI/Core/Tests` holds Swift
    /// alone.
    func testTheCoreTestsKeepNoStoredCopyOfAPatch() throws {
        let root = SourceTree.repository.appendingPathComponent("lib/StateUI/Core/Tests")
        let files = try SourceTree.files(under: root, entering: SourceTree.entersSources)

        XCTAssertGreaterThan(files.count, 50, "the walk read almost nothing")
        XCTAssertEqual(files.filter { !$0.hasSuffix(".swift") }, [], "a stored file beside the tests")
    }

    /// A host calls the library in Swift, in its own process, so the library
    /// exports no C function: a `@_cdecl` in its sources is a door no host
    /// opens. An application's one is its Android head's `JNI_OnLoad`, which
    /// Android calls by name.
    func testTheLibraryExportsNoCFunction() throws {
        var read = 0

        for (path, text) in try SourceTree.allSources() {
            read += 1
            let code = text.split(separator: "\n", omittingEmptySubsequences: false)
                .map { $0.drop(while: { $0 == " " }) }
                .filter { !$0.hasPrefix("//") }
                .joined(separator: "\n")

            XCTAssertFalse(code.contains("@_cdecl(\""), "\(path) exports a C function")
        }

        XCTAssertGreaterThan(read, 100, "the walk read almost nothing")
    }

    /// A Java array of strings is made by `Java.strings`, which lets each string go once it stands in the array: an
    /// array of strings each still held as a local reference fills the native frame - an ItemsView's fifty thousand
    /// identities in a frame of sixty-four. Design: docs/design/platforms/android/jni.md#local-references
    func testAnAndroidStringArrayHoldsNoStringOfItsOwn() throws {
        let host = SourceTree.repository.appendingPathComponent("lib/StateUI/StateUI.Android")
        var made: [String] = []
        for folder in ["Sources", "Tests/Sources"] {
            let sources = host.appendingPathComponent(folder)
            for path in try SourceTree.files(under: sources, entering: SourceTree.entersSources)
            where path.hasSuffix(".swift") {
                let text = try String(contentsOf: sources.appendingPathComponent(path), encoding: .utf8)
                if text.contains("Java.array(of: JavaAPI.string") { made.append("\(folder)/\(path)") }
            }
        }
        XCTAssertEqual(made, [], "each makes its array by Java.strings")
    }

    /// The Android Views host is a Swift package beside AppKit's, with its Java
    /// layer, its tests in a package of their own and the script that records
    /// its marks; and every native method the Java layer declares is
    /// one the host registers, by name - one left out is found only on a
    /// device, as an `UnsatisfiedLinkError`.
    func testTheAndroidViewsHostIsAHostPackageBesideAppKit() throws {
        let repository = SourceTree.repository
        let host = "lib/StateUI/StateUI.Android"
        for relative in [
            "\(host)/Package.swift", "\(host)/Tests/Package.swift",
            "\(host)/Tests/Platforms/Android/build.gradle.kts",
            "\(host)/Java/stateui/android/StateUIActivity.java",
        ] {
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: repository.appendingPathComponent(relative).path),
                "missing \(relative)")
        }

        func names(_ pattern: String, in relative: String) throws -> Set<String> {
            let text = try String(contentsOf: repository.appendingPathComponent(relative), encoding: .utf8)
            let expression = try NSRegularExpression(pattern: pattern)
            return Set(expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
                Range($0.range(at: 1), in: text).map { String(text[$0]) }
            })
        }

        let declared = try names(#"static native \w+ (\w+)\("#, in: "\(host)/Java/stateui/android/StateUIHost.java")
        let registered = try names(
            #"\("(\w+)", "\("#, in: "\(host)/Sources/StateUIAndroid/Runtime/AndroidHost.swift")
        XCTAssertGreaterThan(declared.count, 3, "the walk read almost no native method")
        XCTAssertEqual(declared, registered, "the Java layer and the host disagree on the native methods")
    }

    /// The WinUI 3 host is a Swift package beside the others, with its C++/WinRT
    /// relay as a C++ target of its own;
    /// and every function the relay's header declares is one the relay defines -
    /// a declaration with nothing behind it is found only when a head links.
    func testTheWinUIHostIsAHostPackageBesideTheOthers() throws {
        let repository = SourceTree.repository
        let host = "lib/StateUI/StateUI.WinUI"
        let relay = "\(host)/Sources/CStateUIWinUI"
        for relative in [
            "\(host)/Package.swift", "\(relay)/include/CStateUIWinUI.h",
        ] {
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: repository.appendingPathComponent(relative).path),
                "missing \(relative)")
        }

        func names(_ pattern: String, in texts: [String]) throws -> Set<String> {
            let expression = try NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
            return Set(texts.flatMap { text in
                expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
                    Range($0.range(at: 1), in: text).map { String(text[$0]) }
                }
            })
        }

        let header = try String(
            contentsOf: repository.appendingPathComponent("\(relay)/include/CStateUIWinUI.h"), encoding: .utf8)
        let sources = try SourceTree.files(under: repository.appendingPathComponent(relay), entering: { _ in true })
            .filter { $0.hasSuffix(".cpp") }
            .map { try String(contentsOf: repository.appendingPathComponent("\(relay)/\($0)"), encoding: .utf8) }
        let declared = try names(#"^[\w ]+\*? ?(stateui_winui_\w+)\("#, in: [header])
        let defined = try names(#"^extern "C" [\w ]+\*? ?(stateui_winui_\w+)\("#, in: sources)
        XCTAssertGreaterThan(declared.count, 10, "the walk read almost no function of the relay")
        XCTAssertEqual(
            declared.symmetricDifference(defined).sorted(), [],
            "declared by the relay's header or defined by its sources, and not both")
    }

    /// EVERY PACKAGE OF THE LIBRARY'S TAKES THE MODEL'S MODULE BY ITS OWN PRODUCT: where an application's models take it too,
    /// Swift Build makes one library of it for the process, and a package that had it through StateUI alone finds none of its
    /// symbols. An application says nothing: its head brings it. On Windows it shares none, so StateUI's library is the one
    /// carrying it, and a package taking the product beside it links two.
    /// Design: docs/design/foundation/c-library.md#one-copy-in-a-process
    func testEveryPackageOfTheLibraryTakesTheModelsModuleItself() throws {
        let library = SourceTree.repository.appendingPathComponent("lib")
        let product = ".product(name: \"StateUIFoundation\", package: \"StateUIRoot\""
        var wrong: [String] = []
        var read = 0
        for file in try SourceTree.files(under: library, entering: SourceTree.entersSources) where file.hasSuffix("Package.swift") {
            let manifest = try String(contentsOf: library.appendingPathComponent(file), encoding: .utf8)
            guard manifest.contains("package: \"StateUIRoot\"") else { continue }
            read += 1
            let takes = manifest.contains(product)
            let bundled = ["WinUI", "AppKit", "UIKit", "StateUI.Apple"].contains { file.contains($0) }
            let right: Bool
            if bundled {
                right = !takes && manifest.contains(".product(name: \"StateUI\", package: \"StateUIRoot\"")
            } else if manifest.contains(".windows") {
                right = takes && manifest.contains("condition: .when(platforms: sharingModules)")
                    && manifest.contains("let sharingModules: [Platform] = [.linux, .android, .wasi]")
            } else {
                right = takes
            }
            if !right { wrong.append(file) }
        }
        XCTAssertGreaterThan(read, 12, "the walk read almost no package")
        XCTAssertEqual(wrong, [], "a package takes the module of the model's types where a process would hold none, or two")
    }

    /// No C++ exception leaves the WinUI relay: every function it gives Swift catches whatever its body throws -
    /// WinUI's, the standard library's, any other - and says it on the host's log, since an exception crossing the C
    /// boundary ends the process where nobody can say why.
    func testNoCppExceptionLeavesTheRelay() throws {
        let relay = SourceTree.repository.appendingPathComponent("lib/StateUI/StateUI.WinUI/Sources/CStateUIWinUI")
        var open: [String] = []
        var functions = 0
        for file in try SourceTree.files(under: relay, entering: { _ in true }) where file.hasSuffix(".cpp") {
            let text = try String(contentsOf: relay.appendingPathComponent(file), encoding: .utf8)
            for function in Self.cFunctions(in: text) {
                functions += 1
                if !function.body.contains("catch (...)") { open.append("\(file): \(function.name)") }
            }
        }

        XCTAssertGreaterThan(functions, 150, "the walk read the relay's functions")
        XCTAssertEqual(open, [], "a C function of the relay lets an exception out")
    }

    /// No exception leaves a handler the relays give WinUI either: WinUI calls it from its own loop, and one leaving
    /// it is stowed and ends the process (a window's activation read as UI Automation closed it, 0xc000027b). Every
    /// handler goes through `guarded` - a lambda, an object's member, a static event's - and every override WinUI
    /// calls (`OnLaunched`) catches what its body throws.
    func testNoCppExceptionLeavesARelaysHandler() throws {
        // A Win32 enumeration's callback runs inside the call that enumerates, not from WinUI's loop.
        let bare = try NSRegularExpression(
            pattern: #"(?<!\w)(?!Enum\w*Windows\()[A-Z]\w*\(\s*(winrt::auto_revoke,\s*)?(\[|\{\s*(this|get_weak\(\))\s*,)"#)
        let override = try NSRegularExpression(pattern: #"void On[A-Z]\w*\([^)]*\)\s*\{"#)
        var open: [String] = []
        var overrides = 0
        for folder in ["lib/StateUI/StateUI.WinUI/Sources/CStateUIWinUI", "lib/Backends/WebView.WinUI/Relay"] {
            let root = SourceTree.repository.appendingPathComponent(folder)
            for name in try FileManager.default.contentsOfDirectory(atPath: root.path) where name.hasSuffix(".cpp") {
                let text = try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
                let line = { (range: NSRange) in text[..<Range(range, in: text)!.lowerBound].filter { $0 == "\n" }.count + 1 }
                for match in bare.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    open.append("\(name):\(line(match.range))")
                }
                for match in override.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    overrides += 1
                    if !Self.block(in: text, openingAt: Range(match.range, in: text)!.upperBound).contains("catch (...)") {
                        open.append("\(name):\(line(match.range))")
                    }
                }
            }
        }
        XCTAssertGreaterThan(overrides, 0, "the walk read no override")
        XCTAssertEqual(open, [], "a handler WinUI calls is not guarded")
    }

    /// The block whose opening brace stands just before `start`: its text up to its closing brace.
    private static func block(in text: String, openingAt start: String.Index) -> Substring {
        var depth = 1
        var index = start
        while index < text.endIndex, depth > 0 {
            if text[index] == "{" { depth += 1 } else if text[index] == "}" { depth -= 1 }
            index = text.index(after: index)
        }
        return text[start..<index]
    }

    /// Each `extern "C"` function `text` defines: its name, and its body - braces counted outside words, letters and
    /// comments.
    private static func cFunctions(in text: String) -> [(name: String, body: String)] {
        let characters = Array(text)
        let opener = Array("extern \"C\" ")
        var found: [(name: String, body: String)] = []
        var at = 0
        while at + opener.count <= characters.count {
            guard Array(characters[at..<at + opener.count]) == opener, at == 0 || characters[at - 1] == "\n" else {
                at += 1
                continue
            }
            guard let open = characters[at...].firstIndex(of: "(") else { break }
            let name = String(characters[at..<open]).split(separator: " ").last.map(String.init) ?? "?"
            guard let start = characters[open...].firstIndex(where: { $0 == "{" || $0 == ";" }),
                  characters[start] == "{"
            else {
                at = open
                continue
            }
            var depth = 0
            var index = start
            while index < characters.count {
                switch characters[index] {
                case "\"", "'":
                    let quote = characters[index]
                    index += 1
                    while index < characters.count, characters[index] != quote {
                        index += characters[index] == "\\" ? 2 : 1
                    }
                case "/" where index + 1 < characters.count && characters[index + 1] == "/":
                    while index < characters.count, characters[index] != "\n" { index += 1 }
                case "{": depth += 1
                case "}": depth -= 1
                default: break
                }
                if depth == 0 { break }
                index += 1
            }
            found.append((name, String(characters[start...min(index, characters.count - 1)])))
            at = index
        }
        return found
    }

    /// A WinRT object a WinUI relay keeps for the process beside WinUI is made with `new` and never destroyed: a
    /// static one is destroyed as the process exits, after WinUI is gone, and Windows ends the process there (a
    /// display watcher did, `RaiseFailFastException` in Microsoft.UI.Windowing.dll on every window's close). The
    /// test thread's WinUI itself - its dispatcher, application and XAML manager - is destroyed then, which is its
    /// shutdown; kept past it, the process ends in an access violation.
    func testTheWinUIRelaysDestroyNoWinRTObjectAtExit() throws {
        let kept = try NSRegularExpression(
            pattern: #"^\s+static\s+(const\s+)?(auto|winrt::|xaml::|controls::|media::|power::)(?!.*\bnew\b)"#,
            options: [.anchorsMatchLines])
        var found: [String] = []
        for folder in ["lib/StateUI/StateUI.WinUI/Sources/CStateUIWinUI", "lib/Backends/WebView.WinUI/Relay"] {
            let root = SourceTree.repository.appendingPathComponent(folder)
            for name in try FileManager.default.contentsOfDirectory(atPath: root.path) where name.hasSuffix(".cpp") {
                let text = try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
                for match in kept.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                    let at = Range(match.range, in: text)!.lowerBound
                    let line = text[at...].prefix { $0 != "\n" }
                    guard !Self.winUIItself.contains(where: { line.contains($0) }) else { continue }
                    found.append("\(name):\(text[..<at].filter { $0 == "\n" }.count + 1)")
                }
            }
        }
        XCTAssertEqual(found.sorted(), [], "a WinRT object destroyed at exit")
    }

    /// What makes the test thread's WinUI, which shuts down as its statics are destroyed.
    private static let winUIItself = [
        "DispatcherQueueController::CreateOnCurrentThread", "make<StateUIApplication>",
        "WindowsXamlManager::InitializeForCurrentThread",
    ]

    /// What a backend's engine needs beside a WinUI application is the backend's to declare, and only an
    /// application linking it gets it: the web view's backend declares WebView2's files in its
    /// `Packaging/runtime.txt`, which the stateui tool lays.
    func testAWinUIBackendDeclaresItsOwnFilesBesideTheApplication() throws {
        let repository = SourceTree.repository
        let declaration = repository.appendingPathComponent("lib/Backends/WebView.WinUI/Packaging/runtime.txt")
        let text = (try? String(contentsOf: declaration, encoding: .utf8)) ?? ""
        XCTAssertTrue(text.contains("WebView2Loader.dll"), "the web view's backend declares no loader")
    }

    /// Every WINUI HEAD is the executable of its own package, `Platforms/WinUI`, linked as a windowed application -
    /// started by itself it opens no console - whose main names the application to the host and hands it the
    /// thread.
    func testEveryWinUIHeadRunsTheApplicationsModule() throws {
        var heads = 0

        for application in try SourceTree.applications() {
            let head = application.appendingPathComponent("Platforms/WinUI")
            guard FileManager.default.fileExists(atPath: head.path) else { continue }
            heads += 1
            let name = application.lastPathComponent
            func text(_ relative: String) throws -> String {
                try String(contentsOf: application.appendingPathComponent(relative), encoding: .utf8)
            }

            XCTAssertTrue(
                declaresHead(try text("Platforms/WinUI/Package.swift"), of: name, for: "WinUI"),
                "\(name)'s Platforms/WinUI/Package.swift declares no WinUI head")

            let entry = try text("Platforms/WinUI/main.swift")
            for shape in ["import StateUIWinUI", "\(name)App.register()", "WinUIHost.run("] {
                XCTAssertTrue(entry.contains(shape), "\(name)'s WinUI head does not say \(shape)")
            }
        }

        XCTAssertGreaterThan(heads, 0, "no WinUI head found")
    }

    /// The conformance suite is a package of its own that links the one StateUI runtime as
    /// its product, and none of its sources names a toolkit: what it asserts is what executing the contract does, on
    /// every host.
    func testTheConformanceSuiteNamesNoToolkit() throws {
        let package = SourceTree.repository.appendingPathComponent("lib/StateUI/StateUI.Conformance")
        let manifest = try String(contentsOf: package.appendingPathComponent("Package.swift"), encoding: .utf8)
        XCTAssertTrue(manifest.contains(#".product(name: "StateUI", package: "StateUIRoot")"#), "StateUI linked as a product")
        XCTAssertFalse(manifest.contains(#"dependencies: ["StateUI"]"#), "a second StateUI runtime")

        let sources = package.appendingPathComponent("Sources")
        let files = try SourceTree.files(under: sources, entering: { _ in true }).filter { $0.hasSuffix(".swift") }
        XCTAssertGreaterThan(files.count, 10, "the walk read almost nothing")
        let toolkit = try NSRegularExpression(
            pattern: #"GTK|WinUI|AppKit|UIKit|Android|\bNS[A-Z]\w+|\bgtk_|\badw_|stateui_winui_|Java\b"#)
        for file in files {
            let text = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
            for match in toolkit.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let line = text[..<Range(match.range, in: text)!.lowerBound].split(separator: "\n", omittingEmptySubsequences: false).count
                XCTFail("\(file):\(line) names a toolkit: \((text as NSString).substring(with: match.range))")
            }
        }
    }

    /// Every host whose suite runs the conformance cases runs every family of them - one a contract, whole or in
    /// every one of its parts: a family one host leaves out is a column of the dictionary that host silently never
    /// marks.
    func testEveryHostRunsEveryConformanceFamily() throws {
        let repository = SourceTree.repository
        let cases = repository.appendingPathComponent("lib/StateUI/StateUI.Conformance/Sources/Contract")
        let family = try NSRegularExpression(pattern: #"public enum (\w+): ConformanceFamily"#)
        var families: Set<String> = []
        for file in try SourceTree.files(under: cases, entering: { _ in true }) {
            let text = try String(contentsOf: cases.appendingPathComponent(file), encoding: .utf8)
            for match in family.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                families.insert((text as NSString).substring(with: match.range(at: 1)))
            }
        }
        XCTAssertGreaterThanOrEqual(families.count, 70, "the walk found almost no family")

        let lib = repository.appendingPathComponent("lib")
        let runners = try SourceTree.files(
            under: lib, entering: { !$0.contains(".build") && !$0.hasPrefix("StateUI/Core/") })
            .filter { $0.hasSuffix("ConformanceTests.swift") }
        XCTAssertFalse(runners.isEmpty, "no host runs the conformance cases")
        for runner in runners {
            let text = try String(contentsOf: lib.appendingPathComponent(runner), encoding: .utf8)
            for name in families.sorted() {
                let part = try NSRegularExpression(
                    pattern: #"conform\(\#(name)\.self, part: Conformance\.Part\((\d+), of: (\d+)\)\)"#)
                let parts = part.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
                    (Int((text as NSString).substring(with: match.range(at: 1))) ?? 0,
                     Int((text as NSString).substring(with: match.range(at: 2))) ?? 0)
                }
                if parts.isEmpty, !text.contains("conform(\(name).self)") {
                    XCTFail("\(runner) does not run the family \(name)")
                } else if let count = parts.first?.1, Set(parts.map(\.0)) != Set(1...count) || parts.contains(where: { $0.1 != count }) {
                    XCTFail("\(runner) runs the family \(name) in parts that are not each of 1 to \(count)")
                }
            }
        }
    }

    /// The GTK 4 host is a Swift package beside the others, Swift alone over GTK's C API: its C modules are
    /// the system's headers and nothing else - each a module map and one header: one including libadwaita's and
    /// GLib's watch of a file descriptor, and naming GLib's flags, each under a name of the host's, the other
    /// libsoup's.
    func testTheGTKHostIsSwiftAloneOverGTKsCAPI() throws {
        let repository = SourceTree.repository
        let host = "lib/StateUI/StateUI.GTK"
        let module = "\(host)/Sources/CStateUIGTK"
        for relative in ["\(host)/Package.swift"] {
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: repository.appendingPathComponent(relative).path),
                "missing \(relative)")
        }

        let files = try SourceTree.files(under: repository.appendingPathComponent(module), entering: { _ in true })
        XCTAssertEqual(files.sorted(), ["CStateUIGTK.h", "module.modulemap"], "the C module holds more than the headers")

        let header = try String(contentsOf: repository.appendingPathComponent("\(module)/CStateUIGTK.h"), encoding: .utf8)
        let code = header.split(separator: "\n").filter { !$0.hasPrefix("//") && !$0.isEmpty }
        let includes = code.prefix { $0.hasPrefix("#include") }
        XCTAssertEqual(includes, ["#include <adwaita.h>", "#include <glib-unix.h>"], "the system's headers alone")
        // A flag GLib 2.86 hides from Swift, typed as GLib's own and given its value: nothing of the host's.
        let flag = try Regex(#"^static const G[A-Za-z]+ STATEUI_[A-Z_]+ = G_[A-Z_]+;$"#)
        XCTAssertEqual(
            code.dropFirst(includes.count).filter { (try? flag.wholeMatch(in: String($0))) == nil }, [],
            "the header declares something of its own")

        let soup = "\(host)/Sources/CStateUISoup"
        let soupFiles = try SourceTree.files(under: repository.appendingPathComponent(soup), entering: { _ in true })
        XCTAssertEqual(soupFiles.sorted(), ["CStateUISoup.h", "module.modulemap"], "libsoup's module holds more")
        let soupHeader = try String(
            contentsOf: repository.appendingPathComponent("\(soup)/CStateUISoup.h"), encoding: .utf8)
        XCTAssertEqual(
            soupHeader.split(separator: "\n").filter { !$0.hasPrefix("//") && !$0.isEmpty }, ["#include <libsoup/soup.h>"],
            "libsoup's headers alone")
    }

    /// Every GTK HEAD is the executable of its own package, `Platforms/GTK`, whose main names the application to the
    /// host and hands it the thread under the application's name.
    func testEveryGTKHeadRunsTheApplicationsModule() throws {
        var heads = 0

        for application in try SourceTree.applications() {
            let head = application.appendingPathComponent("Platforms/GTK")
            guard FileManager.default.fileExists(atPath: head.path) else { continue }
            heads += 1
            let name = application.lastPathComponent
            func text(_ relative: String) throws -> String {
                try String(contentsOf: application.appendingPathComponent(relative), encoding: .utf8)
            }

            XCTAssertTrue(
                declaresHead(try text("Platforms/GTK/Package.swift"), of: name, for: "GTK"),
                "\(name)'s Platforms/GTK/Package.swift declares no GTK head")

            let entry = try text("Platforms/GTK/main.swift")
            for shape in ["import StateUIGTK", "\(name)App.register()", "GTKHost.run()"] {
                XCTAssertTrue(entry.contains(shape), "\(name)'s GTK head does not say \(shape)")
            }
        }

        XCTAssertGreaterThan(heads, 0, "no GTK head found")
    }

    /// Every ANDROID HEAD is a library Android loads, the product of its own package, `Platforms/Android`, its Swift
    /// in `Swift/`: its Gradle build, an Android manifest naming the host's activity - or one extending it - and the
    /// head's library, and a `JNI_OnLoad` that names the application to the host.
    func testEveryAndroidHeadLoadsTheApplicationsModule() throws {
        var heads = 0

        for application in try SourceTree.applications() {
            let head = application.appendingPathComponent("Platforms/Android")
            guard FileManager.default.fileExists(atPath: head.path) else { continue }
            heads += 1
            let name = application.lastPathComponent
            func text(_ relative: String) throws -> String {
                try String(contentsOf: application.appendingPathComponent(relative), encoding: .utf8)
            }

            let headManifest = try text("Platforms/Android/Package.swift")
            XCTAssertTrue(
                declaresHead(headManifest, of: name, for: "Android") && headManifest.contains("path: \"Swift\""),
                "\(name)'s Platforms/Android/Package.swift declares no Android head of Swift/")

            // The host's activity, or one of the application's own Java that extends it.
            let android = try text("Platforms/Android/AndroidManifest.xml")
            let activity = android.components(separatedBy: "<activity").dropFirst().first?
                .components(separatedBy: "android:name=\"").dropFirst().first?
                .components(separatedBy: "\"").first ?? ""
            if activity != "stateui.android.StateUIActivity" {
                let source = "Platforms/Android/Java/" + activity.replacingOccurrences(of: ".", with: "/") + ".java"
                XCTAssertTrue(
                    (try? text(source))?.contains("extends StateUIActivity") == true,
                    "\(name)'s activity \(activity) is neither the host's nor one extending it")
            }
            XCTAssertTrue(android.contains("android:value=\"\(name)Android\""))

            let entry = try text("Platforms/Android/Swift/\(name)Android.swift")
            for shape in ["@_cdecl(\"JNI_OnLoad\")", "\(name)App.register()", "AndroidHost.load("] {
                XCTAssertTrue(entry.contains(shape), "\(name)'s Android head does not say \(shape)")
            }

            XCTAssertTrue(try text("Platforms/Android/build.gradle.kts").contains("stated(\"stateui.libraries\")"))
        }

        XCTAssertGreaterThan(heads, 0, "no Android head found")
    }

    /// The code every host runs names no host. Swift written for one host alone
    /// stands under the condition named for it - `#if APPKIT`, which every
    /// AppKit build of an application defines; see the two tests below - and
    /// Swift for several, under their conditions joined, `#if APPKIT || GTK`.
    /// Such a block, up to its `#else` or `#endif`, is the one place the
    /// library and each application's `Sources/` may name those hosts. A host
    /// with no builds any more is named nowhere, under no condition.
    ///
    /// The words are assembled here so this guard does not find itself.
    func testTheSharedSourcesNameAHostOnlyUnderItsCondition() throws {
        let repository = SourceTree.repository
        var roots = [repository.appendingPathComponent("lib/StateUI/Core/Sources")]
        let apps = try FileManager.default.contentsOfDirectory(
            at: repository.appendingPathComponent("apps"), includingPropertiesForKeys: nil)
        roots += apps.map { $0.appendingPathComponent("Sources") }

        var offenders: [String] = []
        for (word, conditioned) in [("app" + "kit", true), ("win" + "ui", true), ("gt" + "k", true), ("ma" + "ui", false)] {
            // A block for this host: its condition alone, or joined with other hosts' by `||`, opened by `#if`
            // or by the `#elseif` of another host's block.
            func opens(_ directive: String) -> Bool {
                let condition: Substring
                if directive.hasPrefix("#if ") { condition = directive.dropFirst(4) }
                else if directive.hasPrefix("#elseif ") { condition = directive.dropFirst(8) }
                else { return false }
                return condition.components(separatedBy: "||")
                    .map { $0.trimmingCharacters(in: .whitespaces) }.contains(word.uppercased())
            }
            for root in roots {
                guard let walk = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
                else { continue }

                for case let file as URL in walk where file.pathExtension == "swift" {
                    let text = try String(contentsOf: file, encoding: .utf8)
                    // Zero outside the condition's block, one directly inside
                    // it, more inside a block nested in it.
                    var depth = 0
                    for (number, line) in text.split(separator: "\n", omittingEmptySubsequences: false)
                        .enumerated() {
                        let directive = line.trimmingCharacters(in: .whitespaces)
                        if depth > 0 {
                            if directive.hasPrefix("#if") {
                                depth += 1
                            } else if directive.hasPrefix("#endif") {
                                depth -= 1
                            } else if depth == 1 && directive.hasPrefix("#else") {
                                // What follows is compiled for every other host - or for this one again.
                                depth = conditioned && opens(directive) ? 1 : 0
                            }
                            continue
                        }

                        if conditioned && opens(directive) {
                            depth = 1
                        } else if line.lowercased().contains(word) {
                            let relative = String(file.path.dropFirst(repository.path.count + 1))
                            offenders.append("\(relative):\(number + 1)")
                        }
                    }
                }
            }
        }

        XCTAssertEqual(offenders, [], "these name a host in code every host runs")
    }

    /// Every application DEFINES ITS HOST'S CONDITION IN ITS MANIFEST, for
    /// every module it compiles, exactly when a build enables that host's trait.
    ///
    /// One trait says it - the AppKit head enables `AppKit` on the application,
    /// which compiles the code under `#if APPKIT` - so a build and an editor that
    /// enable it agree, and the editor completes that code like any other. The
    /// flag `-Xswiftc -DAPPKIT` is refused wherever a build is written down: a
    /// second spelling of the same switch is how the two drift apart.
    func testEveryApplicationDefinesItsHostsConditionInItsManifest() throws {
        let repository = SourceTree.repository
        func text(_ relative: String) throws -> String {
            try String(contentsOf: repository.appendingPathComponent(relative), encoding: .utf8)
        }

        for app in try SourceTree.applications() {
            let relative = "apps/\(app.lastPathComponent)/Package.swift"
            let manifest = try text(relative)

            for shape in [
                "traits: Set(hosts.map { Trait(name: $0) })", ".define($0.uppercased(), .when(traits: [$0]))",
            ] {
                XCTAssertTrue(manifest.contains(shape), "\(relative) does not say \(shape)")
            }

            // No module is left compiling without it.
            let settings = manifest.components(separatedBy: "swiftSettings:").dropFirst()
            XCTAssertFalse(settings.isEmpty, "\(relative) declares no target")
            for setting in settings {
                XCTAssertTrue(
                    setting.trimmingCharacters(in: .whitespaces).hasPrefix("settings"),
                    "\(relative) compiles a module with settings of its own")
            }
        }

        XCTAssertFalse(
            try text(".vscode/tasks.json").contains("\"-DAPPKIT\""),
            ".vscode/tasks.json still gives -DAPPKIT, which the manifest now defines")
    }

    /// Every build of an application's AppKit head BUILDS THE HEAD'S PACKAGE.
    ///
    /// The application's own package declares no head, so its portable suite
    /// compiles no part of one host's half: a build asking it for the head's
    /// product asks for one it never declared. A task builds the head through
    /// the tool, which names the host, or by its package, `Platforms/AppKit`.
    func testEveryAppKitBuildBuildsTheHeadsPackage() throws {
        let repository = SourceTree.repository
        func text(_ relative: String) throws -> String {
            try String(contentsOf: repository.appendingPathComponent(relative), encoding: .utf8)
        }

        let tasks = try text(".vscode/tasks.json").components(separatedBy: "\"label\"").filter { $0.contains("(AppKit,") }

        XCTAssertFalse(tasks.isEmpty, ".vscode/tasks.json builds no AppKit head")

        for task in tasks {
            XCTAssertTrue(
                (task.contains("\"command\": \"stateui\"") && task.contains("\"--host\", \"appkit\""))
                    || task.contains("/Platforms/AppKit\""),
                ".vscode/tasks.json builds an AppKit head but not by its package")
        }
    }

    func testPublishedWebAppsHaveDistinctIconsRelativeToTheirPages() throws {
        var icons = Set<Data>()
        for name in ["Gallery", "Aura", "PackLight"] {
            let app = SourceTree.repository.appendingPathComponent("apps/\(name)")
            let head = app.appendingPathComponent("Platforms/Web/Page/head.html")
            let html = try String(contentsOf: head, encoding: .utf8)
            let links = html.matches(of: /<link\b[^>]*\brel="icon"[^>]*>/)
            XCTAssertEqual(links.count, 1, name)
            guard let tag = links.first else { continue }
            let href = try XCTUnwrap(tag.output.firstMatch(of: /href="\.\/(Images\/[\w.-]+)"/), name)
            let icon = try Data(contentsOf: app.appendingPathComponent("Resources/\(href.1)"))
            XCTAssertFalse(icon.isEmpty, name)
            XCTAssertTrue(icons.insert(icon).inserted, "\(name) shares another demo's tab icon")
        }
    }

    /// Every Android head shows the application's icon: the launcher's adaptive icon, drawn from
    /// `Resources/AppIcon` - the ground and the mark - as the head is built, and named in its manifest.
    func testEveryAndroidHeadShowsTheApplicationsIcon() throws {
        var heads = 0

        for application in try SourceTree.applications() {
            let head = application.appendingPathComponent("Platforms/Android")
            guard FileManager.default.fileExists(atPath: head.path) else { continue }
            heads += 1
            let name = application.lastPathComponent

            let manifest = try String(contentsOf: head.appendingPathComponent("AndroidManifest.xml"), encoding: .utf8)
            for shape in ["android:icon=\"@mipmap/appicon\"", "android:roundIcon=\"@mipmap/appicon\""] {
                XCTAssertTrue(manifest.contains(shape), "\(name)'s Android manifest does not say \(shape)")
            }
            let gradle = try String(contentsOf: head.appendingPathComponent("build.gradle.kts"), encoding: .utf8)
            XCTAssertTrue(gradle.contains("res.srcDir(stated(\"stateui.res\"))"), "\(name)'s head takes no drawn icon")
            for artwork in ["appicon_bkg.svg", "appicon_mark.svg"] {
                XCTAssertTrue(
                    FileManager.default.fileExists(
                        atPath: application.appendingPathComponent("Resources/AppIcon/\(artwork)").path),
                    "\(name) has no Resources/AppIcon/\(artwork) to draw its Android icon from")
            }
        }

        XCTAssertGreaterThan(heads, 0, "no Android head found")
    }

    /// Every Android head may read the network: the host reports it to the application's views, and a head
    /// whose manifest does not ask reports it unknown for good, with nothing said anywhere.
    func testEveryAndroidHeadMayReadTheNetwork() throws {
        let permission = "<uses-permission android:name=\"android.permission.ACCESS_NETWORK_STATE\" />"
        let heads = try SourceTree.applications().map { $0.appendingPathComponent("Platforms/Android") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            + [SourceTree.repository.appendingPathComponent("lib/StateUI/StateUI.Android/Tests/Platforms/Android")]

        XCTAssertGreaterThan(heads.count, 1, "no Android head found")
        for head in heads {
            let manifest = try String(contentsOf: head.appendingPathComponent("AndroidManifest.xml"), encoding: .utf8)
            XCTAssertTrue(manifest.contains(permission), "\(head.path) does not ask for ACCESS_NETWORK_STATE")
        }
    }

    /// Every application's AppKit head shows its icon on macOS's icon grid
    /// wherever it is started: what builds a head lays the application's
    /// artwork beside the program, where the host reads it, and the head finds
    /// none itself.
    ///
    /// A macOS icon is a 1024 canvas whose body is an 824-point rounded square
    /// 100 points in: artwork drawn edge to edge stands larger in the Dock than
    /// every icon beside it. And a head finding its artwork from where it was
    /// started, or from its source file, finds none where it was not built.
    func testEveryAppKitHeadShowsAnIconOnTheMacGridWhereverItIsStarted() throws {
        let applications = try SourceTree.applications()
        let icon = "Resources/AppIcon/appicon_macos.svg"
        var heads = 0

        for application in applications {
            let head = application.appendingPathComponent("Platforms/AppKit/main.swift")
            guard FileManager.default.fileExists(atPath: head.path) else { continue }
            heads += 1

            let relative = application.path.replacingOccurrences(of: SourceTree.repository.path + "/", with: "")
            let text = try String(contentsOf: head, encoding: .utf8)

            XCTAssertFalse(
                text.contains("currentDirectoryPath") || text.contains("#filePath"),
                "\(relative)'s AppKit head finds its artwork itself")

            let artwork = try String(contentsOf: application.appendingPathComponent(icon), encoding: .utf8)
            XCTAssertTrue(
                artwork.contains("viewBox=\"0 0 1024 1024\"")
                    && artwork.contains("x=\"100\" y=\"100\" width=\"824\" height=\"824\""),
                "\(relative)/\(icon) is not on macOS's icon grid: an 824 body, 100 in, on a 1024 canvas")
        }

        // Every bundle's .icns is drawn from this artwork and carries the pictures: AppKitBundleTests prove it.
        XCTAssertGreaterThan(heads, 1, "no AppKit head found")
    }

    /// Every application's GTK head has its icon on GNOME's icon grid, which the run script installs, with the
    /// desktop's entry, under the application's ID - the name GNOME finds a window's icon by.
    ///
    /// A GNOME app icon is a 128 canvas whose square body is 96 pixels, 16 in from each side, on a base 4
    /// pixels deep: artwork drawn edge to edge stands larger than every icon beside it.
    func testEveryGTKHeadShowsAnIconOnTheGNOMEGrid() throws {
        let icon = "Resources/AppIcon/appicon_gnome.svg"
        var heads = 0

        for application in try SourceTree.applications() {
            guard FileManager.default.fileExists(
                atPath: application.appendingPathComponent("Platforms/GTK/main.swift").path)
            else { continue }
            heads += 1

            let relative = application.path.replacingOccurrences(of: SourceTree.repository.path + "/", with: "")
            let artwork = try String(contentsOf: application.appendingPathComponent(icon), encoding: .utf8)
            XCTAssertTrue(
                artwork.contains("viewBox=\"0 0 128 128\"")
                    && artwork.contains("x=\"16\" y=\"12\" width=\"96\" height=\"96\""),
                "\(relative)/\(icon) is not on GNOME's icon grid: a 96 body, 16 in, on a 128 canvas")
        }

        XCTAssertGreaterThan(heads, 1, "no GTK head found")
    }

    func testGalleryOwnsItsAcceptanceTests() {
        let repository = SourceTree.repository

        XCTAssertTrue(FileManager.default.fileExists(
            atPath: repository.appendingPathComponent("apps/Gallery/Tests/GalleryTests").path))
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: repository.appendingPathComponent("lib/Tests").path))
    }
}
