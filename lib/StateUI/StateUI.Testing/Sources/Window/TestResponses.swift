// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A script consumed in order by one model window. Throw in a reply to simulate a service error.
@MainActor public struct TestResponses {
    /// The question as the application asked it.
    public struct Question {
        /// Title of the dialog.
        public let title: String?
        /// Additional message.
        public let message: String?
        /// Choices in declaration order.
        public let choices: [String]
    }

    /// The words and address offered to a share sheet.
    public struct ShareRequest {
        /// The words, or nil for an address alone.
        public let text: String?
        /// The address, or nil for words alone.
        public let address: String?
    }

    /// The requested file operation.
    public struct FileRequest {
        /// Suggested filename.
        public let name: String
        /// Bytes to write.
        public let contents: [UInt8]
        /// Permitted file types.
        public let types: [FileType]
    }

    typealias Reply = @MainActor (HostActCall) async throws -> [MemberValue]
    var replies: [(ActKey, Reply)] = []
    var failures: [String] = []

    /// Starts an empty, strict script.
    public init() {}

    /// A file token for use in simulated dialogs. It grants no filesystem access.
    public static func file(named name: String) -> ChosenFile {
        ChosenFile(address: "test://\(name)", name: name)
    }

    fileprivate var contents: [ChosenFile: [UInt8]] = [:]

    /// Registers a readable file in this script. Files with the same name remain distinct.
    public mutating func file(named name: String, contents bytes: [UInt8]) -> ChosenFile {
        let file = ChosenFile(address: "memory://\(contents.count)", name: name)
        contents[file] = bytes
        return file
    }

    /// Answers one share sheet. Throw to simulate a service failure.
    public mutating func share(_ reply: @escaping @MainActor (ShareRequest) async throws -> ShareResult) {
        replies.append((.share, { call in
            guard let offered = HostShare(call) else { throw InvalidRequest() }
            let result = try await reply(ShareRequest(text: offered.text, address: offered.address))
            return [result.memberValue]
        }))
    }

    /// Answers one confirmation.
    public mutating func confirm(_ reply: @escaping @MainActor (Question) async throws -> Bool) {
        replies.append((.confirm, { call in
            guard let q = HostQuestion(call) else { throw InvalidRequest() }
            let accepted = try await reply(Question(title: q.title, message: q.message, choices: []))
            return q.answer(.init(accepted: accepted))
        }))
    }

    /// Chooses a zero-based index or cancels with nil.
    public mutating func chooseAction(_ reply: @escaping @MainActor (Question) async throws -> Int?) {
        replies.append((.chooseAction, { call in
            guard let q = HostQuestion(call) else { throw InvalidRequest() }
            let choice = try await reply(Question(title: q.title, message: q.message, choices: q.choices))
            guard let choice else { return q.answer(.dismissed) }
            guard q.choices.indices.contains(choice) else { throw InvalidRequest() }
            return q.answer(.init(chosen: choice))
        }))
    }

    /// Returns chosen files or an empty array to cancel.
    public mutating func openFiles(_ reply: @escaping @MainActor (FileRequest) async throws -> [ChosenFile]) {
        replies.append((.openFiles, { call in
            guard let file = HostFileDialog(call) else { throw InvalidRequest() }
            let files = try await reply(FileRequest(name: file.name, contents: file.contents, types: file.types))
            guard file.kind == .openSeveral || files.count <= 1 else { throw InvalidRequest() }
            return file.answer(files)
        }))
    }

    /// Returns the saved file or nil for cancellation.
    public mutating func saveFile(_ reply: @escaping @MainActor (FileRequest) async throws -> ChosenFile?) {
        replies.append((.saveFile, { call in
            guard let file = HostFileDialog(call) else { throw InvalidRequest() }
            let saved = try await reply(FileRequest(name: file.name, contents: file.contents, types: file.types))
            return file.answer(saved.map { [$0] } ?? [])
        }))
    }

    /// Answers an HTTP request locally, without connecting to a server.
    public mutating func send(_ reply: @escaping @MainActor (HTTPRequest) async throws -> HTTPResponse) {
        replies.append((.sendRequest, { call in
            guard let request = HostRequest(call) else { throw InvalidRequest() }
            let pairs = request.headers.map { ($0.name, $0.value) }
            let response = try await reply(HTTPRequest(request.address, method: HTTPMethod(request.method),
                headers: Dictionary(pairs, uniquingKeysWith: { _, last in last }), body: request.body))
            return HostResponse(status: response.status, headers: response.headers.map {
                HostHeader(name: $0.key, value: $0.value)
            }, body: response.body).answer
        }))
    }

    struct InvalidRequest: Error {}
}

extension ToolkitlessDriver {
    func respond(_ call: HostActCall) -> Bool {
        guard responses != nil, let runtime else { return false }
        if call.act == .readFile {
            guard let file = call.arguments.first.flatMap(ChosenFile.init(memberValue:)),
                  let bytes = responses?.contents[file] else { return false }
            let limit = call.arguments.dropFirst().first.flatMap(Int.init(memberValue:)) ?? bytes.count
            runtime.core.reply(call, [.bytes(Array(bytes.prefix(max(0, limit))))])
            return true
        }
        guard [ActKey.confirm, .chooseAction, .openFiles, .saveFile, .sendRequest, .share].contains(call.act) else {
            return false
        }
        guard let (kind, reply) = responses?.replies.first, kind == call.act else {
            let expected = responses?.replies.first?.0.name ?? "no further requests"
            let message = "Expected \(expected), received \(call.act.name)"
            responses?.failures.append(message)
            runtime.core.fail(call, message, log: { _ in })
            return true
        }
        responses?.replies.removeFirst()
        let number = nextReply
        nextReply += 1
        pending[number] = Task { @MainActor [weak self, weak runtime] in
            defer { self?.pending[number] = nil }
            do {
                let values = try await reply(call)
                guard !Task.isCancelled, let runtime, self?.runtime === runtime else { return }
                runtime.core.reply(call, values)
            } catch {
                guard !Task.isCancelled, let runtime, self?.runtime === runtime else { return }
                if error is TestResponses.InvalidRequest { self?.responses?.failures.append("Invalid reply to \(call.act.name)") }
                runtime.core.fail(call, String(describing: error), log: { _ in })
            }
        }
        return true
    }

    func verifyReplies(closing: Bool) throws {
        if closing, let unused = responses?.replies.first {
            responses?.failures.append("Unused response for \(unused.0.name)")
            responses?.replies.removeAll()
        }
        if let message = responses?.failures.first {
            responses?.failures.removeFirst()
            throw TestFailure(description: message)
        }
    }
}
