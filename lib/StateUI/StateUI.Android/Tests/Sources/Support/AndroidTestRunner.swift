// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import Android
import CStateUIAndroid
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIAndroid
@_spi(Host) import StateUIConformance
import XCTest

/// Every test case the runner runs. A case missing here never runs, so
/// the stateui tool refuses a `func test` that no `allTests` lists.
nonisolated(unsafe) let testCases: [XCTestCaseEntry] = [
    testCase(AndroidRuntimeTests.allTests),
    testCase(AndroidActTests.allTests),
    testCase(AndroidDoorbellTests.allTests),
    testCase(AndroidMainQueueTests.allTests),
    testCase(AndroidFrameClockTests.allTests),
    testCase(AndroidLogTests.allTests),
    testCase(AndroidThreadNumberTests.allTests),
    testCase(AndroidFileTests.allTests),
    testCase(AndroidRequestTests.allTests),
    testCase(AndroidPixelBoundsTests.allTests),
    testCase(AndroidLeaveTests.allTests),
    testCase(AndroidVocabularyTests.allTests),
    testCase(AndroidTestWindowTests.allTests),
    testCase(AndroidScrollSupersededTests.allTests),
    testCase(AndroidCompositionBoundTests.allTests),
    testCase(AndroidCompositionCaretTests.allTests),
    testCase(AndroidSheetFocusTests.allTests),
    testCase(AndroidDriverStartTests.allTests),
    testCase(AndroidMotionTests.allTests),
    testCase(AndroidAccessibilityTests.allTests),
    testCase(AndroidGestureTests.allTests),
    testCase(AndroidTextualViewTests.allTests),
    testCase(AndroidViewTests.allTests),
    testCase(AndroidButtonViewTests.allTests),
    testCase(AndroidButtonContentTests.allTests),
    testCase(AndroidToggleContentTests.allTests),
    testCase(AndroidLinkContentTests.allTests),
    testCase(AndroidToolbarViewTests.allTests),
    testCase(AndroidDeclarationExportTests.allTests),
    testCase(AndroidSwitchViewTests.allTests),
    testCase(AndroidCheckBoxViewTests.allTests),
    testCase(AndroidPickerViewTests.allTests),
    testCase(AndroidDateFieldViewTests.allTests),
    testCase(AndroidShapeViewTests.allTests),
    testCase(AndroidCanvasViewTests.allTests),
    testCase(AndroidBrushTests.allTests),
    testCase(AndroidOpacityTests.allTests),
    testCase(AndroidFrameReportTests.allTests),
    testCase(AndroidWebViewTests.allTests),
    testCase(AndroidSliderViewTests.allTests),
    testCase(AndroidTextInputViewTests.allTests),
    testCase(AndroidStackViewTests.allTests),
    testCase(AndroidGridViewTests.allTests),
    testCase(AndroidInsetChainTests.allTests),
    testCase(AndroidZStackViewTests.allTests),
    testCase(AndroidItemCellTests.allTests),
    testCase(AndroidItemsViewTests.allTests),
    testCase(AndroidDocumentWriteTests.allTests),
    testCase(AndroidImageViewTests.allTests),
    testCase(AndroidScrollViewTests.allTests),
    testCase(AndroidSplitViewTests.allTests),
    testCase(AndroidInputTests.allTests),
    testCase(AndroidTextViewTests.allTests),
    testCase(AndroidIndicatorViewTests.allTests),
    testCase(AndroidCrossingTests.allTests),
    testCase(AndroidPagesTests.allTests),
    testCase(AndroidBarLabelTests.allTests),
    testCase(AndroidMenusTests.allTests),
    testCase(AndroidLayoutMotionTests.allTests),
    testCase(AndroidRegistrationTests.allTests),
    testCase(AndroidConformanceTests.allTests),
    // Last: the application's registrations it makes stay in the host's registry, which nothing after it reads.
    testCase(AndroidInteropTests.allTests),
]

/// Registers the host's natives and the runner's own as the test APK loads this library.
@_cdecl("JNI_OnLoad")
public func JNI_OnLoad(_ machine: UnsafeMutableRawPointer?, _ reserved: UnsafeMutableRawPointer?) -> Int32 {
    let version = AndroidHost.load(machine)
    guard version > 0, let env = Java.machine.flatMap(AndroidTestRunner.environment) else { return version }

    return AndroidTestRunner.register(env) ? version : -1
}

