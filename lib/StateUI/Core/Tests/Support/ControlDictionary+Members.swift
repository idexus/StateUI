// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
@_spi(Host) @testable import StateUI

// What a page says of each member for whoever writes it: how it is written, the values it takes, and what it is - read
// from the sources and the recorded API, so no page is behind the code.
// Design: docs/design/contracts/dictionary.md#what-a-member-is
extension ControlDictionary {
    /// How the members of every contract are written and what each is.
    struct MemberWords {
        /// The modifiers that write a property, `.font(size:)`, by the contract's type and the member.
        var written: [String: [String]] = [:]

        /// The members a public initializer writes.
        var initialized: Set<String> = []

        /// The cases of each closed vocabulary, by its name.
        var cases: [String: [String]] = [:]

        /// The public methods, `onItemActivated(_:)`, by the type they stand on and their name.
        var methods: [String: [String]] = [:]

        /// The public properties, by the type they stand on and their name.
        var properties: Set<String> = []

        /// The members read as a key, `\\.layoutFrame`, each with what an element has to be to be read by it.
        var keys: [String: [[String]]] = [:]

        /// The parameters of every public method and initializer, each its label and the rest as recorded, by its name - an
        /// initializer's its type's.
        var signatures: [String: [[(label: String, said: String)]]] = [:]

        /// What `member` is written by where no modifier's body names it: a method of its name - an event's, `on…` - on the
        /// element, on its handle or on a session; else the key it is read by.
        func called(_ member: String, on element: any Contract.Type, isEvent: Bool) -> [String] {
            let contract = element.name
            // A window's, a scene's and the application's own member is a property of its session.
            if properties.contains("\(contract)Session.\(member)") { return ["`\(contract.lowercased()).\(member)`"] }
            let name = isEvent ? "on" + member.prefix(1).uppercased() + member.dropFirst() : member
            for (owner, receiver) in [
                (contract, ""), ("Control", "handle"), ("WindowSession", "window"), ("ApplicationSession", "application"),
                ("SceneSession", "scene"),
            ] {
                guard let method = methods["\(owner).\(name)"]?.first else { continue }
                return ["`\(receiver).\(isEvent ? name : method)`"]
            }
            let isRead = keys[member, default: []].contains { ControlDictionary.answers(element, to: $0) }
            return isRead ? ["read as `\\.\(member)`"] : []
        }
    }

    /// Whether an element of `contract` is each of `asked`, the protocols a key's `Target` has to be: a tier it wears, or what
    /// the element itself is. A tier's own page answers for the views wearing it.
    static func answers(_ contract: any Contract.Type, to asked: [String]) -> Bool {
        var names = Set(contract.worn.map { $0.name })
        if contract is any Tier.Type { names.formUnion(["View", "VisualElement"]) }
        return asked.allSatisfy { asked in
            names.contains(asked == "ParameterizedLayout" ? "Layout" : asked.replacingOccurrences(of: "Properties", with: ""))
        }
    }

