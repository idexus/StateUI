// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Foundation
import Synchronization

/// What several suites running at once say, told in the suites' order: the earliest still running speaks as it
/// goes, and each after it is kept until those before it have ended, then told whole.
/// Design: docs/design/tooling/repository.md#a-plan
final class OrderedReport: Sendable {
    private enum Said: Sendable {
        case progress(String)
        case output(ProcessOutput)
    }

    private struct Standing: Sendable {
        var kept: [[Said]]
        var ended: [Bool]
        /// The earliest suite still running: the one whose words are told as they come.
        var speaking = 0
    }

    private let standing: Mutex<Standing>
    private let reporter: BuildReporter

    /// The report of `count` suites, told through `reporter`.
    init(count: Int, reporter: BuildReporter) {
        standing = Mutex(Standing(kept: Array(repeating: [], count: count), ended: Array(repeating: false, count: count)))
        self.reporter = reporter
    }

    /// The reporter the suite at `index` says its own through.
    func reporter(of index: Int) -> BuildReporter {
        BuildReporter(progress: { self.say(.progress($0), of: index) }, output: { self.say(.output($0), of: index) })
    }

    /// Says `words` at once, whichever suite is speaking: what a watcher is owed while a suite's own words are kept.
    func notice(_ words: String) {
        standing.withLock { _ in reporter.progress(words) }
    }

    /// The suite at `index` has ended: where it was the one speaking, every suite after it that has ended too is told
    /// whole, and the first still running is told what it has said and speaks on.
    func ended(_ index: Int) {
        standing.withLock { standing in
            standing.ended[index] = true
            while standing.speaking < standing.ended.count, standing.ended[standing.speaking] {
                standing.speaking += 1
                guard standing.speaking < standing.kept.count else { break }
                standing.kept[standing.speaking].forEach(tell)
                standing.kept[standing.speaking] = []
            }
        }
    }

    private func say(_ said: Said, of index: Int) {
        standing.withLock { standing in
            if index == standing.speaking { tell(said) } else { standing.kept[index].append(said) }
        }
    }

    private func tell(_ said: Said) {
        switch said {
        case .progress(let words): reporter.progress(words)
        case .output(let line): reporter.output(line)
        }
    }
}