/// Runs the test cases on the UI thread, inside the instrumentation's process, one item in each of the thread's
/// messages, and answers the report: `begin` plans the items, `run` runs one, `end` reports them all.
/// Design: docs/design/platforms/android/conformance.md#a-message-an-item
enum AndroidTestRunner {
    static func environment(_ machine: UnsafeMutablePointer<JavaVM?>) -> UnsafeMutablePointer<JNIEnv?>? {
        var raw: UnsafeMutableRawPointer?
        guard machine.pointee!.pointee.GetEnv(machine, &raw, JNI_VERSION_1_6) == JNI_OK else { return nil }
        return raw?.assumingMemoryBound(to: JNIEnv?.self)
    }

    static func register(_ env: UnsafeMutablePointer<JNIEnv?>) -> Bool {
        typealias Env = UnsafeMutablePointer<JNIEnv?>?
        let begin: @convention(c) (Env, jclass?, jobject?, jobject?, jstring?) -> jobjectArray? = {
            env, _, context, window, filter in
            AndroidTestRunner.begin(env: env!, context: context!, window: window!, filter: filter)
        }
        let run: @convention(c) (Env, jclass?, jstring?) -> Void = { _, _, item in
            AndroidTestRunner.run(item: item)
        }
        let end: @convention(c) (Env, jclass?) -> jstring? = { env, _ in
            AndroidTestRunner.end(env: env!)
        }

        let functions = env.pointee!.pointee
        guard let runner = functions.FindClass(env, "stateui/android/test/StateUITestRunner") else { return false }

        let natives: [(String, String, UnsafeMutableRawPointer)] = [
            ("begin", "(Landroid/content/Context;Landroid/app/Activity;Ljava/lang/String;)[Ljava/lang/String;",
             unsafeBitCast(begin, to: UnsafeMutableRawPointer.self)),
            ("run", "(Ljava/lang/String;)V", unsafeBitCast(run, to: UnsafeMutableRawPointer.self)),
            ("end", "()Ljava/lang/String;", unsafeBitCast(end, to: UnsafeMutableRawPointer.self)),
        ]
        let names = natives.map { (strdup($0.0)!, strdup($0.1)!) }
        defer { names.forEach { free($0.0); free($0.1) } }
        var methods = zip(natives, names).map { native, name in
            JNINativeMethod(name: UnsafePointer(name.0), signature: UnsafePointer(name.1), fnPtr: native.2)
        }
        return functions.RegisterNatives(env, runner, &methods, jint(methods.count)) == JNI_OK
    }

    /// The selected tests in the order sent to instrumentation.
    nonisolated(unsafe) private static var planned = PendingTests<XCTestCase>()

    /// What the runs said, and how many ran and failed.
    nonisolated(unsafe) private static let observer = ReportingObserver()
    nonisolated(unsafe) private static var executed = 0
    nonisolated(unsafe) private static var failed = 0

    /// How many items the run holds, and how many have ended: each says so as it ends (`HostLog.note`).
    nonisolated(unsafe) private static var count = 0
    nonisolated(unsafe) private static var ended = 0
    private static let progress = HostLog(host: "Android Views")

    /// The most cases of a conformance family one item runs: a family longer than that runs in parts, each in a
    /// message of its own, so no message of the UI thread runs long.
    static let casesAnItem = 15