    /// The members an application writes by a road no body names: a gesture's setting beside its handler, a report that lands on
    /// the state it was lent, an act behind a session's or a file's own method. By the contract's type and the member.
    static let writtenByAnotherRoad: [String: String] = {
        let font = [
            ("fontSize", "size"), ("fontWeight", "weight"), ("textRole", "role"), ("fontAttributes", "attributes"), ("fontFamily", "family"),
        ].map { ("FontElementContract.\($0)", "`.font(.\($1)(_:))`") }
        let choice = ["options", "icons", "selectedIndex"].map { ("ChoiceElementContract.\($0)", "`Picker(_:selection:label:)`") }
        return Dictionary(uniqueKeysWithValues: font + choice + [
            ("ApplicationContract.currentTime", "`application.clock.now()`"),
            ("ApplicationContract.launchAddress", "`application.launch(_:)`"),
            ("ApplicationContract.launchFile", "`file.launch()`"),
            ("ApplicationContract.persistSceneValue", "`@State(sceneKey:)`"),
            ("ApplicationContract.persistValue", "`@State(persistentKey:)`"),
            ("ApplicationContract.readClipboard", "`application.clipboard.read()`"),
            ("ApplicationContract.readFile", "`file.read()`"),
            ("ApplicationContract.replaceFile", "`file.replaceContents(_:)`"),
            ("ApplicationContract.sendRequest", "`application.send(_:)`"),
            ("ApplicationContract.useAccentColor", "`application.accentColor`"),
            ("ApplicationContract.useTheme", "`application.theme`"),
            ("ApplicationContract.utcOffset", "`application.clock.utcOffset(of:on:)`"),
            ("ApplicationContract.writeClipboard", "`application.clipboard.write(_:)`"),
            ("ClickElementContract.clicked", "`Button(_:action:)`, `Button(action:label:)`; `.onClicked(_:)` on a `Link`"),
            ("ControlContentElementContract.showsContent", "`content:` in the initializer"),
            ("FocusElementContract.isFocusedChanged", "`.isFocused(into:)`"),
            ("IconElementContract.icon", "`Label(_:icon:)` for a control, `.icon(_:)` on a menu or a style, `.pageIcon(_:)` on a page"),
            ("ItemsViewContract.endReachedWithin", "`.onEndReached(within:_:)`"),
            ("ItemsViewContract.items", "in the initializer"),
            ("ItemsViewContract.itemsLayout", "`.layout(_:)`"),
            ("ItemsViewContract.scrollTo", "`handle.scroll(to:alignment:)`"),
            ("ItemsViewContract.selectedItems", "`.selection(_:)`"),
            ("ItemsViewContract.selectionMode", "`.selection(_:)`"),
            ("ItemsViewContract.selectedItemsChanged", "`.selection(_:)` `.onSelectionChanged`"),
            ("KeyboardElementContract.keysTaken", "`.onKeyPressed(_:_:)`"),
            ("LanguageElementContract.language", "`.environment(_:)` with a `Localization`"),
            ("LayoutContract.layout", "in the initializer"),
            ("MapContract.moveToRegion", "`handle.show(_:)`"),
            ("NavigationStackContract.popped", "the path's binding"),
            ("PresentedElementContract.isPresented", "`.sheet(isPresented:)` `.popover(isPresented:)`"),
            ("PresentedElementContract.isPresentedChanged", "the same binding"),
            ("MenuBarContract.order", "`.menuBar(order:_:)`"),
            ("SafeAreaInsetContract.edge", "`.safeAreaInset(edge:spacing:_:)`"),
            ("SafeAreaInsetContract.spacing", "`.safeAreaInset(edge:spacing:_:)`"),
            ("PickerContract.iconSides", "`.iconSide(_:)` on an option's `Label`"),
            ("ScrollEdgeContract.edges", "`.scrollEdge(_:at:)`"),
            ("SidebarViewContract.showsSidebarChanged", "`.showsSidebar(_:)`"),
            ("SplitViewContract.adjustments", "`SplitView(_:layout:content:)`"),
            ("SplitViewContract.resized", "`SplitView(_:layout:content:)`"),
            ("ToolbarGroupContract.barEdge", "`.toolbar(_:_:)`"),
            ("ToolbarGroupContract.pane", "`.placement(_:)`"),
            ("ToolbarGroupContract.position", "`.placement(at:)`"),
            ("ToolbarGroupContract.order", "`.placement(order:)`"),
            ("ToolbarSpacerContract.width", "`Spacer().width(_:)`"),
            ("ViewContract.droppedFileTypes", "`.onDropped(files:_:)`"),
            ("ViewContract.localDragScope", "`.dragValue(_:in:)`"),
            ("ViewContract.longPressDuration", "`.onLongPressed(minimum:_:)`"),
            ("ViewContract.panTouchCount", "`.onPanUpdated(touchCount:_:)`"),
            ("ViewContract.swipeDirections", "`.onSwiped(directions:threshold:_:)`"),
            ("ViewContract.swipeThreshold", "`.onSwiped(directions:threshold:_:)`"),
            ("ViewContract.tapCount", "`.onTapped(count:_:)`"),
            ("VisualElementContract.accessibilityActionPerformed", "`.accessibilityAction(_:_:)`"),
            ("VisualElementContract.accessibilityActions", "`.accessibilityAction(_:_:)`"),
            ("WebViewContract.canGoBackChanged", "`.canGoBack(into:)`"),
            ("WebViewContract.canGoForwardChanged", "`.canGoForward(into:)`"),
            ("WindowContract.closeRequested", "`.onWindowCloseRequested(_:)` on a view of its page"),
            ("WindowContract.keyboardVisibilityChanged", "`window.isOnScreenKeyboardVisible`"),
            ("WindowContract.windowKind", "`WindowGroup(.kind) { … }` in a scene"),
            ("WindowContract.windowValue", "`application.openWindow(_:value:)`"),
            ("ZStackContract.localDropScope", "`.onLocalDropUpdated(in:_:)`"),
        ])
    }()

