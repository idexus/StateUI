// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `ApplicationContract` on a host: the application runs, and each act its host does for it with no control behind it
/// answers as the contract says - every question shown and answered as the user answers it, cancelled as the user
/// cancels it, each waiting its turn; a file saved where the user says, opened and read back, no further than asked,
/// and several opened at once; an address and a file launched; the theme the application holds; the clock, the zone
/// and a zone's distance from UTC; a word to the screen reader; the keyboard taken down; a value kept for the next
/// launch, and a scene's for its own; a handler's failure reported.
@_spi(Host) public enum ApplicationFamily: ConformanceFamily {
    public static let name = "Application"

    public static var cases: [ConformanceCase] {
        [
            toolbarConfirmation,
            toolbarFiles,
            toolbarShare,
            ConformanceCase("anApplicationRunsItsSceneWindowAndPage", proves: [VerdictSubject(ApplicationContract.self)]) { s in
                s.start { VStack { Text("Running").id("label") } }

                _ = try s.element(ofType: ApplicationContract.nodeType)
                _ = try s.element(ofType: SceneContract.nodeType)
                _ = try s.element(ofType: WindowContract.nodeType)
                s.expect(try s.held(VisualElementContract.isVisible, on: s.element("label")), true, "its page shown")
            },
            ConformanceCase("anAlertIsShownAndDismissed", proves: [
                VerdictSubject(ApplicationContract.alert),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Alert", policy: .ignoreWhileRunning) {
                                try await window.alert("Saved", message: "The draft is kept", accept: "Fine")
                                said.values.append("dismissed")
                            }.id("ask")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                s.expect(try s.question(),
                    ShownQuestion(title: "Saved", message: "The draft is kept", buttons: ["Fine"]))
                s.turn()
                s.expect(said.values, [], "the handler waits for the answer")

                try s.perform(.answer(.accept), on: s.element(ofType: WindowContract.nodeType))
                s.settle { said.values == ["dismissed"] }
                s.expect(said.values, ["dismissed"])
                s.expect(try s.question(), nil, "and the question is gone")
            },
            ConformanceCase("aConfirmationAnswersWhetherItWasAccepted", proves: [
                VerdictSubject(ApplicationContract.confirm),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<Bool>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Confirm", policy: .ignoreWhileRunning) {
                                said.values.append(try await window.confirm(
                                    "Delete draft?", message: "It goes for good", accept: "Delete", cancel: "Keep"))
                            }.id("ask")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                s.expect(try s.question(),
                         ShownQuestion(title: "Delete draft?", message: "It goes for good",
                             buttons: ["Delete", "Keep"]))
                try s.perform(.answer(.accept), on: window)
                s.settle { said.values == [true] }

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                try s.perform(.answer(.cancel), on: window)
                s.settle { said.values.count == 2 }
                s.expect(said.values, [true, false], "accepted, then cancelled")
            },
            ConformanceCase("aChoiceAnswersTheActionChosen", proves: [
                VerdictSubject(ApplicationContract.chooseAction),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Share", policy: .ignoreWhileRunning) {
                                let chosen = try await window.chooseAction(
                                    "Share via", among: ["Mail", "Message", "Delete"], destructive: "Delete",
                                    cancel: "Cancel")
                                said.values.append(chosen ?? "nothing")
                            }.id("ask")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                s.expect(try s.question()?.buttons, ["Cancel", "Delete", "Mail", "Message"])
                try s.perform(.answer(.action(0)), on: window)
                s.settle { said.values == ["Mail"] }

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                try s.perform(.answer(.action(2)), on: window)
                s.settle { said.values.count == 2 }

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                try s.perform(.answer(.cancel), on: window)
                s.settle { said.values.count == 3 }
                s.expect(said.values, ["Mail", "Delete", "nothing"], "an action, the dangerous one, and the cancel")
            },
            ConformanceCase("aPromptAnswersTheWordsTypedOrNothing", proves: [
                VerdictSubject(ApplicationContract.prompt),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Rename", policy: .ignoreWhileRunning) {
                                let typed = try await window.prompt(
                                    "Rename", message: "A new name", accept: "Save", cancel: "Cancel",
                                    placeholder: "Name", initialValue: "Draft")
                                said.values.append(typed ?? "nothing")
                            }.id("ask")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                s.expect(try s.question(), ShownQuestion(
                    title: "Rename", message: "A new name", buttons: ["Cancel", "Save"], field: "Draft"))
                try s.perform(.answer(.accept, typing: "Ada"), on: window)
                s.settle { said.values == ["Ada"] }

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                try s.perform(.answer(.cancel), on: window)
                s.settle { said.values.count == 2 }
                s.expect(said.values, ["Ada", "nothing"], "the words typed, then nothing for the cancel")

                try s.perform(.activate, on: s.element("ask"))
                try s.settle { try s.question() != nil }
                try s.perform(.answer(.accept, typing: ""), on: window)
                s.settle { said.values.count == 3 }
                s.expect(said.values.last, "", "an empty field accepted is empty words, not the cancel's nothing")
            },
            ConformanceCase("questionsWaitTheirTurn", proves: [
                VerdictSubject(ApplicationContract.alert), VerdictSubject(ApplicationContract.confirm),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Alert", policy: .ignoreWhileRunning) {
                                try await window.alert("First", message: "")
                                said.values.append("first")
                            }.id("first")
                            Button("Confirm", policy: .ignoreWhileRunning) {
                                let accepted = try await window.confirm("Second", message: "", accept: "Yes", cancel: "No")
                                said.values.append("second \(accepted)")
                            }.id("second")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                try s.perform(.activate, on: s.element("first"))
                try s.perform(.activate, on: s.element("second"))
                try s.settle { try s.question()?.title == "First" }
                s.expect(try s.question()?.title, "First", "the first asked stands first")
                try s.perform(.answer(.accept), on: window)
                try s.settle { try s.question()?.title == "Second" }
                s.expect(try s.question()?.title, "Second", "then the second")
                try s.perform(.answer(.accept), on: window)
                s.settle { said.values.count == 2 }
                s.expect(said.values, ["first", "second true"])
            },
            ConformanceCase("aFileSavedIsOpenedAndReadBack", proves: [
                VerdictSubject(ApplicationContract.saveFile), VerdictSubject(ApplicationContract.openFiles),
                VerdictSubject(ApplicationContract.readFile),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                let text = FileType("Text", extensions: ["txt"])
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Save", policy: .ignoreWhileRunning) {
                                let saved = try await window.saveFile(Array("Kept words".utf8), name: "note", types: [text])
                                said.values.append(saved?.name ?? "nothing")
                            }.id("save")
                            Button("Open", policy: .ignoreWhileRunning) {
                                guard let file = try await window.openFile(types: [text]) else {
                                    return said.values.append("nothing")
                                }
                                said.values.append("\(file.name): \(String(decoding: try await file.read(), as: UTF8.self))")
                            }.id("open")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                try s.perform(.activate, on: s.element("save"))
                try s.settle { try s.fileDialog() != nil }
                s.expect(try s.fileDialog(), .save)
                try s.perform(.answerFiles(["note.txt"]), on: window)
                s.settle { said.values.count == 1 }
                s.expect(said.values, ["note.txt"], "saved under its name, which ends in its kind's extension")

                try s.perform(.activate, on: s.element("open"))
                try s.settle { try s.fileDialog() != nil }
                s.expect(try s.fileDialog(), .open)
                try s.perform(.answerFiles(["note.txt"]), on: window)
                s.settle { said.values.count == 2 }
                s.expect(said.values, ["note.txt", "note.txt: Kept words"], "saved, then opened and read back")
            },
            ConformanceCase("aReadOnlyFileRefusesItsReplacementAndKeepsItsBytes", proves: [
                VerdictSubject(ApplicationContract.replaceFile)
            ], needs: [
                VerdictSubject(ApplicationContract.saveFile), VerdictSubject(ApplicationContract.openFiles),
                VerdictSubject(ApplicationContract.readFile), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                // The provider denies writing: the caller hears it said so, and the file stands as it was.
                let said = Received<String>()
                let text = FileType("Text", extensions: ["txt"])
                s.start {
                    WithSessions { window, _ in
                        VStack {
                            Button("Save", policy: .ignoreWhileRunning) {
                                if try await window.saveFile([65], name: "locked", types: [text]) != nil {
                                    said.values.append("saved")
                                }
                            }.id("save")
                            Button("Write", policy: .ignoreWhileRunning) {
                                guard let opened = try await window.openFile(types: [text]) else { return }
                                do {
                                    try await opened.replaceContents([66])
                                    said.values.append("written")
                                } catch { said.values.append(String(describing: error)) }
                                said.values.append(String(decoding: try await opened.read(), as: UTF8.self))
                            }.id("write")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)
                try s.perform(.activate, on: s.element("save"))
                try s.settle { try s.fileDialog() == .save }
                try s.perform(.answerFiles(["locked.txt"]), on: window)
                s.settle { !said.values.isEmpty }
                try s.perform(.lockFiles(["locked.txt"]), on: window)
                try s.perform(.activate, on: s.element("write"))
                try s.settle { try s.fileDialog() == .open }
                try s.perform(.answerFiles(["locked.txt"]), on: window)
                s.settle { said.values.count == 3 }
                s.expect(said.values, ["saved", "readOnly", "A"])
            },
            ConformanceCase("aSelectedFileAcceptsAReplacementAndCanBeReadAgain", proves: [
                VerdictSubject(ApplicationContract.replaceFile)
            ], needs: [
                VerdictSubject(ApplicationContract.saveFile), VerdictSubject(ApplicationContract.openFiles),
                VerdictSubject(ApplicationContract.readFile), VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self),
            ]) { s in
                let said = Received<String>()
                let text = FileType("Text", extensions: ["txt"])
                s.start {
                    WithSessions { window, _ in
                        VStack {
                            Button("Save", policy: .ignoreWhileRunning) {
                                guard let saved = try await window.saveFile([1, 2, 3], name: "draft", types: [text]) else { return }
                                do {
                                    try await saved.replaceContents([65])
                                    said.values.append("written")
                                } catch { said.values.append(String(describing: error)) }
                            }.id("save")
                            Button("Open", policy: .ignoreWhileRunning) {
                                guard let opened = try await window.openFile(types: [text]) else { return }
                                said.values.append(String(decoding: try await opened.read(), as: UTF8.self))
                            }.id("open")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)
                try s.perform(.activate, on: s.element("save"))
                try s.settle { try s.fileDialog() == .save }
                try s.perform(.answerFiles(["draft.txt"]), on: window)
                s.settle { !said.values.isEmpty }
                s.expect(said.values, ["written"])
                try s.perform(.activate, on: s.element("open"))
                try s.settle { try s.fileDialog() == .open }
                try s.perform(.answerFiles(["draft.txt"]), on: window)
                s.settle { said.values.count == 2 }
                s.expect(said.values, ["written", "A"])
            },
            ConformanceCase("aFileIsReadNoFurtherThanAsked", proves: [
                VerdictSubject(ApplicationContract.readFile),
            ], needs: [
                VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ApplicationContract.saveFile),
                VerdictSubject(ApplicationContract.openFiles),
            ]) { s in
                let said = Received<String>()
                let text = FileType("Text", extensions: ["txt"])
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Save", policy: .ignoreWhileRunning) {
                                let saved = try await window.saveFile(Array("Kept words".utf8), name: "start", types: [text])
                                said.values.append(saved?.name ?? "nothing")
                            }.id("save")
                            Button("Open", policy: .ignoreWhileRunning) {
                                guard let file = try await window.openFile(types: [text]) else {
                                    return said.values.append("nothing")
                                }
                                let parts = [
                                    try await file.read(atMost: 4), try await file.read(atMost: 0),
                                    try await file.read(atMost: 100),
                                ]
                                said.values.append(parts.map { String(decoding: $0, as: UTF8.self) }.joined(separator: "|"))
                            }.id("open")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                try s.perform(.activate, on: s.element("save"))
                try s.settle { try s.fileDialog() != nil }
                try s.perform(.answerFiles(["start.txt"]), on: window)
                s.settle { said.values.count == 1 }

                try s.perform(.activate, on: s.element("open"))
                try s.settle { try s.fileDialog() != nil }
                try s.perform(.answerFiles(["start.txt"]), on: window)
                s.settle { said.values.count == 2 }
                s.expect(said.values, ["start.txt", "Kept||Kept words"], "its first four bytes, then none, then all ten")
            },
            ConformanceCase("severalFilesAreOpenedAtOnce", proves: [
                VerdictSubject(ApplicationContract.openFiles),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ApplicationContract.saveFile)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Save", policy: .ignoreWhileRunning) {
                                said.values.append(try await window.saveFile([1], name: "file.txt")?.name ?? "nothing")
                            }.id("save")
                            Button("Open", policy: .ignoreWhileRunning) {
                                let names = try await window.openFiles().map(\.name).sorted()
                                said.values.append(names.joined(separator: " "))
                            }.id("open")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                for name in ["first.txt", "second.txt"] {
                    let saved = said.values.count
                    try s.perform(.activate, on: s.element("save"))
                    try s.settle { try s.fileDialog() != nil }
                    try s.perform(.answerFiles([name]), on: window)
                    s.settle { said.values.count > saved }
                }
                try s.perform(.activate, on: s.element("open"))
                try s.settle { try s.fileDialog() != nil }
                try s.perform(.answerFiles(["first.txt", "second.txt"]), on: window)
                s.settle { said.values.count == 3 }
                s.expect(said.values, ["first.txt", "second.txt", "first.txt second.txt"], "both saved, then both chosen")
            },
            ConformanceCase("aFileDialogCancelledAnswersNothing", proves: [
                VerdictSubject(ApplicationContract.openFiles), VerdictSubject(ApplicationContract.saveFile),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Open", policy: .ignoreWhileRunning) {
                                said.values.append("opened \(try await window.openFiles().count)")
                            }.id("open")
                            Button("Save", policy: .ignoreWhileRunning) {
                                let saved = try await window.saveFile([1], name: "never.txt")
                                said.values.append("saved \(saved?.name ?? "nothing")")
                            }.id("save")
                        }
                    }
                }
                let window = try s.element(ofType: WindowContract.nodeType)

                try s.perform(.activate, on: s.element("open"))
                try s.settle { try s.fileDialog() != nil }
                try s.perform(.answerFiles([]), on: window)
                s.settle { said.values.count == 1 }
                try s.perform(.activate, on: s.element("save"))
                try s.settle { try s.fileDialog() != nil }
                try s.perform(.answerFiles([]), on: window)
                s.settle { said.values.count == 2 }
                s.expect(said.values, ["opened 0", "saved nothing"])
                s.expect(try s.fileDialog(), nil, "and the dialog is gone")
            },
            ConformanceCase("aRequestIsAnsweredAsTheServerSaidIt", proves: [
                VerdictSubject(ApplicationContract.sendRequest),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let address = try s.served()
                let said = Received<String>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Send", policy: .ignoreWhileRunning) {
                                let response = try await application.send(HTTPRequest(
                                    address + "/parcels", method: .post, headers: ["X-Asked": "kept"],
                                    body: Array("Kept words".utf8)))
                                said.values.append([
                                    String(response.status), response.header("X-Method") ?? "-",
                                    response.header("x-asked") ?? "-", response.text,
                                ].joined(separator: " "))
                            }.id("send")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("send"))
                s.settle { !said.values.isEmpty }
                s.expect(said.values, ["201 POST kept Kept words"], "the status, the headers both ways and the body")
            },
            ConformanceCase("anyStatusIsTheServersAnswer", proves: [
                VerdictSubject(ApplicationContract.sendRequest),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let address = try s.served()
                let said = Received<String>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Send", policy: .ignoreWhileRunning) {
                                let missing = try await application.send(HTTPRequest(address + "/missing"))
                                said.values.append(String(missing.status))
                                do {
                                    let read = try await application.send(
                                        HTTPRequest(address + "/records", method: HTTPMethod("ReadRecord")))
                                    said.values.append(read.header("X-Method") ?? "-")
                                } catch {
                                    said.values.append("refused")
                                }
                            }.id("send")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("send"))
                s.settle { said.values.count == 2 }
                s.expect(said.values.first, "404", "a 404 is the server's word, no failure")
                s.expect(["ReadRecord", "refused"].contains(said.values.last ?? ""), true,
                         "a custom method sent as written, or refused by the platform: \(said.values.last ?? "nothing")")
            },
            ConformanceCase("aSessionTheServerOpensHoldsForTheRequestsAfterIt", proves: [
                VerdictSubject(ApplicationContract.sendRequest),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let address = try s.served()
                let said = Received<String>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Sign in", policy: .ignoreWhileRunning) {
                                _ = try await application.send(HTTPRequest(address + "/session"))
                                let next = try await application.send(HTTPRequest(address + "/notes"))
                                said.values.append(next.header("X-Cookie") ?? "-")
                            }.id("send")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("send"))
                s.settle { !said.values.isEmpty }
                s.expect(said.values.first?.contains("stateui-session=kept"), true,
                         "the cookie the server set, sent with the request after it: \(said.values.first ?? "nothing")")
            },
            ConformanceCase("aRequestEndsWithItsRun", proves: [
                VerdictSubject(ApplicationContract.cancelCall),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ApplicationContract.sendRequest)]) { s in
                let address = try s.served()
                let before = try s.heldRequests()
                let said = Received<String>()
                let presses = Received<Int>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            // The first press asks for what the server holds; the second ends the first's run.
                            Button("Send", policy: .cancelPrevious) {
                                presses.values.append(presses.values.count)
                                let path = presses.values.count == 1 ? "/held" : "/parcels"
                                let response = try await application.send(HTTPRequest(address + path))
                                said.values.append("\(path) \(response.status)")
                            }.id("send")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("send"))
                try s.settle { try s.heldRequests().taken > before.taken }
                try s.perform(.activate, on: s.element("send"))
                try s.settle {
                    let stopped = try s.heldRequests().stopped
                    return !said.values.isEmpty && stopped > before.stopped
                }
                s.expect(said.values, ["/parcels 201"], "the first run ended with no answer; the second's came")
                s.expect(try s.heldRequests().stopped - before.stopped, 1,
                    "the first run's request stopped as the run ended")
            },
            ConformanceCase("anAddressAndAFileAreLaunched", proves: [
                VerdictSubject(ApplicationContract.launchAddress), VerdictSubject(ApplicationContract.launchFile),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(ApplicationContract.saveFile)]) { s in
                let said = Received<Bool>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Launch", policy: .ignoreWhileRunning) {
                                said.values.append(try await application.launch("https://www.swift.org"))
                                if let saved = try await window.saveFile(Array("<p>Report</p>".utf8), name: "report.html") {
                                    said.values.append(try await saved.launch())
                                }
                            }.id("launch")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("launch"))
                try s.settle { try s.fileDialog() != nil }
                try s.perform(.answerFiles(["report.html"]), on: s.element(ofType: WindowContract.nodeType))
                s.settle { said.values.count == 2 }
                s.expect(said.values, [true, true], "each taken")
                s.expect(try s.launched(), ["https://www.swift.org", "report.html"])
            },
            ConformanceCase("theScreenReaderIsToldAndTheCallerGoesOn", proves: [
                VerdictSubject(ApplicationContract.announce),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            Button("Say", policy: .ignoreWhileRunning) {
                                try await application.announce("Saved the draft")
                                said.values.append("announced")
                            }.id("say")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("say"))
                s.settle { said.values == ["announced"] }
                s.expect(said.values, ["announced"])
                s.expect(try s.announced(), ["Saved the draft"])
            },
            ConformanceCase("wordsPutOnTheClipboardAreReadBack", proves: [
                VerdictSubject(ApplicationContract.writeClipboard), VerdictSubject(ApplicationContract.readClipboard),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let read = Received<String>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Copy", policy: .ignoreWhileRunning) {
                                try await application.clipboard.write("Copied with StateUI")
                                read.values.append(try await application.clipboard.read() ?? "nothing")
                            }.id("copy")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("copy"))
                s.settle { !read.values.isEmpty }
                s.expect(read.values, ["Copied with StateUI"], "the words written, read back from the platform's clipboard")
            },
            ConformanceCase("wordsAndAnAddressAreOfferedToShare", proves: [VerdictSubject(ApplicationContract.share)],
                            needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<ShareResult>()
                s.start {
                    WithSessions { window, _ in
                        VStack {
                            Button("Share", policy: .ignoreWhileRunning) {
                                said.values.append(try await window.share(text: "Notes", address: "https://www.swift.org"))
                            }.id("share")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("share"))
                try s.settle { try s.shared() != nil }
                s.expect(try s.shared(), "Notes\nhttps://www.swift.org", "the words and the address offered")
                try s.perform(.answerShare(shared: true), on: s.element(ofType: WindowContract.nodeType))
                s.settle { said.values.count == 1 }

                try s.perform(.activate, on: s.element("share"))
                try s.settle { try s.shared() != nil }
                try s.perform(.answerShare(shared: false), on: s.element(ofType: WindowContract.nodeType))
                s.settle { said.values.count == 2 }
                s.expect(said.values, [.completed, .cancelled], "completed, then cancelled")
            },
            ConformanceCase("theApplicationShowsInTheThemeItHolds", proves: [
                VerdictSubject(ApplicationContract.useTheme),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(TextElementContract.text, on: TextContract.self)]) { s in
                s.start { ThemeChoices() }

                @MainActor func inForce() throws -> String? {
                    try s.held(TextElementContract.text, on: s.element("inForce"))
                }
                try s.perform(.activate, on: s.element("dark"))
                try s.settle { try s.theme() == .dark && inForce() == "dark" }
                s.expect(try s.theme(), .dark, "the platform shows the application dark")
                s.expect(try inForce(), "dark", "and pairs resolve dark")

                try s.perform(.activate, on: s.element("light"))
                try s.settle { try s.theme() == .light && inForce() == "light" }
                s.expect(try s.theme(), .light, "light, whatever the system asks")
                s.expect(try inForce(), "light")

                // Following the system again, whichever theme it asks for: the platform and the pairs agree.
                try s.perform(.activate, on: s.element("system"))
                @MainActor func agree() throws -> Bool {
                    try inForce() == "\(try s.theme())"
                }
                try s.settle { try agree() }
                s.expect(try agree(), true, "the system's theme, shown and resolved alike")
            },
            ConformanceCase("theApplicationDrawsInTheAccentItHolds", proves: [
                VerdictSubject(ApplicationContract.useAccentColor),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self), VerdictSubject(TextElementContract.text, on: TextContract.self)]) { s in
                s.start { AccentChoices() }

                @MainActor func inForce() throws -> String? {
                    try s.held(TextElementContract.text, on: s.element("inForce"))
                }
                let own = try s.accent()
                try s.perform(.activate, on: s.element("brick"))
                try s.settle { try s.accent() == .firebrick && inForce() == "brick" }
                s.expect(try s.accent(), .firebrick, "the platform draws the application's controls in its accent")
                s.expect(try inForce(), "brick", "and Color.accent is it")

                try s.perform(.activate, on: s.element("platform"))
                try s.settle { try s.accent() == own && inForce() == "own" }
                s.expect(try s.accent(), own, "the platform's own again")
                s.expect(try inForce(), "own")
            },
            ConformanceCase("theHostTellsTheDayAndTheTimeOfDay", proves: [
                VerdictSubject(ApplicationContract.currentTime),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<(LocalDate, LocalTime)>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Time", policy: .ignoreWhileRunning) {
                                said.values.append((try await application.clock.today(), try await application.clock.now()))
                            }.id("ask")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("ask"))
                s.settle { !said.values.isEmpty }
                let (day, time) = (said.values.first?.0, said.values.first?.1)
                s.expect(day.map { $0.year >= 2026 && (1...12).contains($0.month) && (1...31).contains($0.day) }, true, "a day")
                s.expect(time.map { (0..<24).contains($0.hour) && (0..<60).contains($0.minute) }, true, "a time of day")
                s.expect(time.map { (0..<60).contains($0.second) && (0..<1000).contains($0.millisecond) }, true)
            },
            ConformanceCase("theUsersOwnZoneIsAnsweredWhereNoneIsNamed", proves: [
                VerdictSubject(ApplicationContract.utcOffset),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<Int64>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Here", policy: .ignoreWhileRunning) {
                                said.values.append(try await application.clock.utcOffset().components.seconds / 60)
                            }.id("ask")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("ask"))
                s.settle { !said.values.isEmpty }
                s.expect(said.values.first.map { (-12 * 60...14 * 60).contains($0) }, true, "a distance some zone keeps")
            },
            ConformanceCase("aZonesDistanceFromUTCIsItsOwnOnTheDayAsked", proves: [
                VerdictSubject(ApplicationContract.utcOffset),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<[Int64]>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Offsets", policy: .ignoreWhileRunning) {
                                let tokyo = try await application.clock.utcOffset(of: "Asia/Tokyo")
                                let winter = try await application.clock.utcOffset(
                                    of: "Europe/Warsaw", on: LocalDate(year: 2026, month: 1, day: 15))
                                let summer = try await application.clock.utcOffset(
                                    of: "Europe/Warsaw", on: LocalDate(year: 2026, month: 7, day: 15))
                                said.values.append([tokyo, winter, summer].map { $0.components.seconds / 60 })
                            }.id("ask")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("ask"))
                s.settle { !said.values.isEmpty }
                s.expect(said.values, [[540, 60, 120]], "Tokyo's, and Warsaw's in winter and in summer")
            },
            ConformanceCase("aZoneNobodyKnowsIsRefused", proves: [
                VerdictSubject(ApplicationContract.utcOffset),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<String>()
                s.start {
                    WithSessions { _, application in
                        VStack {
                            Button("Nowhere", policy: .ignoreWhileRunning) {
                                do {
                                    _ = try await application.clock.utcOffset(of: "Nowhere/Else")
                                    said.values.append("answered")
                                } catch {
                                    said.values.append("refused")
                                }
                            }.id("ask")
                        }
                    }
                }

                try s.perform(.activate, on: s.element("ask"))
                s.settle { !said.values.isEmpty }
                s.expect(said.values, ["refused"])
            },
            ConformanceCase("theKeyboardIsTakenDownFromTheViewHoldingIt", proves: [
                VerdictSubject(ApplicationContract.hideOnScreenKeyboard),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let said = Received<Bool>()
                s.start {
                    WithSessions { window, application in
                        VStack {
                            TextField("").id("field")
                            Button("Done", policy: .ignoreWhileRunning) { said.values.append(try await window.hideOnScreenKeyboard()) }.id("done")
                        }
                    }
                }
                let field = try s.element("field")

                try s.perform(.focus, on: field)
                try s.settle { try s.focused(field) }
                try s.perform(.activate, on: s.element("done"))
                s.settle { !said.values.isEmpty }
                s.expect(said.values, [true], "a view held it")
                s.expect(try s.focused(field), false, "and it holds it no more")
            },
            ConformanceCase("aValueIsKeptForTheNextLaunch", proves: [
                VerdictSubject(ApplicationContract.persistValue),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let name = State(wrappedValue: "", persistentKey: PersistentKey<String>("conformance.name"))
                s.start { VStack { Button("Ada") { name.wrappedValue = "Ada" }.id("write") } }
                s.expect(try s.kept("conformance.name"), nil, "nothing kept before the case wrote it")

                try s.perform(.activate, on: s.element("write"))
                try s.settle { try s.kept("conformance.name") == "Ada" }
                s.expect(try s.kept("conformance.name"), "Ada")
            },
            ConformanceCase("integerSettingsKeepEveryDigit", proves: [
                VerdictSubject(ApplicationContract.persistValue),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let low = State(wrappedValue: 0, persistentKey: PersistentKey<Int>("conformance.low"))
                let high = State(wrappedValue: 0, persistentKey: PersistentKey<Int>("conformance.high"))
                s.start {
                    VStack {
                        Button("Save") {
                            low.wrappedValue = Int.min
                            high.wrappedValue = Int.max
                        }.id("save")
                    }
                }
                s.expect(try s.kept("conformance.low"), nil)
                s.expect(try s.kept("conformance.high"), nil)
                try s.perform(.activate, on: s.element("save"))
                try s.settle {
                    try s.kept("conformance.low") == String(Int.min) && s.kept("conformance.high") == String(Int.max)
                }
                s.expect(try s.kept("conformance.low"), String(Int.min))
                s.expect(try s.kept("conformance.high"), String(Int.max))
            },
            ConformanceCase("aScenesValueIsKeptForItsNextLaunch", proves: [
                VerdictSubject(ApplicationContract.persistSceneValue),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                s.start { SectionPage() }
                s.expect(try s.kept("conformance.section", inScene: true), nil, "nothing kept before the case wrote it")

                try s.perform(.activate, on: s.element("write"))
                try s.settle { try s.kept("conformance.section", inScene: true) == "2" }
                s.expect(try s.kept("conformance.section", inScene: true), "2")
            },
            ConformanceCase("aHandlersFailureIsReportedToTheHost", proves: [
                VerdictSubject(ApplicationContract.handlerFailed),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                s.start {
                    VStack {
                        Button("Fail") { throw DeliberateFailure(message: "the draft could not be saved") }
                            .id("fail")
                    }
                }

                try s.perform(.activate, on: s.element("fail"))
                try s.settle { try s.logged().contains { $0.contains("the draft could not be saved") } }
                s.expect(try s.logged().contains { $0.contains("the draft could not be saved") }, true,
                         "the host's log names the failure")
            },
        ]
    }
}

/// A page whose scene keeps the section it shows, with the button that shows the second: the state is the page's,
/// so its scene claims it.
struct SectionPage: View {
    @State(sceneKey: SceneKey<Int>("conformance.section")) private var section = 0

    var body: some View {
        let section = $section
        return VStack { Button("Second") { section.wrappedValue = 2 }.id("write") }
    }
}

/// A failure a case's handler throws on purpose.
struct DeliberateFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

/// Buttons giving the application an accent and the platform's back, over the accent in force.
private struct AccentChoices: View {
    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return VStack {
            Text(application.info.accentColor == .firebrick ? "brick" : "own").id("inForce")
            Button("Brick") { application.accentColor = .firebrick }.id("brick")
            Button("Platform") { application.accentColor = nil }.id("platform")
        }
    }
}

/// Buttons that hold the application's theme, over the theme in force as words.
private struct ThemeChoices: View {
    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return VStack {
            Text("\(application.info.theme)").id("inForce")
            Button("Dark") { application.theme = .dark }.id("dark")
            Button("Light") { application.theme = .light }.id("light")
            Button("System") { application.theme = nil }.id("system")
        }
    }
}
