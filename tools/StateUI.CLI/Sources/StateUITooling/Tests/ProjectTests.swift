// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import StateUIToolingProtocol

/// The project's own list/run adapter. The caller holds the package lease across both operations.
struct ProjectTests {
    let suite: TestManifest.Suite
    let root: URL
    let tools: ToolResolver

    private struct Request: Encodable {
        let schemaVersion = 1
        let suite: String
        let operation: String
        let ids: [String]?
    }

    private struct Reply: Decodable {
        struct Result: Decodable {
            let id: String
            let status: String
            let reason: String?
        }
        let schemaVersion: Int
        let suite: String
        let tests: [TestEntry]?
        let results: [Result]?
    }

    private func ask(_ operation: String, _ ids: [String]?, _ reporter: BuildReporter) async throws -> Reply {
        guard let product = suite.product else { throw ToolingError(.invalidConfiguration, "Missing test product.") }
        let request = Request(suite: suite.id, operation: operation, ids: ids)
        let log = Gathered()
        let input = String(decoding: try JSONEncoder().encode(request), as: UTF8.self) + "\n"
        let environment = ProcessEnvironment.inherited.removing(
            "STATEUI_UPDATE_EXPORTS", "STATEUI_UPDATE_DOCS", "STATEUI_UPDATE_SAMPLES", "STATEUI_STALE_ONLY", "STATEUI_FILTER")
        let result = try await ProcessRunner().run(
            ProcessRequest(tools.swift, arguments: ["run", "--package-path", root.path, product],
                           environment: environment, workingDirectory: root.path, input: input),
            output: { line in
                if line.stream == .standardError { reporter.output(line) } else { log.add(line) }
            })
        try Task.checkCancellation()
        let data = Data(log.lines(of: .standardOutput).joined(separator: "\n").utf8)
        guard result.succeeded, let reply = try? JSONDecoder().decode(Reply.self, from: data),
              reply.schemaVersion == 1, reply.suite == suite.id else {
            throw ToolingError(.toolFailed, "Invalid \(operation) reply or failed test product \(product).")
        }
        return reply
    }

    func list(_ reporter: BuildReporter) async throws -> [TestEntry] {
        guard let tests = try await ask("list", nil, reporter).tests,
              Set(tests.map { TestName($0.id) }).count == tests.count, tests.allSatisfy({ !$0.id.isEmpty }) else {
            throw ToolingError(.toolFailed, "Missing or duplicate test IDs in \(suite.id).")
        }
        return tests
    }

    func run(_ ids: [String], _ reporter: BuildReporter) async throws -> [SuiteResult.Phase] {
        guard let results = try await ask("run", ids, reporter).results,
              results.map({ TestName($0.id) }).sorted() == ids.map(TestName.init).sorted() else {
            throw ToolingError(.toolFailed, "Test results differ from the requested IDs for \(suite.id).")
        }
        return try results.sorted { TestName($0.id) < TestName($1.id) }.map { item in
            guard let status = item.status == "cancelled" ? .failed : SuiteResult.Status(rawValue: item.status),
                  status == .passed || item.reason?.isEmpty == false else {
                throw ToolingError(.toolFailed, "Invalid result for \(item.id).")
            }
            if let reason = item.reason { reporter.output(.init(stream: .standardError, text: "\(item.id): \(reason)")) }
            return SuiteResult.Phase(name: item.id, status: status)
        }
    }
}