    /// A contract's members, each as an application writes it, with the value it crosses as and what it is; `home` leads from
    /// the page to the dictionary's own.
    func writtenTable(of contract: any Contract.Type, home: String = "") throws -> [String] {
        let words = try Self.memberWords.get()
        let docs = try Self.memberDocumentation(of: contract)
        let type = String(describing: contract)
        var lines = ["| Member | Written | Contract value | What it is |", "| --- | --- | --- | --- |"]
        for member in contract.members {
            let described = describe(member), key = "\(type).\(member.name)"
            let isEvent = (member as? any DeclaredMember)?.facts.kind == .event
            var written = isEvent
                ? (spellings[member.name] ?? []).sorted().map { "`.\($0)`" } : (words.written[key] ?? []).map { "`\($0)`" }
            if let road = Self.writtenByAnotherRoad[key] { written = [road] }
            if written.isEmpty { written = words.called(member.name, on: contract, isEvent: isEvent) }
            if written.isEmpty, words.initialized.contains(key) { written = ["in the initializer"] }
            lines.append(Self.row([
                "`\(member.name)`", written.joined(separator: " "), described[2] + Self.offered(described[2], of: words.cases),
                docs[member.name] ?? "",
            ]))
        }
        return lines + ["", "*Written* is what you write. *Contract value* is what StateUI and the platform hand each other for it, "
            + "which may be another type than your modifier takes or your handler is given ([reading the "
            + "table](\(home)README.md#reading-a-members-table)). With nothing under *Written*, there is nothing for you to write: "
            + "StateUI or the platform says the member itself."]
    }

    /// The cases `value` - a type in backticks - offers, where it is a closed vocabulary: `: .start, .center, .end`.
    private static func offered(_ value: String, of cases: [String: [String]]) -> String {
        let names = value.trimmingCharacters(in: CharacterSet(charactersIn: "`[]?")).components(separatedBy: ", ")
        guard names.count == 1, let offered = cases[names[0]], !offered.isEmpty else { return "" }

        let shown = offered.count > 16 ? Array(offered.prefix(12)) : offered
        let rest = offered.count > shown.count ? " and \(offered.count - shown.count) more" : ""
        return ": " + shown.map { "`.\($0)`" }.joined(separator: ", ") + rest
    }

    /// The first paragraph over each member a contract declares, as one line.
    static func memberDocumentation(of contract: any Contract.Type) throws -> [String: String] {
        var docs: [String: String] = [:], doc: [String] = []
        let names = Dictionary(uniqueKeysWithValues: contract.members.map { ($0.name, $0.name) })
        for line in try source(path(of: contract)).components(separatedBy: "\n") {
            let said = line.trimmingCharacters(in: .whitespaces)
            if said.hasPrefix("///") {
                doc.append(said.dropFirst(3).trimmingCharacters(in: .whitespaces))
            } else {
                if let name = said.firstMatch(of: /static let (\w+)/)?.1, names[String(name)] != nil {
                    docs[String(name)] = doc.prefix { !$0.isEmpty }.joined(separator: " ")
                }
                doc = []
            }
        }
        return docs
    }