    private static func begin(
        env: UnsafeMutablePointer<JNIEnv?>, context: jobject, window: jobject, filter: jstring?
    ) -> jobjectArray? {
        // This thread is claimed as the UI thread, as the activity's start does.
        CoreLink().claimUIThread()

        nonisolated(unsafe) let env = env
        nonisolated(unsafe) let context = context
        nonisolated(unsafe) let window = window
        nonisolated(unsafe) let filter = filter

        let items = MainActor.assumeIsolated { () -> [String] in
            AndroidLog.redirect()
            Java.env = env
            // The application's class loader, as the activity's start keeps it: a turn the doorbell runs from the
            // looper has no Java frame to find the application's classes by.
            if Java.classLoader == nil, let loader = Java.callObject(context, JavaAPI.getClassLoader) {
                Java.classLoader = JavaObject(loader)
            }
            TestContext.context = JavaObject(Java.jni.NewLocalRef(env, context)!)
            TestContext.window = JavaObject(Java.jni.NewLocalRef(env, window)!)
            XCTestObservationCenter.shared.addTestObserver(observer)
            let items = plan(filter: Java.text(filter))
            count = items.count
            return items
        }

        let stringClass = env.pointee!.pointee.FindClass(env, "java/lang/String")
        let array = env.pointee!.pointee.NewObjectArray(env, jsize(items.count), stringClass, nil)
        for (index, item) in items.enumerated() {
            var units = Array(item.utf16)
            let string = env.pointee!.pointee.NewString(env, &units, jsize(units.count))
            env.pointee!.pointee.SetObjectArrayElement(env, array, jsize(index), string)
            env.pointee!.pointee.DeleteLocalRef(env, string)
        }
        return array
    }

    /// Every test `filter`'s names select (`TestSelection`) - every test where it is empty - a long conformance
    /// family in parts, each named "Case.test@part/parts".
    @MainActor
    private static func plan(filter: String) -> [String] {
        let selection = TestSelection(filter)
        let wanted = { (title: String) in selection.selects(title) }
        planned = PendingTests()
        for entry in testCases {
            for (name, test) in entry.allTests {
                let title = "\(entry.testCaseClass).\(name)"
                if entry.testCaseClass == AndroidConformanceTests.self,
                   let family = Families.all.first(where: { "test\($0.name)" == name }),
                   family.cases.count > casesAnItem {
                    let count = (family.cases.count + casesAnItem - 1) / casesAnItem
                    for number in 1...count where wanted("\(title)@\(number)/\(count)") {
                        let item = "\(title)@\(number)/\(count)"
                        planned.append(item, AndroidConformanceTests(name: "\(name)@\(number)/\(count)") { testCase in
                            try (testCase as! AndroidConformanceTests).conform(
                                family, part: Conformance.Part(number, of: count))
                        })
                    }
                } else if wanted(title) {
                    planned.append(title, entry.testCaseClass.init(name: name, testClosure: test))
                }
            }
        }
        return planned.titles
    }

    private static func run(item: jstring?) {
        nonisolated(unsafe) let item = item
        MainActor.assumeIsolated {
            let name = Java.text(item)
            guard let test = planned.take(name) else {
                failed += 1
                observer.lines.append("Unexpected test callback: \(name)")
                return
            }
            let began = ContinuousClock.now
            test.run()
            executed += test.testRun?.executionCount ?? 0
            failed += test.testRun?.totalFailureCount ?? 0
            ended += 1
            let took = (ContinuousClock.now - began).components
            let milliseconds = took.seconds * 1_000 + took.attoseconds / 1_000_000_000_000_000
            let outcome = test.testRun?.hasSucceeded == true ? "passed" : "FAILED"
            progress.note("[\(ended)/\(count)] \(name) \(outcome) in \(milliseconds) ms")
        }
    }

    private static func end(env: UnsafeMutablePointer<JNIEnv?>) -> jstring? {
        let remaining = planned.titles
        if !remaining.isEmpty {
            failed += remaining.count
            observer.lines.append("Tests without callbacks: \(remaining.joined(separator: ", "))")
        }
        observer.lines.append("Executed \(executed) tests, with \(failed) failures")
        let report = observer.lines.joined(separator: "\n")
        print(report)
        var units = Array(report.utf16)
        return env.pointee!.pointee.NewString(env, &units, jsize(units.count))
    }
}

/// Writes what each test case did, and every failure where it happened.
private final class ReportingObserver: XCTestObservation {
    var lines: [String] = []

    func testCase(
        _ testCase: XCTestCase, didFailWithDescription description: String, inFile filePath: String?, atLine lineNumber: Int
    ) {
        lines.append("\(filePath ?? "?"):\(lineNumber): error: \(testCase.name) : \(description)")
    }

    func testCaseDidFinish(_ testCase: XCTestCase) {
        let passed = testCase.testRun?.hasSucceeded == true
        lines.append("Test Case '\(testCase.name)' \(passed ? "passed" : "failed")")
    }
}
