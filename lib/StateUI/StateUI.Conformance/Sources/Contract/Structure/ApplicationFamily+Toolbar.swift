// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor extension ApplicationFamily {
    static var toolbarConfirmation: ConformanceCase {
        ConformanceCase("aToolbarMenuPresentsConfirmationInItsWindow", proves: [
            VerdictSubject(ApplicationContract.confirm),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: MenuItemContract.self)]) { s in
            let answers = Received<String>()
            s.start { MenuWindow(answers: answers) }
            try s.perform(.activate, on: s.element("remove"))
            try s.settle { try s.question() != nil }
            s.expect(try s.question()?.title, "Remove trip?")
            try s.perform(.answer(.cancel), on: s.element(ofType: WindowContract.nodeType))
            s.settle { answers.values == ["cancel"] }
            s.expect(answers.values, ["cancel"])
        }
    }

    static var toolbarFiles: ConformanceCase {
        ConformanceCase("aToolbarMenuPresentsSaveAndOpenInItsWindow", proves: [
            VerdictSubject(ApplicationContract.openFiles), VerdictSubject(ApplicationContract.saveFile),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: MenuItemContract.self)]) { s in
            let answers = Received<String>()
            s.start { MenuWindow(answers: answers) }
            let window = try s.element(ofType: WindowContract.nodeType)
            for name in ["save", "open"] {
                try s.perform(.activate, on: s.element(name))
                try s.settle { try s.fileDialog() != nil }
                s.expect(try s.fileDialog() != nil, true, name)
                try s.perform(.answerFiles([]), on: window)
                s.settle { answers.values.last == name }
                s.expect(try s.fileDialog(), nil)
            }
            s.expect(answers.values, ["save", "open"])
        }
    }

    static var toolbarShare: ConformanceCase {
        ConformanceCase("cancellingAShareFromAToolbarMenuReleasesTheWindow", proves: [
            VerdictSubject(ApplicationContract.share),
        ], needs: [VerdictSubject(ClickElementContract.clicked, on: MenuItemContract.self),
                   VerdictSubject(ApplicationContract.confirm)]) { s in
            let answers = Received<String>()
            s.start { MenuWindow(answers: answers) }
            let window = try s.element(ofType: WindowContract.nodeType)
            try s.perform(.activate, on: s.element("share"))
            try s.settle { try s.shared() != nil }
            s.expect(try s.shared(), "Backpack")
            try s.perform(.answerShare(shared: false), on: window)
            s.settle { answers.values == ["share"] }
            try s.perform(.activate, on: s.element("remove"))
            try s.settle { try s.question() != nil }
            s.expect(try s.question()?.title, "Remove trip?")
            try s.perform(.answer(.cancel), on: window)
            s.settle { answers.values.count == 2 }
            s.expect(answers.values, ["share", "cancel"])
        }
    }
}

private struct MenuWindow: View {
    @Environment(\.window) private var window
    let answers: Received<String>

    var body: some View {
        SidebarView {
            Text("Trips").pageTitle("Trips")
        } detail: {
            Text("Equipment").pageTitle("Trip")
        }
        .toolbar {
            Menu {
                Button("Share list", policy: .ignoreWhileRunning) {
                    if try await window.share(text: "Backpack") == .cancelled { answers.values.append("share") }
                }.id("share")
                Button("Save list", policy: .ignoreWhileRunning) {
                    if try await window.saveFile([1], name: "items.txt") == nil { answers.values.append("save") }
                }.id("save")
                Button("Open list", policy: .ignoreWhileRunning) {
                    if try await window.openFile() == nil { answers.values.append("open") }
                }.id("open")
                Button("Remove trip", policy: .ignoreWhileRunning) {
                    if try await window.confirm("Remove trip?") == false { answers.values.append("cancel") }
                }.role(.destructive).id("remove")
            } label: {
                Label("Trip actions", icon: .more)
            }
        }
    }
}