    /// Every member's words, read once.
    static let memberWords = Result { try readMemberWords() }

    /// The modifiers and the initializers of the sources declaring them - the members each one's body names - and the closed
    /// vocabularies of the recorded API.
    private static func readMemberWords() throws -> MemberWords {
        var words = MemberWords()
        let kinds = memberKinds()
        for source in try SourceTree.allSources()
        where source.path.hasPrefix("Views/") || modifierSources.contains(SourceTree.name(of: source.path)) {
            let text = uncommented(source.text)
            let starts = text.matches(of: /\b(?:func|init|var|subscript|struct|extension)\b/).map(\.range.lowerBound)
            for declared in text.matches(of: /public (?:func (\w+)|init\??)(?:<[^>(]*>)?\(/) {
                guard let (labels, end) = parameterLabels(of: text, from: declared.range.upperBound) else { continue }
                let body = text[end..<(starts.first { $0 > end } ?? text.endIndex)]
                for named in body.matches(of: /\b(\w+Contract)\.(\w+)/)
                where kinds[String(named.1)]?[String(named.2)] == .property {
                    let key = "\(named.1).\(named.2)"
                    guard let name = declared.1 else { words.initialized.insert(key); continue }
                    let spelled = ".\(name)(" + labels.map { "\($0):" }.joined() + ")"
                    if !words.written[key, default: []].contains(spelled) { words.written[key, default: []].append(spelled) }
                }
            }
        }
        let api = SourceTree.repository.appendingPathComponent("lib/StateUI/exports/api/StateUI.txt")
        for line in try String(contentsOf: api, encoding: .utf8).components(separatedBy: "\n") {
            if let declared = line.firstMatch(of: /^swift\.enum\.case ([\w.]+)\.(\w+(?:\([^)]*\))?):/) {
                words.cases[String(declared.1), default: []].append(String(declared.2))
            } else if let declared = line.firstMatch(of: /^swift\.method (\w+)\.((\w+)\([^)]*\)):/) {
                words.methods["\(declared.1).\(declared.3)", default: []].append(String(declared.2))
            } else if let declared = line.firstMatch(of: /^swift\.property ((?:Window|Scene|Application)Session\.\w+):/) {
                words.properties.insert(String(declared.1))
            } else if let declared = line.firstMatch(of: /^swift\.property SampleKeys\.(\w+):/) {
                let asked = line.matches(of: /Target : (\w+)/).map { String($0.1) }
                words.keys[String(declared.1), default: []].append(asked)
            }
            if let called = line.firstMatch(of: /^swift\.(?:type\.)?(?:method|init) (\w+)\.(\w+)\(.*?(?:func \w+|init\??)(?:<[^>(]*>)?\(/),
               let (said, _) = parameters(of: line, from: called.range.upperBound) {
                words.signatures[String(called.2 == "init" ? called.1 : called.2), default: []].append(said)
            }
        }
        return words
    }

    /// The labels of the parameters opened at `start`, and where they close.
    private static func parameterLabels(of text: String, from start: String.Index) -> ([String], String.Index)? {
        parameters(of: text, from: start).map { ($0.map(\.label), $1) }
    }

    /// The parameters opened at `start`, each its label and all that is said of it, and where they close.
    private static func parameters(of text: String, from start: String.Index) -> ([(label: String, said: String)], String.Index)? {
        var depth = 1, labels: [(label: String, said: String)] = [], parameter = "", at = start
        func close() {
            let words = parameter.split(whereSeparator: \.isWhitespace).filter { !$0.hasPrefix("@") }
            if let label = words.first { labels.append((String(label.prefix { $0 != ":" }), parameter)) }
            parameter = ""
        }
        while at < text.endIndex {
            let character = text[at]
            if "([{<".contains(character) { depth += 1 }
            if ")]}>".contains(character), !(character == ">" && parameter.hasSuffix("-")) { depth -= 1 }
            if depth == 0 { close(); return (labels, text.index(after: at)) }
            if depth == 1, character == "," { close() } else { parameter.append(character) }
            at = text.index(after: at)
        }
        return nil
    }
}
